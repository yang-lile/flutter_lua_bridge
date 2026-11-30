local bridge = require("scenarios_bridge")
local host = bridge.getScenarioHostApi()

return bridge.bindDartHostLuaApi({
  calculate = function(input)
    local raw = input.base * input.multiplier + input.add
    local value = host.clamp(raw, 0, 100)
    return {
      value = value,
      implementation = host.label("dart-host"),
    }
  end,
  -- fetchBonus returns a Future in Dart. Here it is a plain call: Lua is
  -- paused until the value is there.
  calculateWithBonus = function(input)
    local raw = input.base * input.multiplier + input.add
    local bonus = host.fetchBonus(input.operation)
    return {
      value = host.clamp(raw + bonus, 0, 100),
      implementation = host.label("dart-host"),
    }
  end,
})
