-- XP and level curve. Pure functions, unit tested.

local M = {}

M.MAX_LEVEL = 60

--- Total XP needed to reach `level` (level 1 needs 0).
function M.total_for(level)
  if level <= 1 then
    return 0
  end
  return math.floor(25 * (level - 1) ^ 1.6)
end

--- Level for a total XP amount, plus progress inside that level.
---@return integer level, integer into, integer span
function M.level(xp)
  local lvl = 1
  while lvl < M.MAX_LEVEL and xp >= M.total_for(lvl + 1) do
    lvl = lvl + 1
  end
  if lvl == M.MAX_LEVEL then
    return lvl, 0, 0
  end
  local base = M.total_for(lvl)
  return lvl, xp - base, M.total_for(lvl + 1) - base
end

--- XP for one result.
---@param opts { zone_num: integer, boss?: boolean, stars: integer, first_try?: boolean, replay?: boolean }
function M.award(opts)
  if opts.stars == 0 then
    return 0
  end
  local base = 10 + 2 * (opts.zone_num or 1)
  local xp = base
  if opts.stars >= 2 then
    xp = xp + math.floor(base * 0.5) -- at or under par
  end
  if opts.stars >= 3 then
    xp = xp + math.floor(base * 0.25) -- fast
  end
  if opts.first_try then
    xp = xp + 5
  end
  if opts.boss then
    xp = xp * 5
  end
  if opts.replay then
    xp = math.ceil(xp / 2)
  end
  return xp
end

--- A text XP bar.
function M.bar(into, span, width)
  if span <= 0 then
    return string.rep("█", width), ""
  end
  local full = math.floor(width * into / span + 0.5)
  return string.rep("█", full), string.rep("░", width - full)
end

return M
