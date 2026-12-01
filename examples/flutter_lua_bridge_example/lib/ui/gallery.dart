import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';
import 'package:flutter_lua_bridge_ui/flutter_lua_bridge_ui.dart';
import 'package:flutter_lua_bridge_ui_cupertino/flutter_lua_bridge_ui_cupertino.dart';
import 'package:flutter_lua_bridge_ui_material/flutter_lua_bridge_ui_material.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'remote_page.dart';

/// The Lua screens of chapter 6, by route name. Every route runs its script
/// in a runtime of its own (see [LuaPage]).
const luaRoutes = {
  '/ui': 'assets/lua/ui/home.lua',
  '/core': 'assets/lua/ui/core.lua',
  '/material': 'assets/lua/ui/material.lua',
  '/cupertino': 'assets/lua/ui/cupertino.lua',
  '/routes': 'assets/lua/ui/routes/hub.lua',
  '/routes/picker': 'assets/lua/ui/routes/picker.lua',
};

/// The icons Lua may name. Constant [IconData] keeps icon tree shaking.
const galleryIcons = {
  'add': Icons.add,
  'alt_route': Icons.alt_route,
  'arrow_back': Icons.arrow_back,
  'check': Icons.check,
  'chevron_right': Icons.chevron_right,
  'cloud_download': Icons.cloud_download,
  'color_lens': Icons.color_lens,
  'delete': Icons.delete,
  'favorite': Icons.favorite,
  'favorite_border': Icons.favorite_border,
  'home': Icons.home,
  'layers': Icons.layers,
  'palette': Icons.palette,
  'phone_iphone': Icons.phone_iphone,
  'refresh': Icons.refresh,
  'remove': Icons.remove,
  'send': Icons.send,
  'star': Icons.star,
  'swap_horiz': Icons.swap_horiz,
  'widgets': Icons.widgets,
};

/// Dart functions of the gallery that Lua calls as `Gallery.*`:
///
/// * `Gallery.instances()` returns the routes whose Lua runtime is alive,
///   at once;
/// * `Gallery.fetchQuote(n)` answers after a delay, like a network call:
///   the calling handler waits for it;
/// * `Gallery.showSnackBar(text)` shows a Material snack bar.
///
/// It also gives Lua `T(zh, en)`, which returns the text for the language
/// of the app. Text of a Lua screen is in its script, also when the script
/// comes from a server, so the app tells Lua the language that Flutter's
/// `Localizations` has: see [luaLanguage] and [setLuaLanguage].
LuaWidgetLibrary galleryLibrary() => LuaWidgetLibrary(
  name: 'gallery',
  widgets: const {},
  functions: {
    'Gallery.instances': (context, args) => [...LuaPage.alive],
    'Gallery.fetchQuote': (context, args) async {
      final l10n = AppLocalizations.of(context)!;
      await Future<void>.delayed(const Duration(milliseconds: 600));
      final n = (args.firstOrNull as num?)?.toInt() ?? 0;
      final quotes = [
        l10n.galleryQuote1,
        l10n.galleryQuote2,
        l10n.galleryQuote3,
      ];
      return quotes[n % quotes.length];
    },
    'Gallery.showSnackBar': (context, args) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text('${args.firstOrNull}')));
      return null;
    },
  },
  luaModules: const {
    'gallery': '''
local globals = require("flb.ui").functions("gallery", {
  "Gallery.instances", "Gallery.fetchQuote", "Gallery.showSnackBar",
})
-- LANGUAGE is set by the app before the script runs.
function globals.T(zh, en)
  if LANGUAGE == "en" then return en end
  return zh
end
return globals
''',
  },
  luaGlobals: 'gallery',
);

/// The language Lua screens show: the language of the app when the Lua
/// text has it, Chinese otherwise.
String luaLanguage(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'en' ? 'en' : 'zh';

/// Tells the scripts of [runtime] the language `T(zh, en)` chooses.
void setLuaLanguage(LuaRuntime runtime, String language) =>
    runtime['LANGUAGE'] = language;

/// The widget libraries of every Lua screen. One list for every page:
/// LuaView renders everything again when it gets a different list.
final galleryLibraries = [
  coreLibrary(icons: galleryIcons),
  materialLibrary(),
  cupertinoLibrary(),
  galleryLibrary(),
];

/// The routes of chapters 6 and 7 for `MaterialApp.onGenerateRoute`: the
/// Lua screens of [luaRoutes], and `/remote`, the Dart page that serves and
/// loads remote bundles. Returns `null` for any other name.
///
/// [remoteCache] is the cache directory of the remote page; see
/// [RemotePage].
Route<Object?>? galleryRoute(RouteSettings settings, {Directory? remoteCache}) {
  final name = settings.name;
  if (name == '/remote') {
    return MaterialPageRoute(
      settings: settings,
      builder: (context) =>
          RemotePage(libraries: galleryLibraries, cacheDirectory: remoteCache),
    );
  }
  final asset = luaRoutes[name];
  if (name == null || asset == null) return null;
  Widget page(BuildContext context) => LuaPage(
    route: name,
    asset: asset,
    arguments: settings.arguments,
    libraries: galleryLibraries,
  );
  return name.startsWith('/cupertino')
      ? CupertinoPageRoute(settings: settings, builder: page)
      : MaterialPageRoute(settings: settings, builder: page);
}

/// One route: the script [asset] runs in a [LuaRuntime] of its own, created
/// with the page and closed when the route is gone. The script gets
/// `props.route` and `props.arguments` (the `arguments` of
/// `Navigator.pushNamed`).
class LuaPage extends StatefulWidget {
  const LuaPage({
    super.key,
    required this.route,
    required this.asset,
    required this.libraries,
    this.arguments,
  });

  final String route;
  final String asset;
  final Object? arguments;
  final List<LuaWidgetLibrary> libraries;

  /// The routes whose runtime is open, oldest first.
  static List<String> get alive => [
    for (final state in _alive) state.widget.route,
  ];
  static final List<_LuaPageState> _alive = [];

  @override
  State<LuaPage> createState() => _LuaPageState();
}

class _LuaPageState extends State<LuaPage> {
  final runtime = LuaRuntime.create(memoryLimit: 32 << 20);
  late final Future<String> source = rootBundle.loadString(
    widget.asset,
    cache: false,
  );

  @override
  void initState() {
    super.initState();
    LuaPage._alive.add(this);
  }

  @override
  void dispose() {
    LuaPage._alive.remove(this);
    super.dispose();
    runtime.close();
  }

  Widget _error(Object error) => Scaffold(
    appBar: AppBar(title: Text(widget.route)),
    body: Padding(
      padding: const EdgeInsets.all(16),
      child: Text('$error', style: const TextStyle(color: Colors.red)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final language = luaLanguage(context);
    setLuaLanguage(runtime, language);
    return FutureBuilder(
      future: source,
      builder: (context, snapshot) => switch (snapshot) {
        AsyncSnapshot(hasError: true, :final error?) => _error(error),
        AsyncSnapshot(:final data?) => LuaView(
          runtime: runtime,
          name: '@${widget.asset}',
          source: data,
          libraries: widget.libraries,
          // The language is a prop so that the view renders again when it
          // changes.
          props: {
            'route': widget.route,
            'arguments': widget.arguments,
            'language': language,
          },
          fallback: (context, error) => _error(error),
        ),
        _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
      },
    );
  }
}
