# Loading Lua at runtime

> **A technical exploration.** This page shows how it can be done. It is
> not a guarantee that it is fit for production or allowed by an app
> store; read [Store compliance](store-compliance.md) first.

The app reads its Lua as text when it loads a module, usually from
`assets/lua/`. The text can come from anywhere, a server included, which
changes business logic without a store release. This page builds on the
`battle` example of [Getting started](getting-started.md).

## What a script can change

The contract and the Lua glue generated from it are compiled into the app.
A delivered script replaces **the implementation** of a contract, never the
contract.

| A delivered script can change | Needs an app release |
| --- | --- |
| The body of every `@LuaApi` method: formulas, rules, data | Adding, removing or renaming a method, parameter or field |
| The helper modules it requires, if the app loads them | Changing a type |
| Which registered `@DartApi` methods it calls | A new `@DartApi` method |

## What a script must be

| A delivered script must | Otherwise |
| --- | --- |
| Be Lua **source**: the `assets/lua/<module>.lua` the build writes, not bytecode | Loading fails |
| Be built from the **same contract** as the installed app | Depends on the change; see [Versioning](#versioning) |
| Return `bridge.bindXxx(implementation)` with **every method** | Loading fails: "BattleApi.damage is missing" |
| Return values of the **contract's types** | That call throws a `LuaTypeException` with the value's `path` |
| Target the app's **Lua release** (5.4 unless it chose another) | Syntax errors, or different results |
| Use only what the **sandbox** opens (no `io`, `os`, `debug` by default) | "attempt to index a nil value (global 'io')" |
| `require` only modules the **app loaded** first | "module 'formulas' not found" |
| Stay under the **memory limit** and **return promptly** | `LuaStatus.memory`; a script that runs longer than the runtime's `timeLimit` fails with `LuaStatus.interrupted`. Without a limit, a script that never returns blocks the isolate, unless it runs in a [`LuaWorker`](runtime-api.md#a-background-isolate) |

The bridge checks the methods, the types and the modules. The rest is
yours: build and test the script with the same source as the app release
it targets.

```sh
git checkout <the app release>             # the same contract as the installed app
dart run flutter_lua_bridge_codegen:run    # Lua tests
dart run build_runner build                # type checks, writes assets/lua/
```

Then publish `assets/lua/battle.lua`, the helper modules it requires, and
the metadata the app checks before loading (below).

## Versioning

The generator writes a fingerprint of each contract into the `.g.dart`
file:

```dart
const battleContractFingerprint = "ee0e677c3ce059db";
```

It is a hash of what Lua sees of the contract: modules, Lua names and
types. Renaming on the Dart side only, reordering or editing comments
doesn't change it. Publish each script with the fingerprint it was built
for, and keep publishing for every fingerprint still installed. The bridge
never compares it; the app decides.

What an old script does on a new contract:

| Contract change | Old script |
| --- | --- |
| A `@LuaApi` method added | Fails to load |
| A `@LuaApi` method removed | Loads; the extra function is ignored |
| A required field added to a data class Lua returns | Every call that returns it fails |
| A nullable field added, or a field added to a class Lua receives | Works |
| A type changed | Calls fail with `LuaStatus.type` |
| A `@DartApi` method added | Works |

Requiring the same fingerprint is the simple rule, and the one used below.
It is stricter than needed: the "Works" changes change the fingerprint
too.

## Swapping scripts safely

Build a new runtime with the new script, test it, then swap it in. Never
reload the runtime the app is using: a script that fails halfway would
leave it half replaced.

```mermaid
flowchart TB
  fetch["Fetch a release<br/>metadata and Lua sources"]
  checks{{"Fingerprint, Lua release<br/>and signature all match?"}}
  build["<b>fromSources</b><br/>a new runtime: load the modules, make a test call"]
  swap["Swap it in, close the old runtime,<br/>store the release as the last known good"]
  keep["Keep the scripts in use<br/>and report why"]
  fetch --> checks
  checks -- yes --> build
  checks -- no --> keep
  build -- loads and answers --> swap
  build -- throws --> keep
```

Give the `BattleService` of the guide a constructor that takes the Lua
sources:

```dart
/// Loads [modules] (name to source) into a new runtime: the helpers, then
/// `battle`. Throws if one fails to load or the test call fails.
static BattleService fromSources(Map<String, String> modules) {
  final lua = LuaRuntime.create(memoryLimit: 16 << 20);
  try {
    registerHostApi(AppHost(), runtime: lua);
    for (final MapEntry(key: name, value: source) in modules.entries) {
      if (name != 'battle') lua.loadModule(name, source: source);
    }
    final battle = BattleApiClient.load(runtime: lua, source: modules['battle']!);
    // Types are checked per call, not at load: call once before use.
    const probe = Fighter(name: 'probe', attack: 5, defense: 1);
    battle.damage(probe, probe);
    return BattleService._(lua, battle);
  } catch (_) {
    lua.close();
    rethrow;
  }
}
```

Then, where the app updates its scripts:

```dart
Future<void> update() async {
  final release = await fetchRelease(); // your server: metadata and sources
  if (release.contract != battleContractFingerprint) return;     // built for this app?
  if (!LuaRuntime.luaRelease.startsWith('Lua ${release.luaLine}')) return;
  if (!verifySignature(release)) return;                         // really yours?

  final BattleService next;
  try {
    next = BattleService.fromSources(release.modules);
  } on Object catch (error) {
    reportRejectedScript(release, error);
    return;
  }
  final previous = current;
  current = next;
  previous.dispose();
  await storeLastKnownGood(release); // load it at the next start
}
```

At startup, load the last known good release if it passes the same checks,
and the bundled `assets/lua/` otherwise.

**Sign what you deliver.** A script runs with every capability you gave the
runtime: the libraries you opened and every `@DartApi` method. Check a
signature made with a key only your release process holds (Ed25519, for
example) before loading. HTTPS protects the transfer, not the server.

## Scripts that may hang

A delivered script hasn't been tested with this exact app, so it may loop,
take long or use much memory. On a `LuaRuntime` it blocks the UI while it
runs. Run it in a `LuaWorker` instead, with a `timeout`: see
[A background isolate](runtime-api.md#a-background-isolate). A generated
client works inside the worker; the example's
[`typed_worker.dart`](https://github.com/yang-lile/flutter_lua_bridge/blob/main/examples/flutter_lua_bridge_example/lib/chapters/typed_worker.dart)
shows how to carry its values and failures across.

## When a delivered script fails

Decide at each call site what the app does then. Every failure is a
`LuaBridgeException`, and a wrong type is caught at the call that returned
it, never further on in the app:

```dart
int damage(Fighter attacker, Fighter defender) {
  try {
    return _battle.damage(attacker, defender);
  } on LuaBridgeException catch (error) {
    reportScriptFailure(error);
    return fallbackDamage(attacker, defender);
  }
}
```
