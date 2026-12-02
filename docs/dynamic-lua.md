# Loading Lua at runtime

An app built with flutter_lua_bridge reads its Lua as text when it creates a
runtime, usually from `assets/lua/`. The same text can come from anywhere: a
server, a file, a database. This is how business logic changes without a new
app release. This page covers what a delivered script can change, the
conditions it must meet, and a loading flow that never leaves the app
without working Lua.

It builds on the `battle` example of [Getting started](getting-started.md).

## What a script can and cannot change

The contract (`lib/bridge/battle.dart`) is compiled into the app. So is the
Lua glue generated from it: the `battle_bridge` module lives inside
`battle.g.dart`, not in a file you deliver. A delivered script therefore
replaces **the implementation** of a contract, never the contract itself.

| Can change with a delivered script | Needs a new app release |
| --- | --- |
| The body of every `@LuaApi` method: formulas, rules, tables of data | Adding, removing or renaming a method, a parameter or a field |
| Helper modules the implementation requires | Changing a type |
| Which `@DartApi` methods the script calls, among those the app registers | Adding a `@DartApi` method, or a Lua module the app does not load |

## Conditions a delivered script must meet

A script is accepted only if all of these hold. The "When it fails" column
is what the app sees otherwise.

| # | Condition | Why | When it fails |
| --- | --- | --- | --- |
| 1 | It is **Lua source text**, not bytecode. Compile Teal ahead of time and deliver the `assets/lua/<module>.lua` that `build_runner` writes | `loadModule` accepts text only: bytecode is not portable between Lua releases and is not verified by Lua | Loading throws `LuaBridgeException` "attempt to load a binary chunk" |
| 2 | It is built from the **same contract version** the installed app was built with | The app checks the script against its own, compiled-in contract. The generator gives the contract a fingerprint, but comparing it is up to the app (see [Versioning](#versioning)) | Depends on what changed: see the compatibility table below |
| 3 | It **returns `bridge.bindXxx(implementation)`**, where `bridge = require("<contract>_bridge")` | Binding checks, while the module loads, that the table has every contract method | A plain table with every method works too, but a missing method is then reported less precisely; a non-table result throws "module 'battle' must return a table" |
| 4 | It **implements every method** of the interface, with the Lua names of the contract | Calls are resolved by name when the client binds | Loading throws `LuaBridgeException` "BattleApi.damage is missing". Extra methods and extra table fields are ignored |
| 5 | Every argument it accepts and every value it returns **matches the contract types** | Types are part of the contract; a required data class field must be present | The call throws `LuaTypeException` (`status: LuaStatus.type`) with the `path` of the value, for example "BattleApi.run.result.a: expected Lua integer, got String (x)" |
| 6 | It is written for the app's **Lua release line** (5.4 unless the app chose otherwise) | Lua 5.3, 5.4 and 5.5 differ in syntax and semantics; Teal targets the configured line | Syntax errors throw at load; semantic differences show up as wrong results |
| 7 | It uses only the **standard libraries the runtime opened** (`LuaLibrary.safe` by default: no `io`, `os`, `debug` or native modules) | The sandbox is what makes running delivered code acceptable | Loading or calling fails, for example "attempt to index a nil value (global 'io')" |
| 8 | Every module it `require`s is **loaded by the app first** | In the app, `require` finds only modules the host provides; there is no file search path | Loading throws "module 'formulas' not found" |
| 9 | It calls only `@DartApi` methods **this app version registers** | The Dart side is compiled into the app | The call throws `LuaBridgeException` with `status: LuaStatus.runtime` and the Lua traceback |
| 10 | It stays within the **memory limit** you set and **returns promptly** | Calls are synchronous on the calling isolate | Over the limit: `LuaBridgeException` with `status: LuaStatus.memory`. A script that never returns blocks the isolate, unless it runs in a `LuaWorker`; see [Runaway scripts](#runaway-scripts) |

Conditions 4, 5 and 8 are checked by the bridge; the others are yours to
guarantee, mostly by building and testing the script with the same project
that builds the app.

## Producing a script to deliver

Deliver what the normal build produces, from the source of the app version
you target:

```sh
git checkout <the release of the app>     # the same contract as the installed app
# edit lua/src/battle.tl
dart run flutter_lua_bridge_codegen:run   # the Lua-side tests
dart run build_runner build               # type checks against the contract, writes assets/lua/
flutter test                              # optional: the Dart tests on the new Lua
```

Then publish `assets/lua/battle.lua`, and every helper module it requires,
with the metadata the app checks before loading (next section).

## Versioning

The generator writes a fingerprint of each contract, and the bridge never
compares it: what to do with a script built for another contract is the
app's decision. For `lib/bridge/battle.dart` it is in `battle.g.dart`, and as
a comment at the top of `lua/types/battle_bridge.d.tl`:

```dart
const battleContractFingerprint = "ee0e677c3ce059db";
```

It is a hash of what a Lua script sees of the contract: every interface
with its module, the Lua names and the types of methods, data class fields
and enum values. It changes with every change in the table below, and does
not change when you rename something on the Dart side only (behind
`@LuaName`), reorder declarations or edit comments. Publish each script
with the fingerprint of the contract it was built from, and keep publishing
scripts for every fingerprint still installed.

What happens to a script built for an older contract:

| Contract change | Old scripts on the new app |
| --- | --- |
| A `@LuaApi` method added | Fail to load (condition 4) |
| A `@LuaApi` method removed | Still load; the extra function is ignored |
| A field added to a data class that Lua returns | Required field: every call that returns it fails (condition 5). Nullable field: works, the field is `null` |
| A field added to a data class that Lua receives | Works; the script ignores the new field |
| A type changed | Calls fail with `kind: type` |
| A `@DartApi` method added | Works |

Requiring the same fingerprint is simpler than reasoning about each case,
and it is what the loading flow below checks. It is also stricter than
needed: the changes marked "Works" above change the fingerprint too.

## A loading flow that cannot break the app

The principle: build the new runtime completely, test it, then swap it in.
Never modify the runtime the app is using.

Give the `BattleService` of the guide a constructor that takes the Lua
sources; `bundled()` replaces the guide's `start()`:

```dart
class BattleService {
  BattleService._(this._lua, this._battle);

  /// The Lua shipped with the app: always available, the last resort.
  static Future<BattleService> bundled() async => fromSources({
    'battle': await rootBundle.loadString('assets/lua/battle.lua'),
  });

  /// Loads [modules] (module name to Lua source) into a new runtime: the
  /// helpers in the order given, then `battle`. Throws if any of them fails
  /// to load, does not implement [BattleApi], or fails a test call.
  static BattleService fromSources(Map<String, String> modules) {
    final lua = LuaRuntime.create(memoryLimit: 16 << 20); // 16 MB
    try {
      registerHostApi(AppHost(), runtime: lua);
      for (final MapEntry(key: name, value: source) in modules.entries) {
        if (name != 'battle') lua.loadModule(name, source: source);
      }
      final battle = BattleApiClient.load(
        runtime: lua,
        source: modules['battle']!,
      );
      final service = BattleService._(lua, battle);
      service._selfTest();
      return service;
    } catch (_) {
      lua.close();
      rethrow;
    }
  }

  /// Type errors show up per call, not at load: call once before use.
  void _selfTest() {
    const probe = Fighter(name: 'probe', attack: 5, defense: 1, affinity: Affinity.fire);
    damage(probe, probe); // throws LuaBridgeException
  }

  // damage() and dispose() as in the guide.
}
```

Then, wherever the app updates its scripts:

```dart
class BattleScripts {
  BattleScripts(this.current);

  BattleService current;

  Future<void> update() async {
    final release = await fetchRelease(); // your server: metadata and sources

    // 1. Is it meant for this app? Same contract, same Lua line.
    if (release.contract != battleContractFingerprint) return;
    if (!LuaRuntime.luaRelease.startsWith('Lua ${release.luaLine}')) return;

    // 2. Is it really yours? A loaded script runs inside the app.
    if (!verifySignature(release)) return; // your key, your algorithm

    // 3. Build and test a separate runtime; the current one is untouched.
    final BattleService next;
    try {
      next = BattleService.fromSources(release.modules);
    } on Object catch (error) {
      reportRejectedScript(release, error);
      return;
    }

    // 4. Swap, then free the old runtime.
    final previous = current;
    current = next;
    previous.dispose();
    await storeLastKnownGood(release); // load it at the next start
  }
}
```

At startup, load the last known good release if there is one and it passes
the same checks, and fall back to `BattleService.bundled()` otherwise.

**Why a new runtime instead of reloading in place:** calling
`BattleApiClient.load` again on the runtime in use does replace the module,
and existing clients immediately call the new code. But a script that fails
halfway leaves the runtime with part of its modules replaced, and globals or
modules from the old script stay behind. A separate runtime makes the update
all or nothing, and closing the old one frees everything it held.

**Why sign:** a script runs with every capability you gave the runtime:
the libraries you opened and every `@DartApi` method you registered.
Verify a signature made with a key only your build or release process
holds (for example Ed25519) before loading. HTTPS alone protects the
transfer, not the server.

## Runaway scripts

While Lua runs, Dart waits on the calling isolate until it returns or, in
an asynchronous method, reaches a `Future` to wait for. The bridge has no
time limit of its own. What exists:

- `LuaRuntime.interrupt()` stops the running Lua code with an error that
  Lua cannot catch. The runtime checks for it every 1000 VM instructions,
  but it has to be called while Lua runs, so from Dart code that Lua calls
  (a `@DartApi` method or a `lua.function` callback). It also fails the
  asynchronous calls that wait for a `Future`, from any Dart code.
- A script you cannot fully trust or test can run in a `LuaWorker`, on a
  background isolate, so a hang does not freeze the UI. Give the call a
  `timeout` (or call `interrupt()`): the worker's runtime is interrupted from
  the calling isolate and the call fails with `LuaStatus.interrupted`. The
  same stops a call that waits for a `Future` that never completes.
  Chapter 5 of the example (`lib/chapters/worker_page.dart`) shows both.

"Cannot fully trust" means here: the app was not tested with this exact
script, so it may loop, take long or use much memory. What a script may
*do* is limited by the sandbox and by the `@DartApi` methods you register,
the same on a `LuaRuntime` and in a `LuaWorker`; a worker adds the time
limit and keeps the UI isolate free. The two are compared in the
[package README](../packages/flutter_lua_bridge/README.md#luaruntime-or-luaworker).

### A typed contract in a worker

A generated client takes a `LuaRuntime`, and `LuaWorker.call` takes a
function name and plain data. To have both, create the client inside the
worker and carry the values across yourself:

```dart
static LuaWorkerSetup _setup(String source) => (lua) {     // worker isolate
  final client = DynamicLuaApiClient.load(runtime: lua, source: source);
  lua['calculate'] = lua.function((arguments) {
    try {
      final result = client.calculate(/* input from arguments */);
      return LuaValues([true, result.value, result.implementation]);
    } on LuaBridgeException catch (error) {
      return LuaValues([false, error.status.name, error.message, error.traceback]);
    }
  });
};

final reply = await worker.call('calculate', [...], timeout: timeout); // UI isolate
```

The full class, which rebuilds `CalculationResult`, `LuaTypeException` and
`LuaBridgeException` on the calling isolate, is
`lib/chapters/typed_worker.dart` in the example, with
`test/typed_worker_test.dart`. Three things to keep:

- Catch `LuaBridgeException` in the worker and send it as values. Thrown
  through the Dart function, it would arrive as `LuaStatus.host` with the
  real failure as text.
- A timeout still arrives as `LuaStatus.interrupted`, and the worker stays
  usable.
- It is hand-written per method. The generator does not write it: wrap the
  few coarse calls that need a worker, not a whole contract.

The practical rule for delivered business logic: test it with the same
project before publishing (conditions 2 and 6), keep loops bounded by the
input, and catch `LuaBridgeException` where the app calls it.

## Failures of delivered code

A delivered script can fail in ways the bundled one never did, so decide at
each call site what the app does then. Every failure is a
`LuaBridgeException`; nothing a script does crashes the process.

```dart
int damage(Fighter attacker, Fighter defender) {
  try {
    return _battle.damage(attacker, defender);
  } on LuaBridgeException catch (error) {
    // status: runtime (traceback), type (LuaTypeException.path), host, ...
    reportScriptFailure(release, error);
    return fallbackDamage(attacker, defender);
  }
}
```

Every value a script returns is checked against the contract when Dart
decodes it, so a wrong type is a `LuaTypeException` at the call that
returned it, never a wrong value further on in the app.

## Store policies

Interpreted scripts that run in a sandbox and do not change the purpose of
the app are generally accepted, but the rules are the stores', not this
library's. Check the current App Store Review Guidelines (sections 2.5.2
and 4.7) and Google Play's policy on code downloaded at runtime before
relying on delivered scripts.
