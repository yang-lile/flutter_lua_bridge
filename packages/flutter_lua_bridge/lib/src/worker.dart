import 'dart:async';
import 'dart:collection';
import 'dart:ffi';
import 'dart:isolate';

import 'errors.dart';
import 'flb.g.dart';
import 'runtime.dart';

/// Prepares the runtime of a [LuaWorker] inside the worker isolate: loads
/// modules, registers Dart functions. It must be sendable to another isolate,
/// for example a top-level or static function.
typedef LuaWorkerSetup = FutureOr<void> Function(LuaRuntime runtime);

/// How a call of a [LuaWorker] copies the tables it returns, when they are
/// arrays of numbers: as one block each, which takes a fraction of the time
/// of the value by value copy for a long array.
enum LuaWorkerNumbers {
  /// Every table result arrives as a `Float64List`, read as
  /// [LuaTable.toFloat64List] reads it.
  float64,

  /// Every table result arrives as an `Int64List`, read as
  /// [LuaTable.toInt64List] reads it.
  int64,
}

/// A [LuaRuntime] on a background isolate, so that Lua work does not block
/// the calling isolate and running code can be stopped from outside.
///
/// The worker runs one call at a time, in the order of the calls; the others
/// wait. Arguments and results are plain data: `null`, `bool`, `int`,
/// `double`, `String`, `Uint8List`, and `List` / `Map` of those. A Lua table
/// result arrives as a `List` (keys exactly `1..n`) or a `Map`; a function,
/// coroutine or userdata cannot leave the worker and fails the call.
///
/// A failure arrives as the [LuaBridgeException] the call threw in the worker.
/// Its [LuaBridgeException.cause] is then the `toString()` of the Dart error.
///
/// Call [close] when you are done, as with [LuaRuntime.close]. An idle worker
/// does not keep the program running, and one that is no longer referenced
/// is closed when it is garbage collected, but only [close] frees the
/// isolate and its Lua state at a known time.
///
/// ```dart
/// final worker = await LuaWorker.spawn(setup: loadRules);
/// try {
///   final score = await worker.call(
///     'rules.score',
///     [board],
///     timeout: const Duration(milliseconds: 200),
///   );
/// } on LuaBridgeException catch (e) {
///   // e.status == LuaStatus.interrupted when the timeout stopped it.
/// } finally {
///   await worker.close();
/// }
/// ```
class LuaWorker {
  LuaWorker._(this._link) {
    _finalizer.attach(this, _link, detach: this);
    _sync();
  }

  /// Starts an isolate with a new runtime and runs [setup] on it there.
  /// [libraries] and [memoryLimit] are as in [LuaRuntime.create]. Fails with
  /// the error of [setup], as a [LuaBridgeException].
  ///
  /// [onPrint] receives each line that Lua code prints in the worker, as
  /// [LuaRuntime.onPrint] does, but here, on the isolate that spawns the
  /// worker and in its zone: the lines of a call arrive before its result.
  /// Without it the lines go to Dart's `print` in the worker isolate. A
  /// [setup] that sets [LuaRuntime.onPrint] itself takes the lines instead.
  static Future<LuaWorker> spawn({
    LuaWorkerSetup? setup,
    int libraries = LuaLibrary.safe,
    int memoryLimit = 0,
    void Function(String line)? onPrint,
    String debugName = 'LuaWorker',
  }) async {
    final link = _Link();
    final printLine = onPrint == null
        ? null
        : Zone.current.bindUnaryCallbackGuarded(onPrint);
    final result = Completer<LuaWorker>();
    // The port handlers outlive the worker, so they must not keep it alive:
    // they reach it through a weak reference, and drop the completer, which
    // holds the worker once completed.
    Completer<LuaWorker>? ready = result;
    WeakReference<LuaWorker>? worker;
    link.replies.handler = (Object? message) {
      if (message case ['print', final String line]) {
        printLine?.call(line);
      } else if (worker != null) {
        worker?.target?._reply(message! as List<Object?>);
      } else if (message case [
        'ready',
        final SendPort requests,
        final int state,
        final int token,
      ]) {
        link
          ..requests = requests
          ..state = state
          ..token = token;
        _openWorkers++;
        final created = LuaWorker._(link);
        worker = WeakReference(created);
        ready?.complete(created);
        ready = null;
      } else if (message case [
        'failed',
        final String error,
        final String stack,
      ]) {
        link.closePorts();
        ready?.completeError(
          LuaBridgeException('LuaWorker setup failed: $error'),
          StackTrace.fromString(stack),
        );
        ready = null;
      }
    };
    link.exit.handler = (_) {
      final current = worker?.target;
      if (current != null) {
        current._exited();
      } else if (ready != null) {
        link.closePorts();
        ready?.completeError(
          LuaBridgeException('LuaWorker exited during setup'),
        );
        ready = null;
      }
    };
    try {
      await Isolate.spawn(
        _workerMain,
        _Start(
          link.replies.sendPort,
          setup,
          libraries,
          memoryLimit,
          onPrint != null,
        ),
        onExit: link.exit.sendPort,
        debugName: debugName,
      );
    } catch (_) {
      link.closePorts();
      rethrow;
    }
    return result.future;
  }

  final _Link _link;
  final _queue = Queue<_Request>();
  _Request? _running;
  int _nextId = 0;
  bool _closing = false;
  bool _gone = false;
  final _exit = Completer<void>();

  /// Whether [close] was called or the worker isolate ended.
  bool get isClosed => _closing || _gone;

  /// Runs a text chunk and returns everything it returns. With [timeout] the
  /// chunk is interrupted once it has run that long, and the call fails with
  /// [LuaStatus.interrupted].
  ///
  /// The chunk can call the asynchronous Dart functions of the setup (those
  /// that return a `Future`) as plain functions: it waits for them, as with
  /// [LuaFunction.callAsync]. The time it waits counts for [timeout].
  ///
  /// With [numbers], every table the chunk returns is copied out as one
  /// block of numbers, a `Float64List` or an `Int64List`, and not value by
  /// value into a `List`; the call fails with [LuaStatus.argument] if one of
  /// them is not an array of such numbers. Use it for long arrays: the
  /// points of a chart, the samples of a signal.
  Future<List<Object?>> run(
    String code, {
    String? name,
    Duration? timeout,
    LuaWorkerNumbers? numbers,
  }) => _submit(['run', code, name, numbers?.index], timeout);

  /// Calls the global function [function] (a dotted path such as
  /// `"rules.score"` looks it up in nested tables) and returns everything it
  /// returns. [timeout] and [numbers] are as in [run].
  Future<List<Object?>> call(
    String function,
    List<Object?> arguments, {
    Duration? timeout,
    LuaWorkerNumbers? numbers,
  }) => _submit(['call', function, arguments, numbers?.index], timeout);

  /// Stops the call that is running now, if any; it fails with
  /// [LuaStatus.interrupted]. The calls queued behind it are not affected.
  ///
  /// The interruption takes effect at the next Lua instruction, so a Dart
  /// function that Lua called is not stopped until it returns. A call that
  /// waits for the `Future` of a Dart function stops at once; the work behind
  /// that future is not cancelled, only its result is dropped.
  void interrupt() {
    final running = _running;
    if (running != null && !_gone) _stop(running);
  }

  /// Interrupts the running call, fails the waiting ones with a
  /// [StateError], closes the runtime and ends the isolate. Idempotent.
  Future<void> close() {
    if (!_closing && !_gone) {
      _closing = true;
      final running = _running;
      if (running != null) _stop(running);
      final error = StateError('The LuaWorker is closed');
      while (_queue.isNotEmpty) {
        _queue.removeFirst().completer.completeError(error);
      }
      _link.sendClose();
      _sync();
    }
    return _exit.future;
  }

  /// Interrupts [item] and repeats it until its reply arrives: a call clears
  /// an interruption that lands before it starts, which would otherwise let
  /// a call that was stopped early run unbounded.
  void _stop(_Request item) {
    _link.interrupt();
    // A call that waits for a future runs no Lua code to interrupt: its
    // isolate is free to read this instead.
    _link.requests?.send([item.id, 'stop']);
    item.repeat ??= Timer.periodic(const Duration(milliseconds: 5), (_) {
      if (identical(_running, item)) _link.interrupt();
    });
  }

  /// A worker with calls in flight, or closing, keeps the program running
  /// and stays referenced, so that it completes them. An idle one does
  /// neither.
  void _sync() {
    final busy = !_gone && (_running != null || _queue.isNotEmpty || _closing);
    _link.keepAlive = busy;
    if (busy) {
      _busyWorkers.add(this);
    } else {
      _busyWorkers.remove(this);
    }
  }

  Future<List<Object?>> _submit(List<Object?> request, Duration? timeout) {
    if (isClosed) {
      return Future.error(StateError('The LuaWorker is closed'));
    }
    final item = _Request(++_nextId, request, timeout);
    _queue.add(item);
    _next();
    _sync();
    return item.completer.future;
  }

  void _next() {
    if (_running != null || _queue.isEmpty || isClosed) return;
    final item = _running = _queue.removeFirst();
    _link.requests!.send([item.id, ...item.message]);
    final timeout = item.timeout;
    if (timeout != null) {
      item.timer = Timer(timeout, () {
        if (identical(_running, item)) {
          item.timedOut = true;
          _stop(item);
        }
      });
    }
  }

  void _reply(List<Object?> message) {
    final item = _running;
    if (item == null || message[0] != item.id) return;
    _running = null;
    item.cancelTimers();
    if (message case [_, true, final List<Object?> values]) {
      item.completer.complete(values);
    } else if (message case [
      _,
      false,
      final String text,
      final int status,
      final String traceback,
      final String? cause,
      final String? causeStack,
      final String? source,
      final int? line,
    ]) {
      final interrupted = status == LuaStatus.interrupted.index;
      item.completer.completeError(
        LuaBridgeException(
          interrupted && item.timedOut
              ? 'timed out after ${item.timeout}'
              : text,
          status: LuaStatus.values[status],
          traceback: traceback,
          cause: cause,
          causeStackTrace: causeStack == null
              ? null
              : StackTrace.fromString(causeStack),
          source: source,
          line: line,
        ),
      );
    }
    _next();
    _sync();
  }

  void _exited() {
    _gone = true;
    _finalizer.detach(this);
    _link.finish();
    final error = _closing
        ? StateError('The LuaWorker is closed')
        : LuaBridgeException('The LuaWorker isolate exited');
    final running = _running;
    _running = null;
    running?.cancelTimers();
    if (running != null) running.completer.completeError(error);
    while (_queue.isNotEmpty) {
      _queue.removeFirst().completer.completeError(error);
    }
    _sync();
    if (!_exit.isCompleted) _exit.complete();
  }
}

/// Workers with calls in flight or closing, kept from being collected.
final _busyWorkers = <LuaWorker>{};

/// Closes a worker that was collected without [LuaWorker.close].
final _finalizer = Finalizer<_Link>((link) => link.abandon());

int _openWorkers = 0;

/// Workers that started and have neither ended nor been collected. Internal
/// to the package, for tests; not exported.
int get debugOpenLuaWorkers => _openWorkers;

/// The ports and native handles of a worker, without the worker itself, so
/// that the finalizer can close a collected worker.
class _Link {
  final replies = RawReceivePort(null, 'LuaWorker replies');
  final exit = RawReceivePort(null, 'LuaWorker exit');
  SendPort? requests;
  int state = 0;
  int token = 0;
  bool _closeSent = false;
  bool _finished = false;

  set keepAlive(bool value) {
    replies.keepIsolateAlive = value;
    exit.keepIsolateAlive = value;
  }

  void interrupt() {
    if (!_finished) flb_interrupt(Pointer.fromAddress(state));
  }

  void sendClose() {
    if (_closeSent) return;
    _closeSent = true;
    requests?.send(const [0, 'close']);
  }

  void closePorts() {
    replies.close();
    exit.close();
  }

  /// The worker isolate ended, or the worker was collected: the calling
  /// isolate no longer interrupts it, so its hold on the state goes.
  void finish() {
    if (_finished) return;
    _finished = true;
    _openWorkers--;
    flb_token_release(Pointer.fromAddress(token));
    closePorts();
  }

  /// The worker was collected without being closed: ends its isolate.
  void abandon() {
    sendClose();
    finish();
  }
}

class _Request {
  _Request(this.id, this.message, this.timeout);
  final int id;
  final List<Object?> message;
  final Duration? timeout;
  final completer = Completer<List<Object?>>();
  Timer? timer;
  Timer? repeat;
  bool timedOut = false;

  void cancelTimers() {
    timer?.cancel();
    repeat?.cancel();
  }
}

class _Start {
  _Start(
    this.replies,
    this.setup,
    this.libraries,
    this.memoryLimit,
    this.forwardPrint,
  );
  final SendPort replies;
  final LuaWorkerSetup? setup;
  final int libraries;
  final int memoryLimit;
  final bool forwardPrint;
}

// ---- Worker isolate --------------------------------------------------------

Future<void> _workerMain(_Start start) async {
  final LuaRuntime runtime;
  try {
    runtime = LuaRuntime.create(
      libraries: start.libraries,
      memoryLimit: start.memoryLimit,
      onPrint: start.forwardPrint
          ? (line) => start.replies.send(['print', line])
          : null,
    );
  } catch (error, stack) {
    start.replies.send(['failed', '$error', '$stack']);
    return;
  }
  final ({int state, int token}) handle;
  try {
    await start.setup?.call(runtime);
    handle = luaInterruptHandle(runtime);
  } catch (error, stack) {
    runtime.close();
    start.replies.send(['failed', '$error', '$stack']);
    return;
  }
  final requests = RawReceivePort(null, 'LuaWorker requests');
  Object? current; // the id of the call in progress
  requests.handler = (Object? message) {
    final [id, operation, ...arguments] = message! as List<Object?>;
    if (operation == 'close') {
      requests.close();
      runtime.close();
      return;
    }
    if (operation == 'stop') {
      // Arrives while the call waits for a future: running Lua is stopped
      // by flb_interrupt, and a call that has ended is left alone.
      if (id == current) runtime.interrupt();
      return;
    }
    current = id;
    _execute(runtime, operation, arguments).then((reply) {
      current = null;
      start.replies.send([id, ...reply]);
    });
  };
  start.replies.send(['ready', requests.sendPort, handle.state, handle.token]);
}

Future<List<Object?>> _execute(
  LuaRuntime runtime,
  Object? operation,
  List<Object?> arguments,
) async {
  try {
    final results = await switch (operation) {
      'run' => _run(runtime, arguments[0]! as String, arguments[1] as String?),
      'call' => _call(
        runtime,
        arguments[0]! as String,
        arguments[1]! as List<Object?>,
      ),
      _ => throw StateError('Unknown LuaWorker request $operation'),
    };
    final numbers = arguments[2] as int?;
    return [
      true,
      _sendable(
        results,
        numbers == null ? null : LuaWorkerNumbers.values[numbers],
      ),
    ];
  } on LuaBridgeException catch (error) {
    return [
      false,
      error.message,
      error.status.index,
      error.traceback,
      error.cause?.toString(),
      error.causeStackTrace?.toString(),
      error.source,
      error.line,
    ];
  } catch (error) {
    return [
      false,
      '$error',
      LuaStatus.bridge.index,
      '',
      null,
      null,
      null,
      null,
    ];
  }
}

Future<List<Object?>> _run(
  LuaRuntime runtime,
  String code,
  String? name,
) async {
  final chunk = runtime.load(code, name: name);
  try {
    return await chunk.callAsync();
  } finally {
    if (!runtime.isClosed) chunk.release();
  }
}

Future<List<Object?>> _call(
  LuaRuntime runtime,
  String path,
  List<Object?> arguments,
) async {
  final parts = path.split('.');
  var value = runtime[parts.first];
  for (final part in parts.skip(1)) {
    if (value is! LuaTable) {
      _releaseAll([value]);
      throw LuaBridgeException('$path is not a function');
    }
    final next = value[part];
    value.release();
    value = next;
  }
  if (value is! LuaFunction) {
    _releaseAll([value]);
    throw LuaBridgeException('$path is not a function');
  }
  try {
    return await value.callAsync(arguments);
  } finally {
    if (!runtime.isClosed) value.release();
  }
}

List<Object?> _sendable(List<Object?> results, LuaWorkerNumbers? numbers) {
  try {
    return [
      for (final value in results)
        switch (value) {
          LuaTable() => switch (numbers) {
            null => value.toDart(),
            LuaWorkerNumbers.float64 => value.toFloat64List(),
            LuaWorkerNumbers.int64 => value.toInt64List(),
          },
          LuaRef() => throw LuaBridgeException(
            'A ${value.runtimeType} cannot leave the LuaWorker; '
            'return plain data',
          ),
          _ => value,
        },
    ];
  } finally {
    _releaseAll(results);
  }
}

void _releaseAll(List<Object?> values) {
  for (final value in values) {
    if (value is LuaRef) value.release();
  }
}
