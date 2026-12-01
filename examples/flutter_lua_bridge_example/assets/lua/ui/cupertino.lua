-- Cupertino widgets. The navigation bar shows the back button because the
-- route can pop; the filled button pops with a result instead.
local function segments()
  return {
    { value = "day", child = Text { T("日", "Day") } },
    { value = "week", child = Text { T("周", "Week") } },
    { value = "month", child = Text { T("月", "Month") } },
  }
end
local function labels()
  return { day = T("按日", "Daily"), week = T("按周", "Weekly"), month = T("按月", "Monthly") }
end

return App {
  store = { bluetooth = false, brightness = 0.6, period = "week", name = "" },
  view = function(store)
    return CupertinoPageScaffold {
      navigationBar = CupertinoNavigationBar {
        middle = Text { "Cupertino" },
        previousPageTitle = "Gallery",
      },
      child = SafeArea { child = ListView { children = {
        CupertinoListSection.insetGrouped {
          header = Text { T("设置", "Settings") },
          children = {
            CupertinoListTile {
              title = Text { T("蓝牙", "Bluetooth") },
              additionalInfo = Text { store.bluetooth and T("开", "On") or T("关", "Off") },
              trailing = CupertinoSwitch {
                value = store.bluetooth,
                onChanged = function(v) store.bluetooth = v end,
              },
            },
            CupertinoListTile {
              title = Text { T("亮度", "Brightness") },
              additionalInfo = Text { math.floor(store.brightness * 100 + 0.5) .. "%" },
            },
            CupertinoListTile {
              title = Text { T("统计周期", "Period") },
              additionalInfo = Text { labels()[store.period] },
            },
          },
        },
        Padding {
          padding = EdgeInsets.symmetric { horizontal = 20 },
          child = Column { spacing = 16, children = {
            CupertinoSlider {
              value = store.brightness,
              onChanged = function(v) store.brightness = v end,
            },
            CupertinoSegmentedControl {
              children = segments(),
              groupValue = store.period,
              onValueChanged = function(v) store.period = v end,
            },
            CupertinoTextField {
              placeholder = T("你的名字", "Your name"),
              text = store.name,
              onChanged = function(v) store.name = v end,
            },
            Text { store.name == "" and T("还没有输入名字", "No name yet") or T("你好，%s", "Hello, %s"):format(store.name) },
            Row { mainAxisAlignment = MainAxisAlignment.center, spacing = 12, children = {
              CupertinoActivityIndicator {},
              CupertinoButton.filled {
                onPressed = function()
                  Navigator.pop(store.name == "" and "cupertino" or store.name)
                end,
                child = Text { T("返回并带回名字", "Go back with the name") },
              },
            } },
          } },
        },
      } } },
    }
  end,
}
