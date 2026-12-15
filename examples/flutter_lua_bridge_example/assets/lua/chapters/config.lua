-- Chapter 1: a Lua file read like a configuration file. The globals it sets
-- are values Dart reads after running it; unlike YAML, a value can be
-- computed, and a function can be called from Dart.

shop_name = "Lua 小店"

-- Computed when the file runs.
page_size = 3 * 4

-- A table becomes a Dart List or Map with toDart().
tags = { "新品", "折扣", "包邮" }
shipping = { free_above = 99, regions = { "华东", "华南" } }

-- Strings are UTF-8. # counts bytes; the utf8 library counts characters.
name_bytes = #shop_name
name_characters = utf8.len(shop_name)

-- An array of numbers: Dart passes a Float64List, which arrives as an
-- ordinary table, and reads the result with toFloat64List().
function moving_average(prices, window)
  local result, sum = {}, 0
  for i = 1, #prices do
    sum = sum + prices[i]
    if i > window then sum = sum - prices[i - window] end
    if i >= window then result[#result + 1] = sum / window end
  end
  return result
end

-- A string holds any bytes, not only text: an order as 4 bytes of id and 8
-- of total. Dart reads the bytes with luaBytes().
function order_record(id, total)
  return string.pack("<I4d", id, total)
end

-- print goes to Dart: to the onPrint of the runtime, or to Dart's print.
print("config loaded", shop_name, page_size)

-- A function Dart calls with arguments.
function greeting(name, visits)
  if visits > 1 then
    return "欢迎回来，" .. name .. "！这是第 " .. visits .. " 次光临 " .. shop_name
  end
  return "你好，" .. name .. "，欢迎来到 " .. shop_name
end
