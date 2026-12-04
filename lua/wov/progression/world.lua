-- World rules: unlocking, quest completion, recording results and XP.

local content = require("wov.content")
local progress = require("wov.progression.progress")
local xp = require("wov.progression.xp")

local M = {}

function M.quest_key(zone, qi)
  return zone.id .. ".q" .. qi
end

function M.zone_unlocked(zone)
  if zone.num == 1 then
    return true
  end
  local prev = content.get(content.order[zone.num - 1])
  return prev ~= nil and progress.get().bosses[prev.id] == true
end

function M.quest_done(zone, qi)
  return progress.get().quests[M.quest_key(zone, qi)] == true
end

--- Quests marked `optional = true` (practice, mixed) are not needed for the boss.
function M.boss_open(zone)
  for qi, q in ipairs(zone.quests) do
    if not q.optional and not M.quest_done(zone, qi) then
      return false
    end
  end
  return true
end

function M.boss_beaten(zone)
  return progress.get().bosses[zone.id] == true
end

--- The quest Enter leads to: the first unfinished learn quest; once the
--- boss is down, the first unfinished optional one. nil means "the boss".
function M.next_quest(zone)
  for qi, q in ipairs(zone.quests) do
    if not q.optional and not M.quest_done(zone, qi) then
      return qi
    end
  end
  if M.boss_beaten(zone) then
    for qi, q in ipairs(zone.quests) do
      if q.optional and not M.quest_done(zone, qi) then
        return qi
      end
    end
  end
end

function M.stars_of(ids)
  local got, max = 0, 0
  local cs = progress.get().challenges
  for _, id in ipairs(ids) do
    max = max + 3
    got = got + ((cs[id] and cs[id].stars) or 0)
  end
  return got, max
end

function M.zone_ids(zone)
  local ids = {}
  for _, q in ipairs(zone.quests) do
    for _, ch in ipairs(q.challenges) do
      ids[#ids + 1] = ch.id
    end
  end
  ids[#ids + 1] = zone.boss.challenge.id
  return ids
end

function M.quest_ids(zone, qi)
  local ids = {}
  for _, ch in ipairs(zone.quests[qi].challenges) do
    ids[#ids + 1] = ch.id
  end
  return ids
end

function M.total_stars()
  local got = 0
  for _, c in pairs(progress.get().challenges) do
    got = got + (c.stars or 0)
  end
  return got
end

--- Hooks run after each result (achievements plug in here).
M.result_hooks = {
  function(...)
    return require("wov.progression.achievements").hook(...)
  end,
}

--- Record a result: progress, XP, level-ups. Returns { xp, extra } for the card.
function M.on_result(item, res, stars)
  local d = progress.get()
  local zone = item.zone and content.get(item.zone)
  if not zone then
    local entry = content.by_id(item.challenge.id)
    zone = entry and entry.zone
  end
  local before = d.challenges[item.challenge.id]
  local replay = not item.side and before ~= nil and (before.wins or 0) > 0
  local _, first_try = progress.record(item.challenge.id, res, stars)
  local gained = xp.award({
    zone_num = zone and zone.num or item.zone_num or 1,
    boss = item.quest == "boss" or item.raid == true,
    stars = stars,
    first_try = first_try,
    replay = replay,
  })
  local lvl_before = xp.level(d.xp)
  d.xp = d.xp + gained
  local lvl_after = xp.level(d.xp)
  local extra = {}
  if lvl_after > lvl_before then
    extra[#extra + 1] = { { "  ▲ ", "WovStar" }, { "Level " .. lvl_after .. "!", "WovTitle" } }
  end
  if item.quest == "boss" and res.success and zone and not d.bosses[zone.id] then
    d.bosses[zone.id] = true
    local nxt = content.get(content.order[zone.num + 1] or "")
    extra[#extra + 1] = { { "  ☠ ", "WovBad" }, { zone.boss.name .. " defeated!", "WovTitle" } }
    if nxt then
      extra[#extra + 1] = { { "  ⚑ ", "WovGood" }, { nxt.name .. " is now open", "WovGood" } }
    end
  end
  for _, hook in ipairs(M.result_hooks) do
    for _, l in ipairs(hook(item, res, stars, zone) or {}) do
      extra[#extra + 1] = l
    end
  end
  progress.save()
  return { xp = gained, extra = extra }
end

--- A quest is complete once each of its challenges has been won.
function M.on_quest_complete(zone, qi)
  local d = progress.get()
  for _, ch in ipairs(zone.quests[qi].challenges) do
    local c = d.challenges[ch.id]
    if not (c and (c.wins or 0) > 0) then
      return {}
    end
  end
  local key = M.quest_key(zone, qi)
  local lines = {}
  if not d.quests[key] then
    d.quests[key] = true
    progress.save()
    if M.boss_open(zone) and not M.boss_beaten(zone) then
      lines[#lines + 1] = { { "  ☠ ", "WovBad" }, { zone.boss.name .. " awaits.", "WovTitle" } }
    end
  end
  return lines
end

return M
