import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:meta/meta.dart';

import 'codecs.dart';
import 'errors.dart';
import 'flb.g.dart';

/// Standard library selection for [LuaRuntime.create]. Combine with `|`.
abstract final class LuaLibrary {
  static const int base = FLB_LIB_BASE;
  static const int coroutine = FLB_LIB_COROUTINE;
  static const int table = FLB_LIB_TABLE;
  static const int string = FLB_LIB_STRING;
  static const int math = FLB_LIB_MATH;
  static const int utf8 = FLB_LIB_UTF8;

  /// `require`, limited to modules provided by the host.
  static const int require = FLB_LIB_REQUIRE;
  static const int io = FLB_LIB_IO;
  static const int os = FLB_LIB_OS;
  static const int debug = FLB_LIB_DEBUG;

  /// The unrestricted `package` library (files and native libraries).
  static const int package = FLB_LIB_PACKAGE;

  /// Everything that cannot reach files, processes or native code.
  static const int safe = FLB_LIBS_SAFE;
  static const int all = FLB_LIBS_ALL;
  static const int none = 0;
}

/// Several values returned from a Dart function to Lua.
final class LuaValues {
  const LuaValues(this.values);
  final List<Object?> values;
}

enum LuaThreadStatus { suspended, running, normal, dead }

/// The bytes of a Lua string that Dart received.
///
/// A Lua string is a sequence of bytes. It arrives in Dart as a `String`
/// when the bytes are valid UTF-8 and as a `Uint8List` otherwise, so a value
/// that is meant as bytes (the result of `string.pack`, a hash, a file) can
/// be either, depending on its content. This function gives the bytes in
/// both cases; in a contract, declare the type `Uint8List` instead.
///
/// Throws an [ArgumentError] for any other value.
Uint8List luaBytes(Object? value) => switch (value) {
  Uint8List() => value,
  String() => utf8.encode(value),
  _ => throw ArgumentError.value(value, 'value', 'is not a Lua string'),
};

/// A Dart function callable from Lua. Return a [LuaValues] for several
/// results; any other value is the single result. An asynchronous function
/// returns a [Future]: the Lua code waits for it as for a plain call, provided
/// Dart runs that code asynchronously, with [LuaFunction.callAsync] or a
/// generated method that returns a `Future`.
typedef LuaCallback = Object? Function(List<Object?> arguments);

/// A future a Dart function returned to Lua, which suspended its caller.
final class _Pending {
  _Pending(this.future, {required this.isVoid});
  final Future<Object?> future;
  final bool isVoid;
}

/// An asynchronous call waiting for a [_Pending] future, until the future
/// completes or the call is stopped, whichever comes first.
final class _Wait {
  final _done = Completer<void>();
  Object? value;
  (Object, StackTrace)? failure;

  /// Set when the call was stopped: what it fails with.
  Object? stopped;

  void listen(Future<Object?> future) {
    // Both handlers stay attached, so a future that completes after the call
    // was stopped is dropped, error included.
    future.then<void>(
      (result) {
        if (_done.isCompleted) return;
        value = result;
        _done.complete();
      },
      onError: (Object error, StackTrace stackTrace) {
        if (_done.isCompleted) return;
        failure = (error, stackTrace);
        _done.complete();
      },
    );
  }

  void stop(Object error) {
    if (_done.isCompleted) return;
    stopped = error;
    _done.complete();
  }
}

/// The text of UTF-8 [bytes], all of it: `utf8.decode` drops a byte order
/// mark at the start, which would make a string differ from its bytes.
String _text(List<int> bytes, {bool allowMalformed = false}) {
  final text = utf8.decode(bytes, allowMalformed: allowMalformed);
  return bytes.length >= 3 &&
          bytes[0] == 0xEF &&
          bytes[1] == 0xBB &&
          bytes[2] == 0xBF
      ? '\uFEFF$text'
      : text;
}

final _runtimes = <int, WeakReference<LuaRuntime>>{};
final _hostCall = NativeCallable<flb_host_callFunction>.isolateLocal(
  _onHostCall,
)..keepIsolateAlive = false;
final _hostRelease = NativeCallable<flb_host_releaseFunction>.isolateLocal(
  _onHostRelease,
)..keepIsolateAlive = false;
final _hostPrint = NativeCallable<flb_host_printFunction>.isolateLocal(
  _onHostPrint,
)..keepIsolateAlive = false;
final _stateFinalizer = NativeFinalizer(
  Native.addressOf<NativeFunction<Void Function(Pointer<Void>)>>(
    flb_state_release,
  ),
);
final _tokenFinalizer = NativeFinalizer(
  Native.addressOf<NativeFunction<Void Function(Pointer<Void>)>>(
    flb_token_release,
  ),
);
final _scratchFinalizer = NativeFinalizer(calloc.nativeFree);

void _onHostPrint(Pointer<flb_state> state, Pointer<Char> line, int length) {
  final runtime = _runtimes[state.address]?.target;
  final text = _text(
    line.cast<Uint8>().asTypedList(length),
    allowMalformed: true,
  );
  // A sink that fails does not fail the script that printed.
  try {
    (runtime?.onPrint ?? print)(text);
  } catch (error, stack) {
    Zone.current.handleUncaughtError(error, stack);
  }
}

void _onHostCall(
  Pointer<flb_state> state,
  int id,
  Pointer<flb_value> arguments,
  int count,
) {
  final runtime = _runtimes[state.address]?.target;
  if (runtime == null) {
    using((arena) {
      final message = 'the Dart runtime is gone'.toNativeUtf8(allocator: arena);
      flb_fail(state, 0, message.cast(), message.length);
    });
    return;
  }
  runtime._dispatch(id, arguments, count);
}

void _onHostRelease(Pointer<flb_state> state, int id, int isObject) {
  _runtimes[state.address]?.target?._released(id, isObject != 0);
}

class _HostFunction {
  _HostFunction(
    this.invoke, {
    this.isVoid = false,
    this.byValue = false,
    this.pinned = false,
  });
  final LuaCallback invoke;
  final bool isVoid;
  final bool byValue;

  /// Owned by a registered module rather than by the Lua function object.
  final bool pinned;
}

/// One Lua state.
///
/// **With generated code** you call [create] and [close], and pass the
/// runtime to the generated `XxxClient.load` and `registerXxx`; nothing
/// else is needed.
///
/// **Running Lua directly**: [run] and [eval] run a chunk, `lua['name']`
/// reads and writes globals ([operator []] and [operator []=]), [function]
/// turns a Dart function into a Lua one, and [table] creates a table.
/// [onPrint] receives what a script prints.
///
/// **Advanced**: [load] compiles a chunk with its own globals; [loadModule],
/// [setModule], [module], [preload] and [addSearcher] decide what `require`
/// finds; [createClass] and [wrap] hand Dart objects to Lua; [memoryLimit],
/// [timeLimit] and [interrupt] bound a script. The
/// [Runtime API](https://yang-lile.github.io/flutter_lua_bridge/runtime-api.html) covers each with an example.
///
/// Values cross as `null`, `bool`, `int`, `double` and `String`; a Lua
/// string that is not UTF-8 arrives as a `Uint8List` (see [luaBytes]). Tables,
/// functions, coroutines and userdata arrive as [LuaTable], [LuaFunction],
/// [LuaThread] and [LuaUserdata] handles. A Dart `Map` or `List` passed to
/// Lua becomes a new table. A long array of numbers crosses as one block:
/// a `Float64List` or `Int64List` to Lua, [LuaTable.toFloat64List] and
/// [LuaTable.toInt64List] from it.
///
/// Calls are synchronous and confined to the creating isolate. Lua errors are
/// thrown as [LuaBridgeException], which says where in the script
/// ([LuaBridgeException.source], [LuaBridgeException.line]). Close the
/// runtime in a `finally` block.
final class LuaRuntime implements Finalizable {
  LuaRuntime._(this._state, this._scratch);

  /// Opens a state with the selected [libraries] (a [LuaLibrary] mask).
  /// [memoryLimit] is in bytes; 0 means unlimited. [timeLimit] is the
  /// longest that one call into Lua may run, see [LuaRuntime.timeLimit];
  /// `null` means unlimited.
  ///
  /// [onPrint] receives what Lua code prints; see [LuaRuntime.onPrint].
  static LuaRuntime create({
    int libraries = LuaLibrary.safe,
    int memoryLimit = 0,
    Duration? timeLimit,
    void Function(String line)? onPrint,
  }) {
    if (flb_abi_version() != FLB_ABI_VERSION) {
      throw LuaBridgeException('Incompatible flutter_lua_bridge native ABI');
    }
    final state = using((arena) {
      final options = arena<flb_options>();
      options.ref
        ..libraries = libraries
        ..memory_limit = memoryLimit
        ..call = _hostCall.nativeFunction
        ..release = _hostRelease.nativeFunction
        ..print = _hostPrint.nativeFunction;
      return flb_open(options);
    });
    if (state == nullptr) {
      throw LuaBridgeException(
        'Could not create the Lua state',
        status: LuaStatus.memory,
      );
    }
    final scratch = calloc<Uint8>(64);
    final runtime = LuaRuntime._(state, scratch);
    _stateFinalizer.attach(runtime, state.cast(), detach: runtime);
    if (timeLimit != null) runtime.timeLimit = timeLimit;
    _scratchFinalizer.attach(runtime, scratch.cast());
    _runtimes[state.address] = WeakReference(runtime);
    runtime.onPrint = onPrint;
    return runtime;
  }

  /// Receives each line that Lua code prints with `print`, without the line
  /// break; the arguments of one `print` are joined with tabs, as Lua does.
  ///
  /// When null, the line goes to Dart's `print`, so that it shows where the
  /// output of the app does: the console of `flutter run`, logcat, Xcode.
  /// Set it to collect the output of a script, to show it in the app or to
  /// send it to a logger; `(_) {}` discards it. `io.write` is not affected.
  void Function(String line)? onPrint;

  /// 503, 504 or 505, depending on the Lua release the package was built with.
  static int get luaVersion => flb_lua_version();

  /// For example `Lua 5.4.9`.
  static String get luaRelease => flb_lua_release().cast<Utf8>().toDartString();

  final Pointer<flb_state> _state;
  final Pointer<Uint8> _scratch;
  Pointer<Pointer<flb_value>> get _out => _scratch.cast();
  Pointer<Size> get _count => (_scratch + 16).cast();
  Pointer<Int64> get _int64 => (_scratch + 32).cast();
  Pointer<Int32> get _int32 => (_scratch + 48).cast();

  final _functions = <int, _HostFunction>{};
  final _objects = <int, Object>{};
  final _hostErrors = <int, (Object, StackTrace)>{};
  final _moduleTables = <String, LuaTable>{};
  final _moduleIds = <String, Map<String, int>>{};
  final _loadedSources = <String, String>{};

  /// One slot per resume that lets Dart functions suspend Lua, innermost
  /// last; a Dart function returning a future fills the innermost one.
  final _suspensions = <_Pending?>[];

  /// The asynchronous calls that wait for a future now.
  final _waiting = <_Wait>{};
  int _nextId = 1;
  int _depth = 0;
  bool _closed = false;
  bool get isClosed => _closed;

  // ---- Running code -------------------------------------------------------

  /// Runs a text chunk and returns everything it returns.
  List<Object?> run(String code, {String? name}) => _enter((arena) {
    final (bytes, length) = _bytes(arena, code);
    _ok(flb_run(_state, bytes, length, _name(arena, name), _out, _count));
    return _readAll(_out.value, _count.value);
  });

  /// Runs a text chunk and returns its first result.
  Object? eval(String code, {String? name}) {
    final results = run(code, name: name);
    for (final extra in results.skip(1)) {
      if (extra is LuaRef) extra.release();
    }
    return results.isEmpty ? null : results.first;
  }

  /// Compiles a chunk without running it. [environment] replaces the globals
  /// seen by the chunk. Binary chunks (see [LuaFunction.dump]) are accepted
  /// only with [allowBinary].
  LuaFunction load(
    Object code, {
    String? name,
    LuaTable? environment,
    bool allowBinary = false,
  }) => _enter((arena) {
    final (bytes, length) = _bytes(arena, code);
    _ok(
      flb_load(
        _state,
        bytes,
        length,
        _name(arena, name),
        allowBinary ? FLB_MODE_TEXT | FLB_MODE_BINARY : FLB_MODE_TEXT,
        environment?._use ?? 0,
        _int64,
      ),
    );
    return LuaFunction._(this, _int64.value);
  });

  // ---- Globals, tables and functions ---------------------------------------

  LuaTable get globals => _enter((arena) {
    _ok(flb_globals(_state, _int64));
    return LuaTable._(this, _int64.value);
  });

  /// Reads a global variable.
  Object? operator [](String name) => _enter((arena) {
    _ok(flb_get_global(_state, _name(arena, name), _out));
    return _read(_out.value.ref);
  });

  /// Writes a global variable.
  void operator []=(String name, Object? value) => _enter((arena) {
    _ok(flb_set_global(_state, _name(arena, name), _value(arena, value)));
  });

  /// Creates a table, optionally filled from a `Map` or a `List`.
  LuaTable table([Object? contents]) => _enter((arena) {
    final value = arena<flb_value>();
    _write(arena, value.ref, contents ?? const <Object, Object?>{}, 0);
    if (value.ref.type != FLB_TABLE_VALUE) {
      throw ArgumentError.value(contents, 'contents', 'must be a Map or List');
    }
    _ok(flb_table_new(_state, value.ref.items, value.ref.length, _int64));
    return LuaTable._(this, _int64.value);
  });

  /// Wraps a Dart function as a Lua function. A Dart exception becomes a Lua
  /// error; if Lua does not catch it, it comes back as a
  /// [LuaBridgeException] whose `cause` is the original error.
  LuaFunction function(LuaCallback body) => _enter((arena) {
    final id = _nextId++;
    _functions[id] = _HostFunction(body);
    final status = flb_function_new(_state, id, 0, _int64);
    if (status != FLB_OK) _functions.remove(id);
    _ok(status);
    return LuaFunction._(this, _int64.value);
  });

  /// Creates the metatable shared by Dart objects of one kind; see [wrap].
  LuaTable createClass(String name) => _enter((arena) {
    _ok(flb_class_new(_state, _name(arena, name), _int64));
    return LuaTable._(this, _int64.value);
  });

  /// Hands a Dart object to Lua as a userdata of [type]. The object is kept
  /// alive until Lua collects the userdata.
  LuaUserdata wrap(Object object, LuaTable type) => _enter((arena) {
    final id = _nextId++;
    _objects[id] = object;
    final status = flb_object_new(_state, type._use, id, _int64);
    if (status != FLB_OK) _objects.remove(id);
    _ok(status);
    return LuaUserdata._(this, _int64.value, id);
  });

  /// `tostring(value)`.
  String describe(Object? value) => _enter((arena) {
    _ok(flb_tostring(_state, _value(arena, value), _out));
    return _read(_out.value.ref, lenient: true)! as String;
  });

  // ---- Modules -------------------------------------------------------------

  /// Makes `require(name)` return [value]. `null` removes the module.
  void setModule(String name, Object? value) => _enter((arena) {
    _ok(flb_set_module(_state, _name(arena, name), _value(arena, value)));
  });

  /// What `require(name)` returns, or `null` if the module is not loaded.
  Object? module(String name) => _enter((arena) {
    _ok(flb_get_module(_state, _name(arena, name), _out));
    return _read(_out.value.ref);
  });

  /// Runs [loader] the first time Lua calls `require(name)`.
  void preload(String name, LuaFunction loader) => _enter((arena) {
    _ok(flb_preload(_state, _name(arena, name), loader._use));
  });

  /// Adds a searcher: called with a module name, it returns a loader function
  /// or a string explaining why the module was not found.
  void addSearcher(LuaFunction searcher) => _enter((arena) {
    _ok(flb_add_searcher(_state, searcher._use));
  });

  // ---- Resources -----------------------------------------------------------

  int get memoryUsed => _closed ? 0 : flb_memory_used(_state);
  int get memoryLimit => _closed ? 0 : flb_memory_limit(_state);
  set memoryLimit(int bytes) {
    _check();
    flb_set_memory_limit(_state, bytes);
  }

  /// The longest that one call into Lua may run before it fails with
  /// [LuaStatus.interrupted] and the message `timed out after ...`; `null`,
  /// the default, for no limit. Lua cannot catch the failure, and the
  /// runtime stays usable.
  ///
  /// Lua blocks the isolate while it runs, so on the UI isolate this bounds
  /// how long a script can freeze the app: an endless loop becomes an error.
  /// The clock starts each time Dart enters Lua and counts the Dart
  /// functions Lua calls. The time a call waits for a `Future` (see
  /// [LuaFunction.callAsync]) is not counted, since the isolate is free
  /// then, and the clock starts again when the call continues; a
  /// `LuaWorker` `timeout` bounds the whole call instead.
  ///
  /// The limit stops Lua code at its next instruction: a Dart function, or a
  /// function of the Lua standard library (a slow `string.find` pattern),
  /// is not stopped until it returns. Except on Windows, a script does not
  /// run slower for having a limit: the deadline is watched from another
  /// thread, which signals this one (`SIGURG`) when it passes. Set from a Dart function that Lua
  /// called, the limit also applies to the running call, from that moment.
  Duration? get timeLimit {
    final microseconds = _closed ? 0 : flb_time_limit(_state);
    return microseconds == 0 ? null : Duration(microseconds: microseconds);
  }

  set timeLimit(Duration? limit) {
    _check();
    if (limit != null && limit <= Duration.zero) {
      throw ArgumentError.value(limit, 'timeLimit', 'must be positive');
    }
    flb_set_time_limit(_state, limit?.inMicroseconds ?? 0);
  }

  /// Runs a full garbage collection cycle.
  void collectGarbage() => _enter((arena) {
    _ok(flb_gc(_state, FLB_GC_COLLECT));
  });

  /// Stops the running Lua code with a [LuaStatus.interrupted] failure that
  /// Lua cannot catch; a call whose Lua code caught it and returned fails as
  /// well. Calls that wait for a `Future` (see [LuaFunction.callAsync]) fail
  /// in the same way, at once. It has no effect while no Lua code runs or
  /// waits.
  ///
  /// Lua blocks this isolate while it runs, so call it from a host function
  /// that Lua calls. To stop code that runs too long, set [timeLimit]; to
  /// stop it from outside at any moment, run it in a `LuaWorker` and use
  /// its `timeout` or `interrupt`.
  void interrupt() {
    if (_closed) return;
    flb_interrupt(_state);
    _stopWaiting(
      () => LuaBridgeException('interrupted', status: LuaStatus.interrupted),
    );
  }

  void _stopWaiting(Object Function() error) {
    for (final wait in _waiting.toList()) {
      wait.stop(error());
    }
  }

  /// Idempotent. Every handle and generated proxy fails with [StateError]
  /// afterwards, and so does every call that waits for a `Future`.
  void close() {
    if (_closed) return;
    if (_depth > 0) {
      throw StateError('Cannot close LuaRuntime during a callback');
    }
    _closed = true;
    try {
      flb_close(_state);
    } finally {
      _runtimes.remove(_state.address);
      _stateFinalizer.detach(this);
      flb_state_release(_state.cast());
      _functions.clear();
      _objects.clear();
      _hostErrors.clear();
      _moduleTables.clear();
      _moduleIds.clear();
      _loadedSources.clear();
      _stopWaiting(() => StateError('LuaRuntime is closed'));
    }
  }

  // ---- Generated bindings --------------------------------------------------

  /// Executes a text chunk that returns a module table. The table is available
  /// to generated APIs and require(). Bytecode is deliberately unsupported.
  void loadModule(String module, {required String source}) {
    _moduleName(module);
    final chunk = load(source, name: module);
    final List<Object?> results;
    try {
      results = chunk.call();
    } finally {
      chunk.release();
    }
    final table = results.isEmpty ? null : results.first;
    for (final extra in results.skip(1)) {
      if (extra is LuaRef) extra.release();
    }
    if (table is! LuaTable) {
      if (table is LuaRef) table.release();
      throw LuaBridgeException("module '$module' must return a table");
    }
    _moduleTables[module]?.release();
    setModule(module, table);
    _moduleTables[module] = table;
    _loadedSources[module] = source;
  }

  /// Loads generated protocol glue once per runtime. Generated API helpers use
  /// this method so applications only need to provide their business module.
  void ensureModule(String module, {required String source}) {
    _check();
    if (_loadedSources[module] == source) return;
    loadModule(module, source: source);
  }

  /// Generator support; application code uses the generated API constructor.
  @internal
  LuaBinding bindLua({required String module, required List<String> methods}) {
    _moduleName(module);
    final table = _moduleTable(module);
    for (final method in methods) {
      final value = table.get(method, raw: true);
      if (value is! LuaFunction) {
        if (value is LuaRef) value.release();
        throw LuaBridgeException('declared Lua method is missing: $method');
      }
      value.release();
    }
    return LuaBinding._(this, module);
  }

  /// Generator support; passing null unregisters an interface.
  @internal
  void registerDart({
    required String module,
    required Map<String, BridgeHostMethod>? methods,
  }) {
    _moduleName(module);
    final previous = _moduleIds[module] ?? const <String, int>{};
    if (methods == null) {
      setModule(module, null);
      previous.values.forEach(_functions.remove);
      _moduleIds.remove(module);
      return;
    }
    final ids = <String, int>{
      for (final name in methods.keys) name: previous[name] ?? _nextId++,
    };
    final handlers = <int, _HostFunction>{
      for (final entry in methods.entries)
        ids[entry.key]!: _HostFunction(
          entry.value.invoke,
          isVoid: entry.value.isVoid,
          byValue: true,
          pinned: true,
        ),
    };
    // The handlers must be in place before Lua can see the functions, and the
    // previous ones stay until the new module table is installed.
    final replaced = {
      for (final id in handlers.keys)
        if (_functions.containsKey(id)) id: _functions[id]!,
    };
    _functions.addAll(handlers);
    try {
      _enter((arena) {
        final entries = <Object, Object?>{};
        final created = <LuaFunction>[];
        try {
          for (final entry in ids.entries) {
            _ok(
              flb_function_new(
                _state,
                entry.value,
                FLB_FUNCTION_BY_VALUE,
                _int64,
              ),
            );
            final function = LuaFunction._(this, _int64.value);
            created.add(function);
            entries[entry.key] = function;
          }
          _ok(
            flb_set_module(
              _state,
              _name(arena, module),
              _value(arena, entries),
            ),
          );
        } finally {
          for (final function in created) {
            function.release();
          }
        }
      });
    } catch (_) {
      handlers.keys.forEach(_functions.remove);
      _functions.addAll(replaced);
      rethrow;
    }
    for (final id in previous.values) {
      if (!handlers.containsKey(id)) _functions.remove(id);
    }
    _moduleIds[module] = ids;
  }

  LuaTable _moduleTable(String module) {
    _check();
    final table = _moduleTables[module];
    if (table == null) {
      throw LuaBridgeException("module '$module' is not loaded");
    }
    return table;
  }

  Object? _callBinding(
    LuaBinding binding,
    String method,
    List<Object?> arguments,
    bool isVoid,
  ) {
    final table = _moduleTable(binding._module);
    return _enter((arena) {
      _ok(
        flb_call_field(
          _state,
          table._use,
          _name(arena, method),
          _values(arena, arguments),
          arguments.length,
          FLB_CALL_BY_VALUE,
          _out,
          _count,
        ),
      );
      final expected = isVoid ? 0 : 1;
      if (_count.value != expected) {
        throw LuaBridgeException(
          "method '$method' must return exactly $expected values",
        );
      }
      return isVoid ? null : _read(_out.value.ref);
    });
  }

  // ---- Host callbacks ------------------------------------------------------

  void _dispatch(int id, Pointer<flb_value> arguments, int count) {
    final function = _functions[id];
    _depth++;
    try {
      if (function == null) {
        throw StateError('Dart API has been unregistered');
      }
      final result = function.invoke(_readAll(arguments, count));
      if (result is Future<Object?>) {
        _suspendFor(result, isVoid: function.isVoid);
        return;
      }
      final values = function.isVoid
          ? const <Object?>[]
          : result is LuaValues
          ? result.values
          : [result];
      using((arena) {
        _ok(flb_return(_state, _values(arena, values), values.length));
      });
    } catch (error, stackTrace) {
      final errorId = _nextId++;
      _hostErrors[errorId] = (error, stackTrace);
      using((arena) {
        final (bytes, length) = _bytes(arena, error.toString());
        flb_fail(_state, errorId, bytes, length);
      });
    } finally {
      _depth--;
    }
  }

  /// Suspends the Lua code that called a Dart function until [future]
  /// completes; the resume that runs it returns, and [_drive] waits.
  void _suspendFor(Future<Object?> future, {required bool isVoid}) {
    final allowed = flb_can_yield(_state);
    if (allowed != 1) {
      future.ignore();
      throw StateError(
        allowed == 0
            ? 'A Dart function returned a Future to Lua code that Dart runs '
                  'synchronously, which cannot wait for it. Run that Lua code '
                  'with LuaFunction.callAsync, or declare the contract method '
                  'as returning a Future'
            : 'A Dart function returned a Future where Lua cannot wait for '
                  'it: in a coroutine that Lua created, in a function called '
                  'by a C function such as table.sort or string.gsub, or in '
                  'Lua code that a Dart function called synchronously',
      );
    }
    _suspensions.last = _Pending(future, isVoid: isVoid);
    using((arena) {
      _ok(flb_yield(_state, _values(arena, const []), 0));
    });
  }

  /// Runs [thread] until it returns or yields by itself, waiting for every
  /// future of a Dart function that suspended it: Lua then receives the
  /// value, or the error raised by the call. Throws what [interrupt] or
  /// [close] stopped the wait with.
  Future<List<Object?>> _drive(
    LuaThread thread,
    List<Object?> arguments,
    int flags,
  ) async {
    var (results, pending) = _resumeOnce(thread, arguments, flags, null);
    while (pending != null) {
      final wait = _Wait()..listen(pending.future);
      _waiting.add(wait);
      try {
        await wait._done.future;
      } finally {
        _waiting.remove(wait);
      }
      final stopped = wait.stopped;
      if (stopped != null) throw stopped;
      final value = wait.value;
      final failure = wait.failure;
      (results, pending) = _resumeOnce(
        thread,
        failure != null || pending.isVoid
            ? const []
            : value is LuaValues
            ? value.values
            : [value],
        flags,
        failure,
      );
    }
    return results;
  }

  (List<Object?>, _Pending?) _resumeOnce(
    LuaThread thread,
    List<Object?> arguments,
    int flags,
    (Object, StackTrace)? failure,
  ) => _enter((arena) {
    _suspensions.add(null);
    final int status;
    final _Pending? pending;
    try {
      if (failure == null) {
        status = flb_resume(
          _state,
          thread._use,
          _values(arena, arguments),
          arguments.length,
          flags | FLB_RESUME_HOST_YIELD,
          _out,
          _count,
        );
      } else {
        final errorId = _nextId++;
        _hostErrors[errorId] = failure;
        final (bytes, length) = _bytes(arena, failure.$1.toString());
        status = flb_resume_failure(
          _state,
          thread._use,
          errorId,
          bytes,
          length,
          flags | FLB_RESUME_HOST_YIELD,
          _out,
          _count,
        );
      }
    } finally {
      pending = _suspensions.removeLast();
    }
    if (status != FLB_YIELD) {
      // An interruption fails the resume although its code suspended.
      pending?.future.ignore();
      _ok(status);
      return (_readAll(_out.value, _count.value), null);
    }
    return (_readAll(_out.value, _count.value), pending);
  });

  /// Ends the coroutine of an asynchronous call, however the call ended.
  void _discard(LuaThread thread) {
    if (_closed) return;
    try {
      if (!thread.isDead) thread.close();
    } on LuaBridgeException {
      // A to-be-closed variable failed; the call already has its outcome.
    } finally {
      thread.release();
    }
  }

  /// Generator support: [LuaBinding.callAsync].
  Future<Object?> _callBindingAsync(
    LuaBinding binding,
    String method,
    List<Object?> arguments,
    bool isVoid,
  ) async {
    final function = _moduleTable(binding._module).get(method, raw: true);
    if (function is! LuaFunction) {
      if (function is LuaRef) function.release();
      throw LuaBridgeException('declared Lua method is missing: $method');
    }
    final thread = function.coroutine();
    function.release();
    try {
      final results = await _drive(thread, arguments, FLB_CALL_BY_VALUE);
      if (!thread.isDead) {
        throw LuaBridgeException(
          "method '$method' yielded instead of returning",
        );
      }
      final expected = isVoid ? 0 : 1;
      if (results.length != expected) {
        throw LuaBridgeException(
          "method '$method' must return exactly $expected values",
        );
      }
      return isVoid ? null : results.single;
    } finally {
      _discard(thread);
    }
  }

  void _released(int id, bool isObject) {
    if (isObject) {
      _objects.remove(id);
    } else if (_functions[id]?.pinned == false) {
      _functions.remove(id);
    }
  }

  // ---- Plumbing ------------------------------------------------------------

  void _check() {
    if (_closed) throw StateError('LuaRuntime is closed');
  }

  T _enter<T>(T Function(Arena arena) body) {
    _check();
    if (_depth == 0) _hostErrors.clear();
    return using(body);
  }

  void _ok(int status) {
    if (status != FLB_OK) throw _failure(status);
  }

  Object _failure(int status) {
    if (status == FLB_ERROR_CLOSED) return StateError('LuaRuntime is closed');
    String text(
      Pointer<Char> Function(Pointer<flb_state>, Pointer<Size>) read,
    ) {
      final bytes = read(_state, _count);
      return _text(
        bytes.cast<Uint8>().asTypedList(_count.value),
        allowMalformed: true,
      );
    }

    final cause = _hostErrors[flb_error_host_id(_state)];
    var message = text(flb_error_message);
    final where = flb_error_source(_state, _count, _int32);
    final source = where == nullptr
        ? null
        : _text(
            where.cast<Uint8>().asTypedList(_count.value),
            allowMalformed: true,
          );
    if (status == FLB_ERROR_INTERRUPTED && message == 'timed out') {
      message = 'timed out after $timeLimit';
    }
    return LuaBridgeException(
      message,
      status: switch (status) {
        FLB_ERROR_SYNTAX => LuaStatus.syntax,
        FLB_ERROR_MEMORY => LuaStatus.memory,
        FLB_ERROR_HANDLER => LuaStatus.handler,
        FLB_ERROR_ARGUMENT => LuaStatus.argument,
        FLB_ERROR_INTERRUPTED => LuaStatus.interrupted,
        FLB_ERROR_HOST => LuaStatus.host,
        _ => LuaStatus.runtime,
      },
      traceback: text(flb_error_traceback),
      cause: cause?.$1,
      causeStackTrace: cause?.$2,
      source: source,
      line: source == null ? null : _int32.value,
    );
  }

  Pointer<Char> _name(Arena arena, String? name) =>
      name == null ? nullptr : name.toNativeUtf8(allocator: arena).cast();

  (Pointer<Char>, int) _bytes(Arena arena, Object text) {
    final bytes = switch (text) {
      String() => utf8.encode(text),
      Uint8List() => text,
      _ => throw ArgumentError.value(text, 'code', 'must be String or bytes'),
    };
    final native = arena<Uint8>(bytes.length + 1);
    native.asTypedList(bytes.length).setAll(0, bytes);
    return (native.cast(), bytes.length);
  }

  Pointer<flb_value> _value(Arena arena, Object? value) {
    final native = arena<flb_value>();
    _write(arena, native.ref, value, 0);
    return native;
  }

  Pointer<flb_value> _values(Arena arena, List<Object?> values) {
    if (values.isEmpty) return nullptr;
    final native = arena<flb_value>(values.length);
    for (var i = 0; i < values.length; i++) {
      _write(arena, (native + i).ref, values[i], 0);
    }
    return native;
  }

  void _write(Arena arena, flb_value slot, Object? value, int depth) {
    void pairs(int count, Iterable<(Object?, Object?)> entries) {
      if (depth >= 64) {
        throw LuaBridgeException('Bridge value exceeds nesting limit');
      }
      final items = count == 0 ? nullptr : arena<flb_value>(count * 2);
      var i = 0;
      for (final (key, item) in entries) {
        _write(arena, (items + i++).ref, key, depth + 1);
        _write(arena, (items + i++).ref, item, depth + 1);
      }
      slot
        ..type = FLB_TABLE_VALUE
        ..items = items
        ..length = count;
    }

    switch (value) {
      case null:
        slot.type = FLB_NIL;
      case bool():
        slot
          ..type = FLB_BOOLEAN
          ..i = value ? 1 : 0;
      case int():
        slot
          ..type = FLB_INTEGER
          ..i = value;
      case double():
        slot
          ..type = FLB_NUMBER
          ..n = value;
      case String() || Uint8List():
        final (bytes, length) = _bytes(arena, value);
        slot
          ..type = FLB_STRING
          ..bytes = bytes
          ..length = length;
      case LuaRef():
        if (!identical(value.runtime, this)) {
          throw ArgumentError('The Lua value belongs to another LuaRuntime');
        }
        slot
          ..type = value._type
          ..i = value._use;
      // A typed list of numbers crosses as one block, not value by value.
      case TypedData() && List<double>():
        final block = value.isEmpty ? nullptr : arena<Double>(value.length);
        if (value.isNotEmpty) block.asTypedList(value.length).setAll(0, value);
        slot
          ..type = FLB_NUMBERS
          ..bytes = block.cast()
          ..length = value.length;
      case TypedData() && List<int>():
        final block = value.isEmpty ? nullptr : arena<Int64>(value.length);
        if (value.isNotEmpty) block.asTypedList(value.length).setAll(0, value);
        slot
          ..type = FLB_INTEGERS
          ..bytes = block.cast()
          ..length = value.length;
      case BridgeTable():
        pairs(
          value.entries.length,
          value.entries.entries.map((e) => (e.key, e.value)),
        );
      case Map():
        pairs(value.length, value.entries.map((e) => (e.key, e.value)));
      case List():
        var index = 1;
        pairs(value.length, value.map((item) => (index++, item)));
      default:
        throw LuaTypeException('value', 'a value Lua can hold', value);
    }
  }

  /// Decodes one value. Tables received by value become [BridgeTable]s.
  Object? _read(flb_value value, {bool lenient = false}) {
    switch (value.type) {
      case FLB_NIL:
        return null;
      case FLB_BOOLEAN:
        return value.i != 0;
      case FLB_INTEGER:
        return value.i;
      case FLB_NUMBER:
        return value.n;
      case FLB_STRING:
        final bytes = value.bytes.cast<Uint8>().asTypedList(value.length);
        if (lenient) return _text(bytes, allowMalformed: true);
        // Text when it is text, and the bytes otherwise: see [luaBytes].
        try {
          return _text(bytes);
        } on FormatException {
          return Uint8List.fromList(bytes);
        }
      case FLB_TABLE:
        return LuaTable._(this, value.i);
      case FLB_FUNCTION:
        return LuaFunction._(this, value.i);
      case FLB_THREAD:
        return LuaThread._(this, value.i);
      case FLB_USERDATA:
        return LuaUserdata._(this, value.i, value.id);
      case FLB_LIGHTUSERDATA:
        return Pointer<Void>.fromAddress(value.i);
      case FLB_TABLE_VALUE:
        return BridgeTable({
          for (var i = 0; i < value.length; i++)
            _read((value.items + 2 * i).ref)!: _read(
              (value.items + 2 * i + 1).ref,
            ),
        });
      default:
        throw LuaBridgeException('Invalid native value type ${value.type}');
    }
  }

  /// Decodes values the host now owns. Handles are created for every
  /// reference before anything that can throw, so none is leaked.
  List<Object?> _readAll(Pointer<flb_value> items, int count) {
    final result = List<Object?>.filled(count, null);
    for (var i = 0; i < count; i++) {
      final type = (items + i).ref.type;
      if (type >= FLB_TABLE && type <= FLB_THREAD) {
        result[i] = _read((items + i).ref);
      }
    }
    for (var i = 0; i < count; i++) {
      final type = (items + i).ref.type;
      if (type < FLB_TABLE || type > FLB_THREAD) {
        result[i] = _read((items + i).ref);
      }
    }
    return result;
  }
}

/// A handle to a Lua value that lives in the Lua state. It keeps the value
/// alive until [release] is called or the handle is garbage collected.
sealed class LuaRef implements Finalizable {
  LuaRef._(this.runtime, this._ref)
    : _token = flb_token_new(runtime._state, _ref) {
    if (_token != nullptr) _tokenFinalizer.attach(this, _token, detach: this);
  }

  final LuaRuntime runtime;
  final int _ref;
  final Pointer<Void> _token;
  bool _released = false;
  int get _type;

  int get _use {
    runtime._check();
    if (_released) throw StateError('The Lua value has been released');
    return _ref;
  }

  /// Lets Lua collect the value now instead of waiting for Dart's collector.
  void release() {
    if (_released) return;
    _released = true;
    if (_token != nullptr) {
      _tokenFinalizer.detach(this);
      flb_token_release(_token);
    }
  }

  /// Whether both handles refer to the same Lua value.
  bool sameAs(LuaRef other) => runtime._enter((arena) {
    runtime._ok(
      flb_equals(
        runtime._state,
        runtime._value(arena, this),
        runtime._value(arena, other),
        runtime._int32,
      ),
    );
    return runtime._int32.value != 0;
  });

  @override
  String toString() => runtime.isClosed || _released
      ? '$runtimeType(released)'
      : runtime.describe(this);
}

final class LuaTable extends LuaRef {
  LuaTable._(super.runtime, super.ref) : super._();
  @override
  int get _type => FLB_TABLE;

  /// `table[key]`. With [raw], metamethods are bypassed.
  Object? get(Object? key, {bool raw = false}) => runtime._enter((arena) {
    final r = runtime;
    r._ok(flb_get(r._state, _use, r._value(arena, key), raw ? 1 : 0, r._out));
    return r._read(r._out.value.ref);
  });

  /// `table[key] = value`. With [raw], metamethods are bypassed.
  void set(Object? key, Object? value, {bool raw = false}) =>
      runtime._enter((arena) {
        final r = runtime;
        r._ok(
          flb_set(
            r._state,
            _use,
            r._value(arena, key),
            r._value(arena, value),
            raw ? 1 : 0,
          ),
        );
      });

  Object? operator [](Object? key) => get(key);
  void operator []=(Object? key, Object? value) => set(key, value);

  /// `#table`.
  int get length => runtime._enter((arena) {
    final r = runtime;
    r._ok(flb_length(r._state, _use, 0, r._int64));
    return r._int64.value;
  });

  /// A snapshot of every key and value.
  Map<Object, Object?> get entries => runtime._enter((arena) {
    final r = runtime;
    r._ok(flb_pairs(r._state, _use, r._out, r._count));
    final values = r._readAll(r._out.value, r._count.value * 2);
    return {
      for (var i = 0; i < values.length; i += 2) values[i]!: values[i + 1],
    };
  });

  /// The values at `1..#table`.
  List<Object?> get sequence => runtime._enter((arena) {
    final r = runtime;
    r._ok(flb_sequence(r._state, _use, r._out, r._count));
    return r._readAll(r._out.value, r._count.value);
  });

  /// The values at `1..#table` as floating point numbers, copied in one
  /// block. Integers are converted.
  ///
  /// For a long array of numbers, this takes a fraction of the time of
  /// [sequence] and [toDart], and it has no limit on the length. Fails with
  /// [LuaStatus.argument] if a value is not a number; a string is never
  /// converted.
  ///
  /// The other direction needs no method: a `Float64List` or `Float32List`
  /// given to Lua, as an argument or as a value to store, becomes a table
  /// of floats in the same way, and a typed list of integers (`Int64List`,
  /// `Int32List`, ...) a table of integers. A `Uint8List` is a Lua string.
  Float64List toFloat64List() => runtime._enter((arena) {
    final r = runtime;
    r._ok(flb_numbers(r._state, _use, FLB_NUMBERS, r._out));
    final block = r._out.value.ref;
    return Float64List.fromList(
      block.bytes.cast<Double>().asTypedList(block.length),
    );
  });

  /// The values at `1..#table` as integers, copied in one block. A float
  /// with an integer value (`2.0`) is converted.
  ///
  /// Fails with [LuaStatus.argument] if a value is not a number with an
  /// exact integer value. See [toFloat64List].
  Int64List toInt64List() => runtime._enter((arena) {
    final r = runtime;
    r._ok(flb_numbers(r._state, _use, FLB_INTEGERS, r._out));
    final block = r._out.value.ref;
    return Int64List.fromList(
      block.bytes.cast<Int64>().asTypedList(block.length),
    );
  });

  /// Calls `table.name(arguments...)`.
  List<Object?> call(String name, [List<Object?> arguments = const []]) =>
      _invoke(name, arguments, flb_call_field);

  /// Calls `table:name(arguments...)`.
  List<Object?> callMethod(String name, [List<Object?> arguments = const []]) =>
      _invoke(name, arguments, flb_call_method);

  List<Object?> _invoke(
    String name,
    List<Object?> arguments,
    int Function(
      Pointer<flb_state>,
      int,
      Pointer<Char>,
      Pointer<flb_value>,
      int,
      int,
      Pointer<Pointer<flb_value>>,
      Pointer<Size>,
    )
    function,
  ) => runtime._enter((arena) {
    final r = runtime;
    r._ok(
      function(
        r._state,
        _use,
        r._name(arena, name),
        r._values(arena, arguments),
        arguments.length,
        0,
        r._out,
        r._count,
      ),
    );
    return r._readAll(r._out.value, r._count.value);
  });

  LuaTable? get metatable => runtime._enter((arena) {
    final r = runtime;
    r._ok(flb_get_metatable(r._state, _use, r._int64));
    return r._int64.value == 0 ? null : LuaTable._(r, r._int64.value);
  });

  set metatable(LuaTable? value) => runtime._enter((arena) {
    runtime._ok(flb_set_metatable(runtime._state, _use, value?._use ?? 0));
  });

  /// A deep copy as plain Dart data, read without running metamethods. A
  /// table whose keys are exactly `1..n` becomes a `List`, any other table a
  /// `Map` (an empty table is an empty `Map`), with `int` and `String` keys.
  ///
  /// Fails if the table holds a cycle, a function, a userdata, a coroutine
  /// or a key that is not a string or an integer, and if it is nested more
  /// than 64 levels deep or has more than 100000 keys and values in total
  /// (about 50000 entries). Read such tables through the handle instead:
  /// [get], [entries], [sequence], and a long array of numbers with
  /// [toFloat64List] or [toInt64List].
  ///
  /// A string that is not valid UTF-8 is copied as a `Uint8List`; see
  /// [luaBytes].
  Object toDart() => runtime._enter((arena) {
    final r = runtime;
    r._ok(flb_copy(r._state, r._value(arena, this), r._out));
    return _plain(r._read(r._out.value.ref))!;
  });
}

Object? _plain(Object? value) {
  if (value is! BridgeTable) return value;
  final entries = value.entries;
  var isList = entries.isNotEmpty;
  for (var i = 1; isList && i <= entries.length; i++) {
    isList = entries.containsKey(i);
  }
  if (isList) {
    return [for (var i = 1; i <= entries.length; i++) _plain(entries[i])];
  }
  return {for (final e in entries.entries) e.key: _plain(e.value)};
}

final class LuaFunction extends LuaRef {
  LuaFunction._(super.runtime, super.ref) : super._();
  @override
  int get _type => FLB_FUNCTION;

  /// Calls the function and returns everything it returns.
  List<Object?> call([List<Object?> arguments = const []]) =>
      runtime._enter((arena) {
        final r = runtime;
        r._ok(
          flb_call(
            r._state,
            _use,
            r._values(arena, arguments),
            arguments.length,
            0,
            r._out,
            r._count,
          ),
        );
        return r._readAll(r._out.value, r._count.value);
      });

  /// The function as a binary chunk for [LuaRuntime.load].
  Uint8List dump({bool strip = false}) => runtime._enter((arena) {
    final r = runtime;
    r._ok(flb_dump(r._state, _use, strip ? 1 : 0, r._out));
    final value = r._out.value.ref;
    return Uint8List.fromList(
      value.bytes.cast<Uint8>().asTypedList(value.length),
    );
  });

  /// A coroutine running this function.
  LuaThread coroutine() => runtime._enter((arena) {
    final r = runtime;
    r._ok(flb_thread_new(r._state, _use, r._int64));
    return LuaThread._(r, r._int64.value);
  });

  /// Calls the function asynchronously: when it calls a Dart function that
  /// returns a [Future], it waits for the future without blocking, and gets
  /// its value as the result of that call, or its error raised by that call.
  /// Other calls into the runtime can run while it waits.
  ///
  /// Lua can wait only in the code of the function itself and of the Lua
  /// functions it calls: not in a coroutine that Lua created, nor in a
  /// function called by a C function such as `table.sort`. There the Dart
  /// function raises an error instead.
  ///
  /// While the call waits, [LuaRuntime.interrupt] fails it with
  /// [LuaStatus.interrupted] and [LuaRuntime.close] with a [StateError].
  /// Throws a [StateError] if the function yields instead of returning.
  Future<List<Object?>> callAsync([List<Object?> arguments = const []]) async {
    final thread = coroutine();
    try {
      final results = await runtime._drive(thread, arguments, 0);
      if (!thread.isDead) {
        for (final value in results) {
          if (value is LuaRef) value.release();
        }
        throw StateError('The Lua function yielded instead of returning');
      }
      return results;
    } finally {
      runtime._discard(thread);
    }
  }
}

final class LuaThread extends LuaRef {
  LuaThread._(super.runtime, super.ref) : super._();
  @override
  int get _type => FLB_THREAD;

  /// Starts or continues the coroutine and returns what it yielded or
  /// returned; check [isDead] to tell which.
  List<Object?> resume([List<Object?> arguments = const []]) =>
      runtime._enter((arena) {
        final r = runtime;
        final status = flb_resume(
          r._state,
          _use,
          r._values(arena, arguments),
          arguments.length,
          0,
          r._out,
          r._count,
        );
        if (status != FLB_YIELD) r._ok(status);
        return r._readAll(r._out.value, r._count.value);
      });

  LuaThreadStatus get status => runtime._enter((arena) {
    final r = runtime;
    r._ok(flb_thread_status(r._state, _use, r._int32));
    return LuaThreadStatus.values[r._int32.value];
  });

  bool get isDead => status == LuaThreadStatus.dead;

  /// Closes a suspended coroutine, running its pending to-be-closed variables.
  void close() => runtime._enter((arena) {
    runtime._ok(flb_thread_close(runtime._state, _use));
  });
}

final class LuaUserdata extends LuaRef {
  LuaUserdata._(super.runtime, super.ref, this._id) : super._();
  final int _id;
  @override
  int get _type => FLB_USERDATA;

  /// The Dart object given to [LuaRuntime.wrap], or `null` for a userdata
  /// that was not created by Dart.
  Object? get object => runtime._objects[_id];
}

/// Generator support: the Lua side of one generated interface.
@internal
class LuaBinding {
  LuaBinding._(this._runtime, this._module);
  final LuaRuntime _runtime;
  final String _module;
  Object? call(String method, List<Object?> arguments, {bool isVoid = false}) =>
      _runtime._callBinding(this, method, arguments, isVoid);

  /// Like [call], for a method that may wait for asynchronous Dart APIs.
  Future<Object?> callAsync(
    String method,
    List<Object?> arguments, {
    bool isVoid = false,
  }) => _runtime._callBindingAsync(this, method, arguments, isVoid);
}

/// Generator support: one Dart method callable from Lua.
@internal
class BridgeHostMethod {
  const BridgeHostMethod(this.invoke, {this.isVoid = false});
  final Object? Function(List<Object?> arguments) invoke;
  final bool isVoid;
}

void _moduleName(String name) {
  if (name.isEmpty || name.contains('\u0000')) {
    throw ArgumentError.value(
      name,
      'module',
      'must be a nonempty name without NUL',
    );
  }
}

/// The native state of [runtime] and a reference token that keeps the state
/// allocated after the runtime closes, as addresses that can cross isolates.
/// Internal to the package (`LuaWorker`); not exported.
///
/// `flb_interrupt` and `flb_token_release` are thread safe, so another isolate
/// may interrupt the runtime through `state` until it releases `token`.
({int state, int token}) luaInterruptHandle(LuaRuntime runtime) {
  final table = runtime.table();
  final token = table._token;
  if (token == nullptr) {
    throw LuaBridgeException(
      'Could not create an interrupt handle',
      status: LuaStatus.memory,
    );
  }
  // The caller owns the token from now on.
  _tokenFinalizer.detach(table);
  table._released = true;
  return (state: runtime._state.address, token: token.address);
}
