-- Chapter 2: Lua calls functions that Dart registered as globals.
--
--   format_price(cents)  returns at once
--   fetch_user(id)       returns a Future in Dart: Lua waits for it here,
--                        without callbacks, while the app keeps running
--
-- Dart runs this chunk with callAsync, which lets Lua wait.

-- The chunk gets the user id and the language of the app ("zh" or "en").
local id, language = ...
local zh = language ~= "en"
local user = fetch_user(id)
local lines = {
  zh and (user.name .. "（" .. user.level .. " 级会员）")
    or (user.name .. " (member level " .. user.level .. ")"),
  (zh and "余额：" or "Balance: ") .. format_price(user.balance),
}
if user.level >= 3 then
  lines[#lines + 1] = (zh and "可用优惠：" or "Discount: ") .. format_price(user.balance // 10)
end
return table.concat(lines, "\n")
