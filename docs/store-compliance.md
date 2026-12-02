# Store compliance of delivered Lua

Changing the Lua of an installed app without a store release
([Loading Lua at runtime](dynamic-lua.md), `flutter_lua_bridge_remote`) is a
**technical exploration**. This repository shows that it can be done and
how; it does not promise more than that:

- It is **not a guarantee of production readiness.** The remote package is
  an experiment, is not published, and may change or disappear.
- It is **not a guarantee of store compliance.** Whether an app may change
  its behaviour after review is decided by the store it is distributed
  through, case by case, under rules that change. Nothing in this library
  makes an app compliant, and its authors do not review yours.
- It is **not legal advice.** Read the agreements you signed, and ask
  someone qualified when the answer matters.

Lua that ships inside the app as an asset is not the subject of this page:
it is reviewed with the app like any other resource.

## What the library does, as facts

These are properties of the code, to cite when you assess your own case.
They are not arguments that a store has accepted.

- Lua is interpreted. The runtime loads source text only and rejects
  precompiled bytecode; no native code is downloaded or loaded.
- The default sandbox (`LuaLibrary.safe`) has no `io`, `os`, `debug` or
  native module loading. A script reaches the platform only through the
  Dart functions the app gives it.
- A script cannot add a Dart function, a plugin or a permission. What it
  can call is fixed by the build that was reviewed.
- `flutter_lua_bridge_remote` checks SHA-256 sums, which detect damaged
  downloads. They do not prove who wrote a bundle; that needs HTTPS and a
  signature you verify.

## What the stores decide

Read the current text; the summaries below only say where to look.

- **Apple App Store.** App Store Review Guidelines 2.5.2 (an app may not
  download or run code that introduces or changes its features or
  functionality) and 4.7 (mini apps, games and other software not embedded
  in the binary), and the clause on interpreted code in the Apple Developer
  Program License Agreement.
- **Google Play.** The Device and Network Abuse policy, on apps that
  download executable code from a source other than Google Play, and its
  wording on code that runs in a virtual machine or an interpreter.
- **Other stores and regions** have their own rules, and some require a
  filing or a review of content that is updated online.

What reviewers usually look at is not the technique but the effect: whether
the delivered code changes the purpose of the app, adds features that were
not reviewed, unlocks paid content outside the store's payment system, or
weakens the platform's security.

## What stays with you

- Deciding whether delivered scripts fit the rules of each store you ship
  to, and re-checking when those rules change.
- Keeping delivered scripts within the app that was reviewed: the same
  purpose, the same kind of content, no new capability.
- Knowing who can publish a bundle, signing it, and being able to roll it
  back.
- Anything your users, your company or the law of your market requires of
  code that changes after installation.

If you cannot answer these for your app, ship the Lua as an asset and
release through the store.
