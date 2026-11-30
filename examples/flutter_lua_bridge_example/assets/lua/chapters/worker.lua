-- Chapter 5: functions that a LuaWorker runs on a background isolate.

-- Counts the primes below limit, slowly on purpose.
function count_primes(limit)
  local count = 0
  for n = 2, limit - 1 do
    local prime = true
    for d = 2, math.floor(math.sqrt(n)) do
      if n % d == 0 then prime = false break end
    end
    if prime then count = count + 1 end
  end
  return count
end

-- A bug that never returns: only an interrupt or a timeout stops it.
function forever()
  local n = 0
  while true do n = n + 1 end
end
