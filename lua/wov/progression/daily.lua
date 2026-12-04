-- The daily quest (the coach): five challenges picked from what the player is
-- slowest or worst at, with spacing so old weak spots come back around.

local content = require("wov.content")
local progress = require("wov.progression.progress")
local scoring = require("wov.progression.scoring")
local util = require("wov.util")

local M = {}

M.SIZE = 5

M.COACH = {
  name = "Coach Marlow",
  portrait = {
    "   _____   ",
    "  [_____]  ",
    "  ( -_- )  ",
    "  /| ⏱ |\\  ",
    "   /   \\   ",
  },
}

local function days_between(a, b)
  local function t(s)
    local y, m, d = s:match("^(%d+)-(%d+)-(%d+)$")
    assert(y, "not a YYYY-MM-DD day: " .. tostring(s))
    return os.time({
      year = tonumber(y) --[[@as integer]],
      month = tonumber(m) --[[@as integer]],
      day = tonumber(d) --[[@as integer]],
      hour = 12,
    })
  end
  return math.floor((t(b) - t(a)) / 86400 + 0.5)
end
M.days_between = days_between

--- How much a challenge needs practice. Higher is weaker.
--- Uses recent history: stars, keys over par, time over the "fast" mark,
--- failures, plus a spacing term that grows with days since last played.
---@param ch wov.Challenge
---@param rec? table progress record
---@param today string
function M.weakness(ch, rec, today)
  if not rec or #(rec.history or {}) == 0 then
    return 0.4 -- unseen: worth a look, below known weak spots
  end
  local h = rec.history
  local recent = {}
  for i = math.max(1, #h - 4), #h do
    recent[#recent + 1] = h[i]
  end
  local stars, over, slow, fails = 0, 0, 0, 0
  for _, r in ipairs(recent) do
    stars = stars + (r.stars or 0)
    if r.ok then
      over = over + math.max(0, (r.keys - ch.par) / math.max(ch.par, 1))
      slow = slow + math.max(0, r.time / scoring.fast_time(ch) - 1)
    else
      fails = fails + 1
    end
  end
  local n = #recent
  local w = (3 - stars / n) / 3 -- 0 (all 3 stars) .. 1
  w = w + math.min(1, over / n) + math.min(1, slow / n) * 0.5 + fails / n
  local since = days_between(h[#h].day or today, today)
  w = w + math.min(1, since / 7) * 0.6
  if since == 0 then
    w = w * 0.5 -- just practised today: let it rest
  end
  return w
end

--- Candidate challenges: quest challenges from unlocked zones.
function M.candidates(unlocked)
  local out = {}
  for _, e in ipairs(content.all()) do
    if e.quest ~= "boss" and unlocked(e.zone) then
      out[#out + 1] = e
    end
  end
  return out
end

--- Pick the day's challenges. Deterministic for a given day and progress.
---@param cands table[] entries from content.all()
---@param records table<string, table>
---@param today string
function M.pick(cands, records, today, size)
  size = size or M.SIZE
  local rand = util.rng(util.seed_of(today))
  local scored = {}
  for _, e in ipairs(cands) do
    scored[#scored + 1] = { e = e, w = M.weakness(e.challenge, records[e.challenge.id], today) + rand() * 0.01 }
  end
  table.sort(scored, function(a, b)
    return a.w > b.w
  end)
  local out, per_quest = {}, {}
  -- At most two from the same quest, so a day is not one drill.
  for _, s in ipairs(scored) do
    local key = s.e.zone.id .. "." .. tostring(s.e.quest)
    if (per_quest[key] or 0) < 2 then
      out[#out + 1] = s.e
      per_quest[key] = (per_quest[key] or 0) + 1
      if #out == size then
        break
      end
    end
  end
  return out
end

--- Today's daily: reuse the stored pick for today, or make a new one.
function M.today(unlocked)
  local d = progress.get()
  local t = progress.today()
  if type(d.daily) ~= "table" or d.daily.day ~= t then
    local picks = M.pick(M.candidates(unlocked), d.challenges, t)
    local ids = {}
    for _, e in ipairs(picks) do
      ids[#ids + 1] = e.challenge.id
    end
    d.daily = { day = t, ids = ids, done = false }
    progress.save()
  end
  local entries = {}
  for _, id in ipairs(d.daily.ids) do
    local e = content.by_id(id)
    if e then
      entries[#entries + 1] = e
    end
  end
  return entries, d.daily
end

--- Award the daily completion bonus once all five drills succeed.
function M.complete(results)
  local d = progress.get()
  for _, r in pairs(results) do
    if not r.res.success then
      return {}
    end
  end
  if d.daily.done then
    return {}
  end
  d.daily.done = true
  d.xp = d.xp + 50
  progress.save()
  return { { { "  ✦ ", "WovStar" }, { "Daily bonus +50 xp", "WovXpFull" } } }
end

return M
