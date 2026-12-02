/// Annotations used to describe a typed Dart / Lua bridge contract.
library;

/// Declares an interface implemented by a Lua module and called from Dart.
///
/// Every abstract method of the annotated class is part of the contract.
class LuaApi {
  const LuaApi({required this.module});

  /// The Lua module name, as passed to `require`.
  final String module;
}

/// Declares an interface implemented in Dart and exposed to Lua via require().
///
/// Every abstract method of the annotated class is part of the contract.
class DartApi {
  const DartApi({required this.module});

  /// The Lua module name, as passed to `require`.
  final String module;
}

/// Overrides a method, data class field or enum value's Lua name.
class LuaName {
  const LuaName(this.name);

  final String name;
}
