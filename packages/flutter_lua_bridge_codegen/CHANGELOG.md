## 0.5.0

- `Uint8List` is a contract type: the bytes of a Lua string (`string` in
  Teal), for binary data that a `String` cannot hold. Parameters, results,
  fields of data classes, list elements and map values. The generated code
  uses `bridgeBytes`, so it requires `flutter_lua_bridge` 0.5.0.

## 0.4.1

- Documentation only; the generated code is the same.
- The README says what a typed contract gives you, and links to the
  documentation site, in English and Chinese:
  [Getting started](https://yang-lile.github.io/flutter_lua_bridge/getting-started.html) and the
  [code generator reference](https://yang-lile.github.io/flutter_lua_bridge/codegen-guide.html).

## 0.4.0

- Breaking: the safety levels `O1`, `O2` and `O3` are removed. Every
  generated client `implements` its interface, returns the declared type
  (`T` or `Future<T>`) and throws `LuaBridgeException`; this is what `O3`
  did. The checks `O1` made in Lua repeated the ones the Dart codecs make,
  and the `pcall` of `O1`/`O2` repeated the protection of the runtime and
  lost the Lua traceback.
  - Delete `optimization` from the builder options in `build.yaml` (the
    build fails with a message while it is there) and from `@LuaApi(...)`.
  - Replace a `switch` on `LuaSuccess`/`LuaFailure` with the plain call and
    catch `LuaBridgeException`: `status` replaces `kind`, and a value that
    breaks the contract is a `LuaTypeException` with its `path`.
  - Run the generator again. The Lua glue now only asserts that a bound
    table has every method, and a table may be bound to several interfaces.
- Each part contains `const <name>ContractFingerprint`, also written as a
  comment in `<name>_bridge.d.tl`: a hash of the contract as a Lua script
  sees it (modules, Lua names, types). The bridge does not compare it; an
  application that loads scripts from a server can.
- Generated parts start with
  `// ignore_for_file: invalid_use_of_internal_member`: the support names
  of `flutter_lua_bridge` they use are `@internal` from 0.4.0.
- `pubspec.yaml` declares the platforms of `flutter_lua_bridge` (Android,
  iOS, macOS, Linux, Windows), so that pub.dev lists the same ones for
  every package. The web is not supported.
- Requires Dart 3.13 (Flutter 3.47) instead of Dart 3.14 (Flutter 3.50).
  The newest stable Flutter is still the one the package is developed on.
- Requires `flutter_lua_bridge` 0.4.0 and
  `flutter_lua_bridge_codegen_annotation` 0.3.0.

## 0.3.0

- Contract methods may return `Future<T>` or `Future<void>`. An asynchronous
  `@DartApi` method is plain `async` Dart that Lua calls as an ordinary
  function; an asynchronous `@LuaApi` method returns
  `Future<LuaCallResult<T>>` (O1/O2) or `Future<T>` (O3) and may wait for
  them. Teal sees plain functions.
- `Future` parameters, nullable or nested futures, `FutureOr` and `Stream`
  are rejected with an error that names the method.
- Requires `flutter_lua_bridge` 0.3.0, which has `LuaFunction.callAsync`.
  Synchronous contracts generate the same code as before.

## 0.2.0

- Require Dart 3.14 (Flutter 3.50), `analyzer` 14.7, `build` 5 and
  `source_gen` 4.3.
- `dart run build_runner build` no longer needs `--force-jit`.

## 0.1.1

- Support `analyzer` 8.4 to 14 and `build` 4 or 5. The reader no longer uses
  the `isSynthetic` getters that analyzer 10 deprecates and 14 removes.

## 0.1.0

- Initial release.
- `build_runner` builders for `flutter_lua_bridge` contracts: `bridge`
  generates the Dart part file (clients, host registration, codecs and the
  embedded Lua glue), `teal_types` the Teal declarations
  (`lua/types/<name>_bridge.d.tl`), and `teal` compiles `lua/src` to
  `assets/lua` (Teal compiled, Lua copied).
- Teal 0.24.8 is bundled (`lib/src/teal/tl.lua`) and runs on
  `flutter_lua_bridge`'s own Lua runtime; no Lua toolchain is installed.
- Safety levels `O1` (validators and `pcall`, `LuaCallResult<T>`), `O2`
  (`pcall` only) and `O3` (direct calls, `LuaBridgeException`), set in
  `build.yaml` or per interface.
- Contract interfaces may implement plain abstract interfaces, so one set of
  methods can be bound at several safety levels.
- `dart run flutter_lua_bridge_codegen:init` scaffolds the directories,
  `build.yaml`, `tlconfig.lua` and `lua/test/main.tl`.
- `dart run flutter_lua_bridge_codegen:run` runs Lua and Teal entries
  (`main.tl`, `*_test.tl`) without the app, with `--watch`.
