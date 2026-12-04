-- Saved progress: JSON in stdpath("data")/wov/progress.json.

local M = {}

local VERSION = 1
local HISTORY = 12

function M.path()
  return vim.fn.stdpath("data") .. "/wov/progress.json"
end

function M.empty()
  return {
    version = VERSION,
    xp = 0,
    challenges = {}, -- id -> { plays, wins, fails, stars, best_keys, best_time, history = { {day, keys, time, stars, par} } }
    quests = {}, -- "zone.q1" -> true
    bosses = {}, -- zone -> true
    achievements = {}, -- id -> day unlocked
    stats = {}, -- counters for achievements
    streak = { last = nil, count = 0, best = 0 },
    daily = {}, -- { day, ids, done }
    strict = false,
    endgame = { expeditions = {}, forge = {} }, -- id -> state; see wov.endgame
  }
end

local data = nil

---@return string
local function today()
  return tostring(os.date("%Y-%m-%d"))
end
M.today = today

--- Read and decode the progress file at `path`.
---@return table? data, string? problem nil data and nil problem: no file yet
function M.read(path)
  local ok, content = pcall(vim.fn.readfile, path)
  if not ok or #content == 0 then
    return nil
  end
  local okj, decoded = pcall(vim.json.decode, table.concat(content, "\n"), { luanil = { object = true, array = true } })
  if not okj or type(decoded) ~= "table" then
    return nil, "not valid JSON"
  end
  return decoded
end

--- Load from disk (or `path` in tests). A missing file gives fresh progress.
--- A broken one is kept as <path>.broken, so the next save can't erase it.
function M.load(path)
  path = path or M.path()
  local d, problem = M.read(path)
  if problem then
    local backup = path .. ".broken"
    vim.uv.fs_rename(path, backup)
    vim.notify(
      string.format("WoV: %s is %s. Starting fresh; the old file is kept as %s", path, problem, backup),
      vim.log.levels.WARN
    )
  end
  local loaded = assert(vim.tbl_deep_extend("keep", d or {}, M.empty()))
  -- JSON turns empty tables into arrays; normalise the maps.
  for _, k in ipairs({ "challenges", "quests", "bosses", "achievements", "stats" }) do
    if vim.islist(loaded[k]) and #loaded[k] == 0 then
      loaded[k] = vim.empty_dict()
    end
  end
  data = loaded
  return loaded
end

function M.get()
  return data or M.load()
end

function M.save(path)
  path = path or M.path()
  vim.fn.mkdir(vim.fn.fnamemodify(path, ":h"), "p")
  local tmp = path .. ".tmp"
  vim.fn.writefile({ vim.json.encode(M.get()) }, tmp)
  vim.uv.fs_rename(tmp, path)
end

function M.set(d)
  data = d
end

function M.reset(path)
  data = M.empty()
  M.save(path)
end

--- Record a challenge result. Returns the per-challenge record and whether
--- this was a first-try win.
function M.record(id, res, stars)
  local d = M.get()
  local c = d.challenges[id]
  if not c then
    c = { plays = 0, wins = 0, fails = 0, stars = 0, history = {} }
    d.challenges[id] = c
  end
  local first_try = res.success and c.plays == 0
  local improved = stars > (c.stars or 0)
  c.plays = c.plays + 1
  if res.success then
    c.wins = c.wins + 1
    c.stars = math.max(c.stars or 0, stars)
    if not c.best_keys or res.keys < c.best_keys then
      c.best_keys = res.keys
    end
    if not c.best_time or res.time < c.best_time then
      c.best_time = res.time
    end
  else
    c.fails = c.fails + 1
  end
  table.insert(
    c.history,
    { day = today(), keys = res.keys, time = res.time, stars = stars, par = res.par, ok = res.success }
  )
  while #c.history > HISTORY do
    table.remove(c.history, 1)
  end
  M.touch_streak()
  return c, first_try, improved
end

function M.touch_streak()
  local d = M.get()
  local t = today()
  local s = d.streak
  if s.last == t then
    return
  end
  local yesterday = os.date("%Y-%m-%d", os.time() - 86400)
  s.count = (s.last == yesterday) and (s.count + 1) or 1
  s.best = math.max(s.best or 0, s.count)
  s.last = t
end

function M.bump(stat, n)
  local d = M.get()
  d.stats[stat] = (d.stats[stat] or 0) + (n or 1)
  return d.stats[stat]
end

return M
