-- Material widgets. Gallery.showSnackBar and Gallery.fetchQuote are Dart
-- functions of the app (lib/ui/gallery.dart); fetchQuote returns a Future,
-- and the handler continues when it completes.
local shades = { 50, 100, 200, 300, 400, 500, 600, 700, 800, 900 }

local function section(title, children)
  return Card {
    margin = EdgeInsets.only { bottom = 12 },
    child = Padding {
      padding = EdgeInsets.all(16),
      child = Column {
        crossAxisAlignment = CrossAxisAlignment.start,
        spacing = 8,
        children = {
          Text { title, style = TextStyle { fontSize = 16, fontWeight = FontWeight.w600 } },
          Wrap { spacing = 8, runSpacing = 8, crossAxisAlignment = WrapCrossAlignment.center, children = children },
        },
      },
    },
  }
end

return App {
  store = {
    presses = 0, wifi = true, agree = false, volume = 0.3,
    draft = "", tags = { "Lua", "Flutter" }, quote = "", loading = false,
  },
  view = function(store)
    local chips = {}
    for i, tag in ipairs(store.tags) do
      chips[#chips + 1] = Chip {
        key = tag,
        label = Text { tag },
        onDeleted = function() table.remove(store.tags, i) end,
      }
    end
    local swatch = {}
    for _, shade in ipairs(shades) do
      swatch[#swatch + 1] = Container { width = 28, height = 28, color = Colors.indigo[shade] }
    end
    local function press() store.presses = store.presses + 1 end

    return Scaffold {
      appBar = AppBar {
        title = Text { "Material" },
        actions = {
          IconButton {
            icon = Icon { Icons.refresh },
            tooltip = T("重置", "Reset"),
            onPressed = function()
              store.presses = 0
              Gallery.showSnackBar(T("计数已重置", "The count is reset"))
            end,
          },
        },
      },
      floatingActionButton = FloatingActionButton.extended {
        icon = Icon { Icons.check },
        label = Text { T("完成", "Done") },
        onPressed = function() Navigator.pop(T("按了 %d 次", "pressed %d times"):format(store.presses)) end,
      },
      body = ListView {
        padding = EdgeInsets.all(12),
        children = {
          section(T("按钮：按了 %d 次", "Buttons: pressed %d times"):format(store.presses), {
            ElevatedButton { onPressed = press, child = Text { "Elevated" } },
            FilledButton { onPressed = press, child = Text { "Filled" } },
            FilledButton.tonal { onPressed = press, child = Text { "Tonal" } },
            OutlinedButton { onPressed = press, child = Text { "Outlined" } },
            TextButton { onPressed = press, child = Text { "Text" } },
            IconButton.filled { icon = Icon { Icons.add }, onPressed = press },
          }),
          section(T("开关与滑块", "Switches and a slider"), {
            SizedBox { width = 360, child = Column { children = {
              ListTile {
                title = Text { "Wi-Fi" },
                subtitle = Text { store.wifi and T("已打开", "On") or T("已关闭", "Off") },
                trailing = Switch { value = store.wifi, onChanged = function(v) store.wifi = v end },
              },
              ListTile {
                title = Text { T("同意条款", "Accept the terms") },
                leading = Checkbox { value = store.agree, onChanged = function(v) store.agree = v end },
              },
              Slider {
                value = store.volume, divisions = 10,
                label = math.floor(store.volume * 100 + 0.5) .. "%",
                onChanged = function(v) store.volume = v end,
              },
              LinearProgressIndicator { value = store.volume },
            } } },
          }),
          section(T("输入框：回车加一个标签", "Text field: Enter adds a tag"), {
            SizedBox { width = 360, child = TextField {
              text = store.draft,
              decoration = InputDecoration {
                labelText = T("标签", "Tag"), hintText = T("输入后按回车", "Type, then press Enter"),
                border = OutlineInputBorder {},
              },
              onChanged = function(v) store.draft = v end,
              onSubmitted = function(v)
                if v ~= "" then table.insert(store.tags, v) end
                store.draft = ""
              end,
            } },
            table.unpack(chips),
          }),
          section(T("调用 Dart 的异步函数", "An asynchronous Dart function"), {
            FilledButton.icon {
              icon = Icon { Icons.send },
              label = Text { T("取一句话", "Fetch a line") },
              onPressed = function()
                store.loading = true
                store.quote = Gallery.fetchQuote(store.presses)
                store.loading = false
              end,
            },
            store.loading and CircularProgressIndicator { strokeWidth = 2 } or Text { store.quote },
          }),
          section("Colors.indigo[50…900]", swatch),
        },
      },
    }
  end,
}
