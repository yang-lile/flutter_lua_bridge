// What one interaction costs in a Lua-driven UI (flutter_lua_bridge_ui):
// the Lua method and render, turning the update into widgets, and the frame
// that follows.
//
//   fvm flutter test benchmark/ui_benchmark.dart
//
// Every list item is six nodes: Column(Row(Icon, Text), GestureDetector(Text)).
//
// The cases:
// - whole_tree: the items are not components, so any change makes Lua render
//   the whole tree;
// - one_item.column: each item is a component that reads its own data, and
//   one item changes; a Column lays out every child;
// - one_item.listview: the same in a ListView, which lays out the visible
//   children;
// - one_item.builder: ListView.builder, which also builds only those;
// - all_items: every component renders again;
// - parent.column / parent.builder: only the title the root reads changes.
//
// For each case and list size:
// - call: `controller.call`, which runs Lua, copies the update into Dart and
//   turns nodes into widgets;
// - frame: the frame after it (build, layout and paint);
// - lua: the Lua part of the call alone.
//
// A test binding paints without a GPU, and tests run in debug mode: compare
// the numbers with the baseline and with each other, not with a frame budget.
import 'package:flutter/widgets.dart';
import 'package:flutter_lua_bridge/flutter_lua_bridge.dart';
import 'package:flutter_lua_bridge_benchmarks/report.dart';
import 'package:flutter_lua_bridge_ui/flutter_lua_bridge_ui.dart';
import 'package:flutter_test/flutter_test.dart';

const String _source = r'''
local function body(item, on_tap)
  return Column {
    crossAxisAlignment = CrossAxisAlignment.start,
    children = {
      Row { children = { Icon { Icons.add, size = 16 }, Text { "value " .. item.value } } },
      GestureDetector { onTap = on_tap, child = Text { "GO" } },
    },
  }
end

local Item = ui.component(function()
  return function(props)
    return body(props.item, function() props.item.value = props.item.value + 1 end)
  end
end)

return App {
  store = { title = "t", items = {} },
  methods = {
    setSize = function(s, n)
      local items = {}
      for i = 1, n do items[i] = { value = 0 } end
      s.items = items
    end,
    bumpOne = function(s) s.items[1].value = s.items[1].value + 1 end,
    bumpAll = function(s)
      for i, item in ipairs(s.items) do item.value = item.value + 1 end
    end,
    retitle = function(s) s.title = s.title .. "!" end,
  },
  view = function(s)
    local title = Text { s.title }
    if LAYOUT == "builder" then
      return Column { children = { title, Expanded { child = ListView.builder {
        itemCount = #s.items,
        itemBuilder = function(context, index)
          return Item { item = s.items[index + 1] }
        end,
      } } } }
    end
    local children = {}
    for i, item in ipairs(s.items) do
      if COMPONENTS then
        children[i] = Item { key = i, item = item }
      else
        children[i] = body(item, function() item.value = item.value + 1 end)
      end
    end
    if LAYOUT == "listview" then
      return Column { children = { title, Expanded { child = ListView { children = children } } } }
    end
    table.insert(children, 1, title)
    return SingleChildScrollView { child = Column { children = children } }
  end,
}
''';

String _sourceFor(bool components, String layout) =>
    'local COMPONENTS = $components\nlocal LAYOUT = "$layout"\n$_source';

const _icons = <String, IconData>{
  'add': IconData(0xe047, fontFamily: 'MaterialIcons'),
};

final _libraries = [coreLibrary(icons: _icons)];

/// name, components, layout, the method an interaction calls.
const _cases = <(String, bool, String, String)>[
  ('whole_tree', false, 'column', 'bumpAll'),
  ('one_item.column', true, 'column', 'bumpOne'),
  ('one_item.listview', true, 'listview', 'bumpOne'),
  ('one_item.builder', true, 'builder', 'bumpOne'),
  ('all_items', true, 'column', 'bumpAll'),
  ('parent.column', true, 'column', 'retitle'),
  ('parent.builder', true, 'builder', 'retitle'),
];

const _sizes = [50, 200, 1000];
const _rounds = 15;

/// The Lua part of an interaction: the method call and copying the update
/// into Dart, without widgets.
double _luaOnly(
  int n, {
  required bool components,
  required String layout,
  required String op,
}) {
  final lua = LuaRuntime.create();
  try {
    for (final MapEntry(:key, :value) in uiLuaModules.entries) {
      lua.ensureModule(key, source: value);
    }
    lua.run('require("flb.ui").install()');
    final app = lua.run(_sourceFor(components, layout)).first as LuaTable;
    final call = app['call'] as LuaFunction;
    final render = app['render'] as LuaFunction;
    void copy(List<Object?> results) {
      final table = results.first as LuaTable;
      table.toDart();
      table.release();
    }

    copy(render.call([const <String, Object?>{}]));
    copy(call.call(['setSize', n]));
    return measure(() => copy(call.call([op])), rounds: _rounds, warmup: 3);
  } finally {
    lua.close();
  }
}

void main() {
  final report = Report('ui');

  for (final (name, components, layout, op) in _cases) {
    testWidgets(name, (tester) async {
      final lua = LuaRuntime.create();
      addTearDown(lua.close);
      for (final n in _sizes) {
        final controller = LuaViewController();
        await tester.pumpWidget(
          Directionality(
            key: UniqueKey(),
            textDirection: TextDirection.ltr,
            child: LuaView(
              runtime: lua,
              source: _sourceFor(components, layout),
              libraries: _libraries,
              controller: controller,
            ),
          ),
        );
        await tester.pump();
        controller.call('setSize', n);
        await tester.pump();
        expect(find.text('GO'), findsWidgets);

        var call = double.infinity;
        var frame = double.infinity;
        final watch = Stopwatch();
        for (var i = 0; i < _rounds + 3; i++) {
          watch
            ..reset()
            ..start();
          controller.call(op);
          final called = watch.elapsedMicroseconds.toDouble();
          await tester.pump();
          final drawn = watch.elapsedMicroseconds - called;
          if (i < 3) continue; // Warm-up.
          if (called < call) call = called;
          if (drawn < frame) frame = drawn;
        }
        report
          ..add('$name.$n.call', call)
          ..add('$name.$n.frame', frame)
          ..add(
            '$name.$n.lua',
            _luaOnly(n, components: components, layout: layout, op: op),
          );
      }
    });
  }

  tearDownAll(() {
    final slower = report.finish();
    if (slower.isNotEmpty) fail('Slower than the baseline allows: $slower');
  });
}
