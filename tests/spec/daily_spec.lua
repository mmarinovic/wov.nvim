local T = require("helpers")
local daily = require("wov.progression.daily")
local progress = require("wov.progression.progress")
local achievements = require("wov.progression.achievements")

local function entry(id, zone, quest, par)
  return { challenge = { id = id, par = par or 4 }, zone = { id = zone }, quest = quest or 1 }
end

local function rec(day, runs)
  local h = {}
  for _, r in ipairs(runs) do
    h[#h + 1] = { day = day, keys = r[1], time = r[2], stars = r[3], ok = r[3] > 0, par = 4 }
  end
  return { history = h }
end

T.describe("daily", function()
  local today = "2026-11-29"

  T.it("ranks weak results above strong ones", function()
    local ch = { id = "a", par = 4 }
    local strong = daily.weakness(ch, rec("2026-11-27", { { 4, 2, 3 }, { 4, 2, 3 } }), today)
    local weak = daily.weakness(ch, rec("2026-11-27", { { 12, 30, 1 }, { 30, 60, 0 } }), today)
    T.ok(weak > strong, string.format("weak %.2f should beat strong %.2f", weak, strong))
  end)

  T.it("brings old challenges back (spacing)", function()
    local ch = { id = "a", par = 4 }
    local recent = daily.weakness(ch, rec("2026-11-28", { { 5, 6, 2 } }), today)
    local old = daily.weakness(ch, rec("2026-11-10", { { 5, 6, 2 } }), today)
    T.ok(old > recent, "older results should score higher")
  end)

  T.it("picks five, weakest first, at most two per quest", function()
    local cands, records = {}, {}
    for i = 1, 4 do
      local id = "z.q1." .. i
      cands[#cands + 1] = entry(id, "z", 1)
      records[id] = rec("2026-11-28", { { 20, 40, 1 } })
    end
    for i = 1, 6 do
      local id = "z.q2." .. i
      cands[#cands + 1] = entry(id, "z", 2)
      records[id] = rec("2026-11-28", { { 4, 2, 3 } })
    end
    cands[#cands + 1] = entry("y.q1.1", "y", 1)
    local picks = daily.pick(cands, records, today)
    T.eq(#picks, 5)
    local from_q1 = 0
    for _, e in ipairs(picks) do
      if e.challenge.id:find("^z%.q1") then
        from_q1 = from_q1 + 1
      end
    end
    T.eq(from_q1, 2)
    T.ok(picks[1].challenge.id:find("^z%.q1"), "weakest first")
  end)

  T.it("is stable for a day", function()
    local cands = {}
    for i = 1, 20 do
      cands[i] = entry("c." .. i, "z" .. i, 1)
    end
    local a = daily.pick(cands, {}, today)
    local b = daily.pick(cands, {}, today)
    T.eq(
      vim.tbl_map(function(e)
        return e.challenge.id
      end, a),
      vim.tbl_map(function(e)
        return e.challenge.id
      end, b)
    )
  end)
end)

T.describe("achievements", function()
  T.it("unlocks First Steps and Dot Matrix from a result", function()
    progress.set(progress.empty())
    local item = { challenge = { id = "x", par = 20 }, zone = "foundry", quest = 1 }
    local log = {}
    for i = 1, 10 do
      log[i] = "."
    end
    local res = { success = true, keys = 10, time = 9, log = log, par = 20 }
    progress.record("x", res, 2)
    local new = achievements.on_result(item, res, 2, nil)
    local ids = vim.tbl_map(function(a)
      return a.id
    end, new)
    T.ok(vim.tbl_contains(ids, "first_steps"), "first_steps")
    T.ok(vim.tbl_contains(ids, "dot_matrix"), "dot_matrix")
    T.eq(#achievements.on_result(item, res, 2, nil) > 0 and "again" or "once", "once")
  end)
  T.it("has between 15 and 25 achievements with unique ids", function()
    local seen = {}
    for _, a in ipairs(achievements.list) do
      T.ok(not seen[a.id], "duplicate " .. a.id)
      seen[a.id] = true
    end
    T.ok(#achievements.list >= 15 and #achievements.list <= 25)
  end)
end)

T.describe("ui smoke", function()
  T.it("opens the map, the log and a quest dialogue without errors", function()
    progress.set(progress.empty())
    T.reset_windows()
    require("wov").map()
    T.ok(vim.api.nvim_win_get_config(0).relative ~= "", "map float should be focused")
    vim.cmd("close")
    require("wov").log()
    vim.cmd("close")
    require("wov").play("meadows", 1)
    T.ok(vim.api.nvim_win_get_config(0).relative ~= "", "dialog float should be focused")
    vim.cmd("close")
  end)
end)
