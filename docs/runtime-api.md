# Runtime API

Most apps never need this page. With a typed contract
([Getting started](getting-started.md)) you call four things in Dart:
`LuaRuntime.create()`, the generated `registerXxx(...)` and
`XxxClient.load(...)`, and `close()`. Everything else is generated.

This page is for what a contract does not cover: running a snippet of Lua
without the generator, values a contract cannot describe (functions,
`dynamic` data), Dart objects in Lua, coroutines, and limits for scripts
you cannot trust to return. Read only the section you need.

| You want to | Section |
| --- | --- |
| Run some Lua and read the result | [Running Lua directly](#running-lua-directly) |
| Let Lua call a Dart function, also one that returns a `Future` | [Dart functions for Lua](#dart-functions-for-lua) |
| Make `require("name")` find your modules | [Modules](#modules) |
| Hand a Dart object to Lua | [Dart objects in Lua](#dart-objects-in-lua) |
| Drive a Lua coroutine, or free a value early | [Coroutines and handles](#coroutines-and-handles) |
| Limit what a script can reach or how much memory it uses | [Limits and the sandbox](#limits-and-the-sandbox) |
| See what a script prints | [What a script prints](#what-a-script-prints) |
| Get binary data out of a script | [Bytes](#bytes) |
| Run a slow or untrusted script without freezing the UI | [A background isolate](#a-background-isolate) |
| Know which Dart type a Lua value becomes, and read a failure | [Values and errors](#values-and-errors) |

## Running Lua directly

```dart
import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';

final lua = LuaRuntime.create(); // LuaLibrary.safe by default
try {
  print(lua.eval('return 1 + 2'));              // 3: the first result
  print(lua.run('return 1, "two"'));            // [1, two]: every result

  lua['size'] = 3;                              // write a global
  final config = lua.eval('return { size = size, tags = { "a", "b" } }') as LuaTable;
  print(config.toDart());                       // {size: 3, tags: [a, b]}
  print(config['size']);                        // 3, read through the handle

  final add = lua.load('local a, b = ... return a + b');  // compile, run later
  print(add.call([2, 3]));                      // [5]
} finally {
  lua.close();
}
```

- `run` returns every result, `eval` the first one. `load` compiles a chunk
  into a `LuaFunction` without running it; its `environment` parameter
  replaces the globals the chunk sees.
- `lua['name']` reads and writes globals; `lua.globals` is the global table.
- `lua.table(contents)` creates a table, empty or from a `Map` or `List`.
- `LuaTable` reads and writes with `[]`, `get` and `set` (pass `raw: true`
  to skip metamethods), and has `length`, `entries`, `sequence`,
  `metatable`, and `call` / `callMethod` for `t.f(...)` / `t:f(...)`.
- `toDart()` copies a table into plain `Map` and `List` values. It fails on
  tables that hold functions, userdata or cycles; read those through the
  handle instead.
- `toFloat64List()` and `toInt64List()` copy the values at `1..#table` as
  one block of numbers; see [Arrays of numbers](#arrays-of-numbers).
- `lua.describe(value)` is Lua's `tostring(value)`.

## Dart functions for Lua

```dart
lua['greet'] = lua.function((args) => 'hello ${args.first}');
print(lua.eval('return greet("lua")')); // hello lua

// Several results:
lua['divmod'] = lua.function((args) {
  final [a as int, b as int] = args;
  return LuaValues([a ~/ b, a % b]);
});
```

- The function receives the Lua arguments as a `List<Object?>` and returns
  one value, or a `LuaValues` for several.
- A Dart exception becomes a Lua error. If Lua does not catch it, the call
  fails with `LuaStatus.host` and the original error in `cause`.

### Asynchronous Dart functions

A Dart function given to Lua may return a `Future`. Lua calls it as an
ordinary function and waits for the result without blocking the isolate,
when Dart runs that Lua code asynchronously:

```dart
lua['fetch'] = lua.function((args) async {
  await Future.delayed(const Duration(milliseconds: 10)); // a network call, say
  return 'body of ${args.single}';
});

final length = lua.load('''
  local body = fetch(...)            -- waits here; other Dart code keeps running
  return #body
''');

print(await length.callAsync(['/home'])); // [13]
```

- A failed future raises a Lua error at the call, which `pcall` can catch.
- Lua code that Dart runs synchronously (`call`, `run`, `eval`) cannot wait:
  the Dart function raises an error that says so. With generated contracts,
  declare the method as returning a `Future`; see
  [Asynchronous methods](codegen-guide.md#asynchronous-methods).
- Lua waits only in the code `callAsync` runs and the Lua functions it
  calls. A coroutine that Lua created, a function called by a C function
  (the comparison of `table.sort`, the replacement of `string.gsub`) and
  Lua that a Dart function called synchronously cannot wait; the Dart
  function raises an error there too.
- While a call waits, the runtime stays usable and other calls run in
  between; they share the same Lua globals.
- `lua.interrupt()` fails the calls that wait with `LuaStatus.interrupted`,
  and `lua.close()` with a `StateError`, both at once. The work behind the
  future is not cancelled; its result is dropped.

## Modules

In the app, `require` finds only the modules the app provides; nothing is
read from files.

```dart
lua.loadModule('formulas', source: formulasSource); // runs it; it must return a table
lua.run('local f = require("formulas") ...');
```

| Member | Does |
| --- | --- |
| `loadModule(name, source: ...)` | Runs Lua source that returns a table and registers it as the module. Also what you use for a helper module that several contract implementations `require` |
| `setModule(name, value)` | Makes `require(name)` return `value`; `null` removes it |
| `module(name)` | What `require(name)` returns, or `null` |
| `preload(name, loader)` | Runs the `LuaFunction` `loader` the first time Lua requires `name` |
| `addSearcher(searcher)` | Adds a `LuaFunction` that turns a module name into a loader, or returns a string saying why it was not found |

`ensureModule` exists for generated code, which loads its glue module with
it; application code uses `loadModule`.

## Dart objects in Lua

```dart
class Counter { int value = 0; }

final type = lua.createClass('Counter');                // the shared metatable
type['__index'] = lua.table({
  'increment': lua.function((args) {
    final counter = (args.first as LuaUserdata).object as Counter;
    return ++counter.value;
  }),
});
lua['counter'] = lua.wrap(Counter(), type);
print(lua.eval('counter:increment(); return counter:increment()')); // 2
```

- `createClass(name)` creates the metatable shared by objects of one kind;
  fill it with methods as you would in Lua.
- `wrap(object, type)` hands the object to Lua as a userdata; Dart keeps it
  alive until Lua collects that userdata. `LuaUserdata.object` gives the
  object back.

## Coroutines and handles

Tables, functions, coroutines and userdata arrive in Dart as handles:
`LuaTable`, `LuaFunction`, `LuaThread` and `LuaUserdata`, all `LuaRef`.

```dart
final counter = lua.load('for i = 1, 3 do coroutine.yield(i) end return "done"');
final thread = counter.coroutine();
while (!thread.isDead) {
  print(thread.resume()); // [1], [2], [3], then [done]
}
```

- `LuaFunction.coroutine()` creates a `LuaThread`; `resume` returns what it
  yielded or returned, `status` and `isDead` tell which, and `close` closes
  a suspended one.
- A handle keeps its Lua value alive until Dart collects the handle. Call
  `release()` to let Lua collect it sooner, for example in a loop that
  creates many. `sameAs` compares two handles.
- A handle belongs to its runtime: after `close()`, using it throws a
  `StateError`, and passing it to another runtime is an error.
- `LuaFunction.dump()` returns a binary chunk; `load` accepts one only with
  `allowBinary: true`. Never load bytecode you did not produce: it can
  crash the process. Source text is always safe to load.

## Limits and the sandbox

```dart
final lua = LuaRuntime.create(
  libraries: LuaLibrary.safe | LuaLibrary.os, // add what the script needs
  memoryLimit: 16 << 20,                       // bytes; 0 means unlimited
  timeLimit: const Duration(milliseconds: 100), // per call; null means unlimited
);
```

- `LuaLibrary.safe`, the default, leaves out `io`, `os`, `debug` and native
  module loading, so a script reaches nothing but what you give it. Combine
  the flags (`base`, `coroutine`, `table`, `string`, `math`, `utf8`,
  `require`, `io`, `os`, `debug`, `package`) to open more; `all` opens
  everything and `none` nothing.
- `memoryLimit` can also be set later; `memoryUsed` reports the current
  use. Going over it fails the call with `LuaStatus.memory`.
  `collectGarbage()` runs a full collection.

### What a script prints

Lua's own `print` writes to the standard output of the process, which
nobody sees in an Android app or a release build. A runtime sends it to
Dart instead:

```dart
final lines = <String>[];
final lua = LuaRuntime.create(onPrint: lines.add);
lua.run('print("level", 3, true)');
print(lines); // [level\t3\ttrue]: one line per print, arguments joined with tabs

lua.onPrint = null; // back to Dart's print
```

- Without `onPrint` a line goes to Dart's `print`, so it shows next to the
  output of the app: the console of `flutter run`, logcat, Xcode.
- Set `onPrint` to show the output in the app or to send it to a logger;
  `(_) {}` discards it. It can be changed at any time.
- The values are converted as Lua's `print` does, `__tostring` and
  `__name` included. Bytes that are not UTF-8 appear as `\u{FFFD}`.
- An error thrown by `onPrint` is reported to the current `Zone` and does
  not fail the script. `io.write` is not redirected.
- For a `LuaWorker`, `LuaWorker.spawn(onPrint: ...)` receives the lines
  on the isolate that spawned it; see the next section.
- `timeLimit` is the longest that one call into Lua may run; it can also be
  set later. A call that runs longer fails with `LuaStatus.interrupted` and
  the message `timed out after ...`, which Lua cannot catch, and the runtime
  stays usable. Lua blocks the isolate while it runs, so this is what turns
  an endless loop on the UI isolate into an error instead of a frozen app.
  - The clock starts each time Dart enters Lua and counts the Dart
    functions Lua calls. The time a call waits for a `Future` is not
    counted, and the clock starts again when the call continues.
  - A limit costs a script nothing while it runs. On Android, iOS, macOS
    and Linux nothing checks the clock inside the Lua VM: one thread of the
    process watches the deadlines and, when one passes, sends the signal
    `SIGURG` to the thread that runs the script, which stops it. On Windows
    Lua itself checks every 1000 VM instructions, which makes scripts run at
    about half the speed.
  - A Dart function, or a function of the Lua standard library (a slow
    `string.find` pattern), is not stopped until it returns.
  - Choose the limit from what the app can afford: a few milliseconds for
    code that runs every frame, more for a script that runs once.
- `interrupt()` stops the running Lua code with `LuaStatus.interrupted`.
  Lua blocks the isolate while it runs, so it can only be called from a
  Dart function that Lua calls. To stop a script from outside at any
  moment, run it in a `LuaWorker` (next section).
- `LuaRuntime.luaVersion` (`504`) and `LuaRuntime.luaRelease`
  (`Lua 5.4.9`) say which Lua the app was built with.

## A background isolate

A `LuaRuntime` runs Lua on the isolate that created it, usually the UI
isolate. A `LuaWorker` is an isolate that owns one `LuaRuntime` and passes
calls to it as messages; inside its `setup` you have that runtime and
everything a runtime can do.

| | `LuaRuntime` | `LuaWorker` |
| --- | --- | --- |
| Lua runs on | the calling isolate (the UI isolate, usually) | a background isolate |
| A call | synchronous, about a microsecond | a `Future`, one message each way |
| While Lua runs | the caller waits: a slow script freezes the UI | the caller goes on |
| A script that never returns | stopped by `timeLimit`; without one it blocks the isolate for good | stopped by `timeout` or `interrupt()` |
| What crosses | values and handles (`LuaTable`, `LuaFunction`) | plain data only |
| Generated clients | `BattleApiClient(runtime: lua)` | created inside `setup`; see below |

Use a `LuaRuntime` for Lua that ships with the app and returns quickly,
which is the usual case: game rules, formulas, configuration, screens. Use
a `LuaWorker` for Lua that takes long, or that the app has not been tested
with and so cannot rely on to return: a script from a server or a user.
"Untrusted" here is about hanging and wasting memory. The sandbox
(`LuaLibrary.safe`) is the same in both, and a worker is not a security
boundary beyond it.

```dart
// Runs in the worker isolate: a top-level or static function.
void loadRules(LuaRuntime lua) {
  lua.loadModule('rules', source: rulesSource);
  lua.run('rules = require("rules")');
}

final worker = await LuaWorker.spawn(setup: loadRules, memoryLimit: 32 << 20);
try {
  final results = await worker.call(
    'rules.score',
    [board],
    timeout: const Duration(milliseconds: 200),
  );
  print(results.first);
} on LuaBridgeException catch (e) {
  // LuaStatus.interrupted when the timeout stopped it.
} finally {
  await worker.close();
}
```

- Calls run one at a time, in order.
- `run` and `call` take and return plain data (`null`, `bool`,
  `int`, `double`, `String`, `Uint8List`, `List`, `Map`); a returned table
  arrives as a `List` or `Map`. Handles cannot leave the worker.
- A long array of numbers comes back faster as one block: with
  `numbers: LuaWorkerNumbers.float64` (or `int64`) every table a call
  returns arrives as a `Float64List` (`Int64List`), read as
  `toFloat64List()` reads it, and the call fails with `LuaStatus.argument`
  if one is not such an array. For 10000 numbers the call takes about a
  seventh of the time.
- `LuaWorker.spawn(onPrint: ...)` receives what the scripts print, on the
  isolate that spawned the worker and in its zone; the lines of a call
  arrive before its result. Without it the lines go to Dart's `print` in
  the worker isolate.
- `timeout` and `interrupt()` stop the running call at its next Lua
  instruction, so a Dart function Lua is calling finishes first.
- Lua can call the asynchronous Dart functions of the setup and waits for
  them; the next call starts when this one has ended. The time spent
  waiting counts for `timeout`, and a call that waits is stopped at once.
- Errors arrive as `LuaBridgeException`; a Dart error thrown in the worker
  arrives as its `toString()` in `cause`.
- Keep cheap calls on a plain `LuaRuntime`: a worker call costs a message
  round trip.
- A generated client takes a `LuaRuntime`, so create it in `setup` and
  expose a Dart function for `call`. The example's
  [`typed_worker.dart`](https://github.com/yang-lile/flutter_lua_bridge/blob/main/examples/flutter_lua_bridge_example/lib/chapters/typed_worker.dart)
  is a reference: typed arguments and results on the calling isolate, and
  the client's failures with their status. In short: catch
  `LuaBridgeException` inside the worker and return it as values (thrown
  through the Dart function, it would arrive as `LuaStatus.host` with the
  real failure as text); a timeout still arrives as
  `LuaStatus.interrupted`; and this is written by hand per method, so wrap
  the few coarse calls that need a worker, not a whole contract.
- `close()` frees the isolate and its Lua state; call it when you are done,
  for example in `dispose`. Forgetting it is not fatal: an idle worker does
  not keep the program running, and an unreferenced one is closed when it
  is garbage collected.

## Values and errors

| Lua | Dart |
| --- | --- |
| `nil`, `boolean` | `null`, `bool` |
| integer, float | `int`, `double` |
| string | `String`, or `Uint8List` when the bytes are not valid UTF-8 (see [Bytes](#bytes)) |
| table, function, coroutine, userdata | `LuaTable`, `LuaFunction`, `LuaThread`, `LuaUserdata` |

A Dart `Map` or `List` passed to Lua is copied into a new table.

### Bytes

A Lua string is a sequence of bytes, and scripts use it for binary data:
the result of `string.pack`, a hash, the contents of a file. It arrives in
Dart as a `String` when the bytes are valid UTF-8 and as a `Uint8List`
otherwise, so no Lua string fails to cross.

```dart
// Lua to Dart: text is a String, anything else the bytes.
final packed = lua.eval('return string.pack("<i4d", 7, 0.5)');
final Uint8List bytes = luaBytes(packed); // also when it happens to be text
final data = ByteData.sublistView(bytes);
print(data.getInt32(0, Endian.little)); // 7

// Dart to Lua: a Uint8List is a Lua string.
lua['image'] = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]);
print(lua.eval('return #image')); // 4
```

- `luaBytes(value)` gives the bytes of a Lua string whichever way it
  arrived. Use it wherever the value is meant as bytes: four bytes of a
  hash can be valid UTF-8 by chance and arrive as a `String`.
- In a contract, declare `Uint8List` and the generated code does this for
  you; the Teal type is `string`.
- A `Uint8List` in a `Map` or `List` given to Lua, and a string that is
  not text inside a table read with `toDart()`, follow the same rule.
- Until 0.4.1 a Lua string that was not UTF-8 failed with
  `Lua string is not valid UTF-8`. Code that reads a string with
  `as String` now fails with a Dart `TypeError` for such a value instead;
  check with `is String` when a script may return either.

#### Text encodings

A Lua string has no encoding; a Dart `String` is UTF-16. The bridge
carries text as UTF-8 and never converts anything else:

| The Lua string holds | Dart receives |
| --- | --- |
| Well formed UTF-8, of any length and any code point (NUL, emoji, a byte order mark, noncharacters) | The same text as a `String`; nothing is normalised or dropped |
| Ill formed UTF-8: a sequence cut short (`("中文"):sub(1, 4)`), an overlong form, an encoded surrogate (CESU-8), a value beyond U+10FFFF | A `Uint8List` with the same bytes |
| Text in UTF-16, UTF-32, GBK, Big5, Shift_JIS, EUC-KR, Latin-1 | A `Uint8List`, unless the bytes happen to be valid UTF-8 (ASCII text always is); decode `luaBytes(value)` with the codec of that encoding |

- From Dart, a `String` reaches Lua as UTF-8 and a `Uint8List` byte for
  byte. To give a script text in another encoding, encode it in Dart and
  pass the bytes.
- A Dart `String` with a surrogate that has no pair is not Unicode text;
  the surrogate reaches Lua as U+FFFD, as `utf8.encode` writes it.
- Where a `String` must be shown whatever the bytes (the message of an
  error, a printed line), bytes that are not UTF-8 appear as U+FFFD.
- Lua source is UTF-8; a byte order mark before it is skipped.
- A table key that is not text is a `Uint8List` key in the map `toDart()`
  returns, which is equal only to itself: find it by iterating.

### Arrays of numbers

A long array of numbers (the points of a chart, the samples of a signal,
the vertices a script draws each frame) crosses as one block instead of
value by value:

```dart
// Dart to Lua: a typed list is an ordinary Lua table of numbers.
final prices = Float64List.fromList([101.5, 102.0, 99.75]);
final smooth = lua['smooth'] as LuaFunction; // function smooth(t) ... end
final result = smooth.call([prices]).single as LuaTable;

// Lua to Dart: the values at 1..#result in one block.
final Float64List smoothed = result.toFloat64List();
result.release();
```

- A `Float64List` or `Float32List` becomes a table of floats, and a typed
  list of integers (`Int64List`, `Int32List`, `Uint16List`, ...) a table of
  integers, wherever a value goes to Lua: an argument, a field, a result
  of a Dart function. Lua code needs nothing special: it is a table.
  A `Uint8List` stays a Lua string.
- `toFloat64List()` converts integers; `toInt64List()` accepts a float
  with an integer value (`2.0`). Both fail with `LuaStatus.argument` on any
  other value, and never convert a string.
- For 10000 numbers this takes about a twentieth of the time of `toDart()`
  from Lua and a tenth of a `List<double>` to Lua, and it is not bound by
  the 100000 values that one copy by value may hold.
- It is a copy in both directions: neither side sees a later change of
  the other.

Every failure is a `LuaBridgeException`; nothing a script does crashes the
process. Its `status` says who has to change something:

| `status` | What to fix | Read |
| --- | --- | --- |
| `syntax`, `runtime`, `handler` | The Lua script | `message`, `traceback` |
| `type` | The Lua script or the contract (`LuaTypeException`) | `path`, `expected`, `actual` |
| `host` | The Dart function Lua called | `cause`, `causeStackTrace` |
| `memory`, `interrupted` | The limits the app set | |
| `argument`, `bridge` | The Dart code that calls the bridge | `message` |

`source` and `line` say where the error was raised, for an editor or a log
that points at the script:

```dart
try {
  lua.run(source, name: '=config.lua');
} on LuaBridgeException catch (error) {
  // config.lua, 12: where to put the cursor in an editor.
  print('${error.source}:${error.line}: ${error.message}');
}
```

- `source` is the chunk as Lua names it in messages: the `name` given to
  `run`, `load` or `loadModule`, or `[string "..."]` and `(chunk)` for
  code loaded without one. Give every chunk a name starting with `=`.
- They come from the position that Lua puts at the start of the message,
  which a syntax error has too, so `error(message, 2)` points at the
  caller. When Lua put none there (an error object that is not a string,
  `error(message, 0)`, an interruption or a time limit, a failed Dart
  function) they are the line that was running; text of your own that
  looks like a position (`http://host:80: refused`) is not taken for one.
- Both are null when no Lua code was running, as for a wrong argument
  given from Dart. A `LuaWorker` carries them across.
