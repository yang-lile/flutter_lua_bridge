-- Chapter 2: Lua calls functions that Dart registered as globals.
--
--   format_price(cents)  returns at once
--   fetch_user(id)       returns a Future in Dart: Lua waits for it here,
--                        without callbacks, while the app keeps running
--
-- Dart runs this chunk with callAsync, which lets Lua wait.

local id = ...
local user = fetch_user(id)
local lines = {
  user.name .. "（" .. user.level .. " 级会员）",
  "余额：" .. format_price(user.balance),
}
if user.level >= 3 then
  lines[#lines + 1] = "可用优惠：" .. format_price(user.balance // 10)
end
return table.concat(lines, "\n")
