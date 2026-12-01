-- A route that returns a value: Navigator.pop(result) completes the
-- Future that Navigator.pushNamed returned in the caller's instance.
local function choices()
  return {
    { name = T("红", "Red"), color = Colors.red },
    { name = T("绿", "Green"), color = Colors.green },
    { name = T("蓝", "Blue"), color = Colors.blue },
    { name = T("琥珀", "Amber"), color = Colors.amber },
  }
end

return App {
  view = function(store, props)
    local current = (props.arguments or {}).current
    local tiles = {}
    for _, choice in ipairs(choices()) do
      tiles[#tiles + 1] = ListTile {
        key = choice.name,
        leading = Container {
          width = 32, height = 32,
          decoration = BoxDecoration { color = choice.color, shape = BoxShape.circle },
        },
        title = Text { choice.name },
        trailing = current == choice.name and Icon { Icons.check } or nil,
        onTap = function()
          Navigator.pop({ name = choice.name, value = choice.color.value })
        end,
      }
    end
    tiles[#tiles + 1] = ListTile {
      key = "cancel",
      title = Text { T("取消（返回 nil）", "Cancel (returns nil)") },
      onTap = function() Navigator.pop() end,
    }
    return Scaffold {
      appBar = AppBar { title = Text { T("选一个颜色", "Pick a color") } },
      body = ListView { children = tiles },
    }
  end,
}
