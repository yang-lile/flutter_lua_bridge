/// Why a Lua operation failed. Every failure of the bridge is a
/// [LuaBridgeException] with one of these in [LuaBridgeException.status]:
///
/// | Status | Who has to change something |
/// | --- | --- |
/// | [syntax], [runtime], [handler] | the Lua script; read the traceback |
/// | [type] | the Lua script or the contract; read the path |
/// | [host] | the Dart function Lua called; read the cause |
/// | [memory], [interrupted] | the limits the application set |
/// | [argument], [bridge] | the Dart code that calls the bridge |
enum LuaStatus {
  /// An error raised by Lua code.
  runtime,

  /// The chunk could not be compiled.
  syntax,

  /// The memory limit was reached or the system ran out of memory.
  memory,

  /// An error was raised while handling another error.
  handler,

  /// The operation was given a value it cannot use.
  argument,

  /// The run was stopped with `LuaRuntime.interrupt`.
  interrupted,

  /// A Dart function called from Lua threw; see [LuaBridgeException.cause].
  host,

  /// A value does not have the type the contract declares; the exception is
  /// a [LuaTypeException].
  type,

  /// The bridge was used in a way it does not support: a module that is not
  /// loaded, a method the Lua module does not have, a wrong number of results.
  bridge,
}

/// A failure of the bridge: of a script, of a Dart function Lua called, or
/// of the way the bridge was used. [status] tells which.
class LuaBridgeException implements Exception {
  LuaBridgeException(
    this.message, {
    this.status = LuaStatus.bridge,
    this.traceback = '',
    this.cause,
    this.causeStackTrace,
    this.source,
    this.line,
  });

  /// The error message, without the traceback.
  final String message;

  /// Why the operation failed.
  final LuaStatus status;

  /// The Lua traceback, empty when Lua code was not running.
  final String traceback;

  /// The Dart error thrown by a host function, when [status] is
  /// [LuaStatus.host].
  final Object? cause;
  final StackTrace? causeStackTrace;

  /// The chunk in which the error was raised, as Lua names it in messages:
  /// the `name` the chunk was loaded with (`config.lua`), or
  /// `[string "..."]` for a chunk loaded without one. Null when no Lua
  /// code was involved.
  ///
  /// With [line], it is where to point a user at in an editor: the position
  /// that starts the message of a runtime or syntax error, and otherwise
  /// the line that was running, as for an error object that is not a string
  /// and for an interruption or a time limit.
  final String? source;

  /// The line in [source], counted from 1, or null.
  final int? line;

  @override
  String toString() {
    final text = traceback.isEmpty
        ? message
        : traceback.startsWith(message)
        ? traceback
        : '$message\n$traceback';
    return 'LuaBridgeException (${status.name}): $text';
  }
}

/// A value does not have the type the contract declares.
class LuaTypeException extends LuaBridgeException {
  LuaTypeException(this.path, this.expected, this.actual)
    : super(
        '$path: expected $expected, got ${actual.runtimeType} ($actual)',
        status: LuaStatus.type,
      );

  /// Where the value is, for example `BattleApi.damage.result.amount`:
  /// the interface, the method, then `result` or the parameter name and the
  /// fields and indices down to the value.
  final String path;

  /// The type the contract declares, in words.
  final String expected;

  /// The value that was found.
  final Object? actual;
}
