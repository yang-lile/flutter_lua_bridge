-- A module of the bundle, loaded with require("greeting").
local M = {}

function M.text(version, taps)
  if taps == 0 then return T("来自服务器的 ", "From the server: ") .. version end
  return T("%s：点了 %d 次", "%s: tapped %d times"):format(version, taps)
end

return M
