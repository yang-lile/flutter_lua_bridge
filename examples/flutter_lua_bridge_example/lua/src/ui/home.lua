-- Chapter 6: the first screen written in Lua. Each tile pushes a route with
-- Navigator.pushNamed, a Dart function of the core library. The handler waits for the route's
-- result like `await` in Dart, then records it.
--
-- T(zh, en) picks the text for the language of the app (lib/ui/gallery.dart).
local function demos()
  return {
    { route = "/core", icon = Icons.widgets, title = T("Core 组件", "Core widgets"),
      subtitle = T("布局、值类型、1000 项 ListView.builder",
        "Layout, value types, a ListView.builder of 1000 items") },
    { route = "/material", icon = Icons.palette, title = "Material",
      subtitle = T("按钮、开关、滑块、输入框、Chip、颜色",
        "Buttons, switch, slider, text field, chips, colors") },
    { route = "/cupertino", icon = Icons.phone_iphone, title = "Cupertino",
      subtitle = T("导航栏、分组列表、分段控件、开关、输入框",
        "Navigation bar, grouped list, segmented control, switch, text field") },
    { route = "/routes", icon = Icons.alt_route, title = T("路由跳转", "Routes"),
      subtitle = T("Lua 调 Dart 的 Navigator，每个页面是独立的 Lua 实例",
        "Lua calls Dart's Navigator; every page is a Lua instance of its own") },
  }
end

local function describe(result)
  if result == nil then return T("没有返回值", "no result") end
  if type(result) == "table" then
    local parts = {}
    for k, v in pairs(result) do parts[#parts + 1] = tostring(k) .. "=" .. tostring(v) end
    table.sort(parts)
    return "{" .. table.concat(parts, ", ") .. "}"
  end
  return tostring(result)
end

return App {
  store = { opened = 0, last = nil },
  view = function(store)
    local tiles = {}
    for _, demo in ipairs(demos()) do
      tiles[#tiles + 1] = Card { key = demo.route, child = ListTile {
        leading = Icon { demo.icon, color = Colors.indigo },
        title = Text { demo.title },
        subtitle = Text { demo.subtitle },
        trailing = Icon { Icons.chevron_right },
        onTap = function()
          local result = Navigator.pushNamed(demo.route)
          store.opened = store.opened + 1
          store.last = T("%s 返回：%s", "%s returned: %s"):format(demo.title, describe(result))
        end,
      } }
    end
    return Scaffold {
      appBar = AppBar { title = Text { T("Lua 写的界面", "Screens written in Lua") } },
      body = ListView { padding = EdgeInsets.all(12), children = tiles },
      bottomNavigationBar = SafeArea { child = Padding {
        padding = EdgeInsets.all(16),
        child = Text {
          T("已打开 %d 次。", "Opened %d times. "):format(store.opened)
            .. (store.last or T("还没有打开过页面", "No page opened yet")),
          style = TextStyle { color = Colors.grey[700] },
        },
      } },
    }
  end,
}
