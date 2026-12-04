-- Stars, XP and levels. Pure functions, unit tested.

local M = {}

--- Seconds under which a challenge counts as "fast".
---@param ch wov.Challenge
function M.fast_time(ch)
  if ch.time then
    return ch.time
  end
  if ch.time_limit then
    return ch.time_limit * 0.6
  end
  return 3 + ch.par * 0.8
end

--- 0 (failed), 1 finished, 2 at or under par, 3 at or under par and fast.
---@param ch wov.Challenge
---@param res { success: boolean, keys: integer, time: number }
function M.stars(ch, res)
  if not res.success then
    return 0
  end
  if res.keys > ch.par then
    return 1
  end
  if res.time <= M.fast_time(ch) then
    return 3
  end
  return 2
end

return M
