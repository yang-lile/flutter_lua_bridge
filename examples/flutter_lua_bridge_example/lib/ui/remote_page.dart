import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';
import 'package:flutter_lua_bridge_remote/flutter_lua_bridge_remote.dart';
import 'package:flutter_lua_bridge_ui/flutter_lua_bridge_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'gallery.dart';

/// The bundles the local server can publish, under `assets/remote/`.
const remoteVersions = ['v1', 'v2', 'v3'];

String _versionLabel(AppLocalizations l10n, String id) => switch (id) {
  'v1' => l10n.remoteVersion1,
  'v2' => l10n.remoteVersion2,
  _ => l10n.remoteVersion3,
};

/// Chapter 7. Serves a Lua bundle over HTTP on the loopback interface and shows it
/// with [RemoteLuaView], so the loader's checks, cache and fallbacks can be
/// tried by hand: publish another version, go offline, reload.
///
/// The built-in fallback is `assets/remote/builtin/`.
class RemotePage extends StatefulWidget {
  const RemotePage({super.key, required this.libraries, this.cacheDirectory});

  final List<LuaWidgetLibrary> libraries;

  /// Where verified versions are kept; defaults to a directory under the
  /// system temporary directory.
  final Directory? cacheDirectory;

  @override
  State<RemotePage> createState() => RemotePageState();
}

class RemotePageState extends State<RemotePage> {
  HttpServer? _server;

  /// The language of the latest build, for runtimes created later.
  String _language = 'zh';

  /// RemoteLuaView marks versions good or bad after their first frame;
  /// the page polls the loader to show it.
  Timer? _poll;
  late final Directory _cache =
      widget.cacheDirectory ??
      Directory(
        '${Directory.systemTemp.path}/flutter_lua_bridge_example/remote',
      );
  LuaBundleLoader? _loader;

  /// The version the server publishes, one of [remoteVersions].
  String published = 'v1';
  bool offline = false;
  LoadedLuaBundle? bundle;
  ({List<String> good, List<String> bad}) versions = (good: [], bad: []);

  /// What happened, latest first. A line is built when it is shown, in
  /// the language of that moment.
  final List<String Function(AppLocalizations)> log = [];

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  @override
  void dispose() {
    _poll?.cancel();
    unawaited(_server?.close(force: true));
    super.dispose();
  }

  Future<void> _start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    if (!mounted) {
      await server.close(force: true);
      return;
    }
    _server = server;
    server.listen(_serve);
    setState(() => _loader = _newLoader());
    _poll = Timer.periodic(
      const Duration(milliseconds: 300),
      (_) => refreshVersions(),
    );
  }

  Future<void> _serve(HttpRequest request) async {
    final response = request.response;
    final path = request.uri.path.replaceFirst('/', '');
    if (offline) {
      response.statusCode = HttpStatus.serviceUnavailable;
    } else {
      try {
        final data = await rootBundle.load('assets/remote/$published/$path');
        response.add(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
      } catch (_) {
        response.statusCode = HttpStatus.notFound;
      }
    }
    await response.close();
  }

  LuaBundleLoader _newLoader() => LuaBundleLoader(
    source: HttpBundleSource(
      Uri.parse('http://127.0.0.1:${_server!.port}/'),
      timeout: const Duration(seconds: 3),
    ),
    cacheDirectory: _cache,
    fallback: AssetBundleSource('assets/remote/builtin/'),
  );

  /// Loads again from the server: [RemoteLuaView] reloads for a new loader.
  void reload() {
    if (_server == null) return;
    setState(() => _loader = _newLoader());
  }

  Future<void> refreshVersions() async {
    final loader = _loader;
    if (loader == null) return;
    final value = await loader.versions();
    if (mounted) setState(() => versions = value);
  }

  void publish(String version) {
    setState(() => published = version);
    reload();
  }

  void setOffline(bool value) {
    setState(() => offline = value);
    reload();
  }

  Future<void> clearCache() async {
    if (await _cache.exists()) await _cache.delete(recursive: true);
    if (!mounted) return;
    setState(() => log.clear());
    reload();
    await refreshVersions();
  }

  void _loaded(LoadedLuaBundle value) {
    setState(() {
      bundle = value;
      log.insert(0, (l10n) {
        final loaded = l10n.remoteLoaded(_versionFrom(l10n, value));
        return value.problems.isEmpty
            ? loaded
            : l10n.remoteSkipped(loaded, value.problems.join('; '));
      });
    });
  }

  // A failing first render reports while the view builds: log it after the
  // frame.
  void _error(Object error, StackTrace stack) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final first = '$error'.split('\n').first;
        setState(() => log.insert(0, (l10n) => l10n.remoteError(first)));
      }
    });
  }

  static String _versionFrom(AppLocalizations l10n, LoadedLuaBundle bundle) =>
      l10n.remoteVersionFrom(bundle.version, switch (bundle.origin) {
        LuaBundleOrigin.source => l10n.remoteFromServer,
        LuaBundleOrigin.cache => l10n.remoteFromCache,
        LuaBundleOrigin.fallback => l10n.remoteBuiltIn,
      });

  @override
  Widget build(BuildContext context) {
    final loader = _loader;
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final language = _language = luaLanguage(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.remoteTitle),
        actions: [
          IconButton(
            tooltip: l10n.remoteReload,
            onPressed: reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Text(l10n.remotePublished, style: theme.textTheme.titleSmall),
          Wrap(
            spacing: 8,
            children: [
              for (final id in remoteVersions)
                ChoiceChip(
                  label: Text(_versionLabel(l10n, id)),
                  selected: published == id,
                  onSelected: (_) => publish(id),
                ),
            ],
          ),
          SwitchListTile(
            title: Text(l10n.remoteOffline),
            value: offline,
            onChanged: setOffline,
          ),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: clearCache,
                icon: const Icon(Icons.delete),
                label: Text(l10n.remoteClearCache),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.remoteShowing(
              bundle == null ? '—' : _versionFrom(l10n, bundle!),
            ),
            style: theme.textTheme.titleMedium,
          ),
          Text(l10n.remoteGood(versions.good.join(l10n.listSeparator))),
          Text(l10n.remoteBad(versions.bad.join(l10n.listSeparator))),
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              height: 260,
              child: loader == null
                  ? const Center(child: CircularProgressIndicator())
                  : RemoteLuaView(
                      loader: loader,
                      libraries: widget.libraries,
                      // A bundle's text is in its Lua: tell it the language.
                      createRuntime: () {
                        final runtime = LuaRuntime.create(
                          memoryLimit: 32 << 20,
                        );
                        setLuaLanguage(runtime, _language);
                        return runtime;
                      },
                      props: {'language': language},
                      onLoaded: _loaded,
                      onError: _error,
                      loading: (context) =>
                          const Center(child: CircularProgressIndicator()),
                      fallback: (context, error) =>
                          Center(child: Text(l10n.remoteNone('$error'))),
                    ),
            ),
          ),
          const SizedBox(height: 8),
          Text(l10n.remoteLog, style: theme.textTheme.titleSmall),
          for (final line in log)
            Text(line(l10n), style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
