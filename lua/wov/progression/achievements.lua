-- Achievements. Each has a check run after every result; unlocked ones are
-- stored with the day they were earned.

local progress = require("wov.progression.progress")
local xp = require("wov.progression.xp")

local M = {}

local function count_key(log, key)
  local n = 0
  for _, k in ipairs(log or {}) do
    if k == key then
      n = n + 1
    end
  end
  return n
end

local function has_key(log, keys)
  for _, k in ipairs(log or {}) do
    if keys[k] then
      return true
    end
  end
  return false
end

local ARROWS = { ["<Left>"] = true, ["<Right>"] = true, ["<Up>"] = true, ["<Down>"] = true }

local function bosses_beaten()
  local n = 0
  for _, v in pairs(progress.get().bosses) do
    if v then
      n = n + 1
    end
  end
  return n
end

---@class wov.Achievement
---@field id string
---@field name string
---@field desc string
---@field check fun(ctx: table): boolean

---@type wov.Achievement[]
M.list = {
  { id = "first_steps", name = "First Steps", desc = "Finish your first challenge.", check = function(c)
    return c.res.success
  end },
  { id = "no_arrows", name = "No Arrows Attached", desc = "Defeat the Homerow Forest boss without ever touching an arrow key there.", check = function(c)
    return c.zone_id == "meadows" and c.boss and c.res.success and (progress.get().stats["arrows.meadows"] or 0) == 0
  end },
  { id = "surgeon", name = "Surgeon", desc = "Clear a Bracket Caverns challenge at or under par.", check = function(c)
    return c.zone_id == "brackets" and c.stars >= 2
  end },
  { id = "dot_matrix", name = "Dot Matrix", desc = "Press . ten times in one challenge.", check = function(c)
    return c.res.success and count_key(c.res.log, ".") >= 10
  end },
  { id = "macro_mage", name = "Macro Mage", desc = "Defeat the Macro Citadel boss.", check = function(c)
    return c.zone_id == "citadel" and c.boss and c.res.success
  end },
  { id = "daily_grinder", name = "Daily Grinder", desc = "Play seven days in a row.", check = function()
    return (progress.get().streak.count or 0) >= 7
  end },
  { id = "par_course", name = "Par for the Course", desc = "Finish 10 challenges at or under par.", check = function()
    return (progress.get().stats.at_par or 0) >= 10
  end },
  { id = "precision", name = "Precision Engineer", desc = "Finish 100 challenges at or under par.", check = function()
    return (progress.get().stats.at_par or 0) >= 100
  end },
  { id = "hat_trick", name = "Hat Trick", desc = "Three 3-star challenges in a row.", check = function()
    return (progress.get().stats.three_star_run or 0) >= 3
  end },
  { id = "quicksilver", name = "Quicksilver", desc = "Clear a challenge of par 5 or more in under 3 seconds.", check = function(c)
    return c.res.success and c.ch.par >= 5 and c.res.time < 3
  end },
  { id = "minimalist", name = "Minimalist", desc = "Clear a challenge with a single keystroke.", check = function(c)
    return c.res.success and c.res.keys == 1
  end },
  { id = "boss_slayer", name = "Boss Slayer", desc = "Defeat your first boss.", check = function()
    return bosses_beaten() >= 1
  end },
  { id = "halfway", name = "Halfway There", desc = "Defeat five bosses.", check = function()
    return bosses_beaten() >= 5
  end },
  { id = "world_tour", name = "World Tour", desc = "Defeat every zone's boss.", check = function()
    return bosses_beaten() >= #require("wov.content").order
  end },
  { id = "apprentice", name = "Apprentice", desc = "Reach level 10.", check = function()
    return xp.level(progress.get().xp) >= 10
  end },
  { id = "journeyman", name = "Journeyman", desc = "Reach level 30.", check = function()
    return xp.level(progress.get().xp) >= 30
  end },
  { id = "grandmaster", name = "Grandmaster", desc = "Reach level 60.", check = function()
    return xp.level(progress.get().xp) >= 60
  end },
  { id = "comeback", name = "Comeback", desc = "Win a challenge you failed before.", check = function(c)
    return c.res.success and c.record and (c.record.fails or 0) > 0 and c.record.wins == 1
  end },
  { id = "second_thoughts", name = "Second Thoughts", desc = "Use u and Ctrl-r in one challenge, and still finish it.", check = function(c)
    return c.res.success and has_key(c.res.log, { u = true }) and has_key(c.res.log, { ["<C-R>"] = true, ["<C-r>"] = true })
  end },
  { id = "lighthouse", name = "Lighthouse Keeper", desc = "Use * or # and then n in one challenge.", check = function(c)
    return c.res.success and has_key(c.res.log, { ["*"] = true, ["#"] = true }) and has_key(c.res.log, { n = true, N = true })
  end },
  { id = "side_hustle", name = "Side Hustle", desc = "Clear 25 side quest challenges.", check = function()
    return (progress.get().stats.side_wins or 0) >= 25
  end },
  { id = "night_owl", name = "Night Owl", desc = "Clear a challenge between midnight and 4 am.", check = function(c)
    local h = tonumber(os.date("%H"))
    return c.res.success and h < 4
  end },
}

--- Update stats from a result, then unlock what is now earned.
--- Returns newly unlocked achievements.
function M.on_result(item, res, stars, zone)
  local d = progress.get()
  local zone_id = zone and zone.id or item.zone
  if has_key(res.log, ARROWS) and zone_id then
    progress.bump("arrows." .. zone_id)
  end
  if res.success and stars >= 2 then
    progress.bump("at_par")
  end
  if stars == 3 then
    progress.bump("three_star_run")
  else
    d.stats.three_star_run = 0
  end
  if item.side and res.success then
    progress.bump("side_wins")
  end
  local ctx = {
    item = item,
    ch = item.challenge,
    res = res,
    stars = stars,
    zone_id = zone_id,
    boss = item.quest == "boss",
    record = d.challenges[item.challenge.id],
  }
  local new = {}
  for _, a in ipairs(M.list) do
    if not d.achievements[a.id] then
      local ok, earned = pcall(a.check, ctx)
      if ok and earned then
        d.achievements[a.id] = progress.today()
        new[#new + 1] = a
      end
    end
  end
  return new
end

--- Result hook for world.lua: card lines for new achievements.
function M.hook(item, res, stars, zone)
  local lines = {}
  for _, a in ipairs(M.on_result(item, res, stars, zone)) do
    lines[#lines + 1] = { { "  ✪ ", "WovStar" }, { a.name, "WovTitle" }, { "  " .. a.desc, "WovMuted" } }
  end
  return lines
end

return M
