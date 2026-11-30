-- A module that calls Dart (@DartApi ScenarioHostApi). Outside the app,
-- getScenarioHostApi() returns a stub table: assign stand-ins for the Dart
-- functions it uses. Calling one that is not assigned raises an error. The
-- stand-in for an asynchronous Dart function returns its value directly.
local bridge = require("scenarios_bridge")
local host = bridge.getScenarioHostApi()
host.clamp = function(value, low, high)
  return math.max(low, math.min(high, value))
end
host.label = function(name) return "stub:" .. name end
host.fetchBonus = function(operation) return #operation end

local api = require("dart_host")
local result = api.calculate({ base = 30, multiplier = 4, add = 5 })
assert(result.value == 100, "clamped to 100, got " .. result.value)
assert(result.implementation == "stub:dart-host", result.implementation)

local bonus = api.calculateWithBonus({
  base = 7, multiplier = 3, add = 2, operation = "affine",
})
assert(bonus.value == 29, "23 and a bonus of 6, got " .. bonus.value)
