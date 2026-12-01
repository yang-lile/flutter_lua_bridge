-- The routing case. Navigator.* are Dart functions registered by the core
-- library: Lua calls them, Dart pushes a route, and the app builds a new
-- LuaPage for it, a new script run in a new LuaRuntime. Pushing this
-- route again therefore starts another, independent instance of this very
-- script; its result comes back when that instance pops.
local function describe(result)
  if type(result) == "table" then
    return T("第 %s 层，计数 %s", "level %s, count %s"):format(tostring(result.depth), tostring(result.count))
  end
  return result == nil and T("没有返回值", "no result") or tostring(result)
end

local function button(label, icon, onPressed)
  return SizedBox { width = 320, child = FilledButton.icon {
    icon = Icon { icon }, label = Text { label }, onPressed = onPressed,
  } }
end

return App {
  store = { count = 0, color = nil, colorName = nil, alive = "", log = {} },
  view = function(store, props)
    local args = props.arguments or {}
    local depth = args.depth or 1
    local colorName = store.colorName or T("未选择", "none")
    local function note(line)
      table.insert(store.log, 1, line)
      store.alive = table.concat(Gallery.instances(), "  →  ")
    end
    local log = {}
    for i, line in ipairs(store.log) do log[i] = Text { line, key = i } end

    return Scaffold {
      appBar = AppBar { title = Text { T("路由：第 %d 层", "Routes: level %d"):format(depth) } },
      body = ListView {
        padding = EdgeInsets.all(16),
        children = {
          Text { T("来自：%s，canPop = %s", "From: %s, canPop = %s"):format(args.from or T("首页", "home"), tostring(Navigator.canPop())) },
          Text { T("存活的 Lua 实例：", "Lua instances alive: ")
            .. (store.alive == "" and T("（点按钮后刷新）", "(press a button to refresh)") or store.alive) },
          Container {
            margin = EdgeInsets.symmetric { vertical = 12 },
            padding = EdgeInsets.all(12),
            decoration = BoxDecoration {
              color = store.color or Colors.grey[200],
              borderRadius = BorderRadius.circular(8),
            },
            child = Text { T("这个实例的计数：%d，颜色：%s", "Count of this instance: %d, color: %s"):format(store.count, colorName) },
          },
          Wrap { spacing = 8, runSpacing = 8, children = {
            button(T("计数 +1（只影响本实例）", "Count +1 (this instance only)"), Icons.add, function()
              store.count = store.count + 1
            end),
            button(T("再开一层：同一脚本的新实例", "One level deeper: a new instance of this script"), Icons.layers, function()
              local result = Navigator.pushNamed("/routes", {
                arguments = { depth = depth + 1, from = T("第 %d 层", "level %d"):format(depth) },
              })
              note(T("第 %d 层返回：%s", "Level %d returned: %s"):format(depth + 1, describe(result)))
            end),
            button(T("选颜色：等另一个实例返回", "Pick a color: wait for another instance"), Icons.color_lens, function()
              local picked = Navigator.pushNamed("/routes/picker", {
                arguments = { current = colorName },
              })
              if picked then
                store.color = picked.value
                store.colorName = picked.name
              end
              note(T("选色页返回：", "The picker returned: ") .. (picked and picked.name or T("取消", "cancel")))
            end),
            button(T("替换为新实例（pushReplacementNamed）", "Replace with a new instance (pushReplacementNamed)"), Icons.swap_horiz, function()
              Navigator.pushReplacementNamed("/routes", {
                arguments = { depth = depth, from = T("替换前的第 %d 层", "level %d before the replacement"):format(depth) },
                result = T("被替换了", "replaced"),
              })
            end),
            button(T("返回上一层，带回计数", "Go back with the count"), Icons.arrow_back, function()
              Navigator.pop({ depth = depth, count = store.count })
            end),
          } },
          Padding { padding = EdgeInsets.only { top = 16 }, child = Text {
            T("日志", "Log"), style = TextStyle { fontWeight = FontWeight.w600 },
          } },
          Column { crossAxisAlignment = CrossAxisAlignment.start, children = log },
        },
      },
    }
  end,
}
