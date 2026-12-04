local T = require("helpers")
local xp = require("wov.progression.xp")
local progress = require("wov.progression.progress")
local world = require("wov.progression.world")
local content = require("wov.content")

local tmp = vim.fn.tempname() .. "/progress.json"

T.describe("xp", function()
  T.it("level 1 starts at 0 and the curve rises", function()
    T.eq(xp.total_for(1), 0)
    for l = 2, xp.MAX_LEVEL do
      T.ok(xp.total_for(l) > xp.total_for(l - 1), "curve must rise at level " .. l)
    end
  end)
  T.it("maps xp to level and progress", function()
    T.eq({ xp.level(0) }, { 1, 0, xp.total_for(2) })
    local l, into = xp.level(xp.total_for(5) + 3)
    T.eq(l, 5)
    T.eq(into, 3)
    T.eq(xp.level(10 ^ 9), 60)
  end)
  T.it("awards more for par, speed, first try and bosses", function()
    local one = xp.award({ zone_num = 1, stars = 1 })
    local two = xp.award({ zone_num = 1, stars = 2 })
    local three = xp.award({ zone_num = 1, stars = 3 })
    T.ok(one < two and two < three, "stars should raise xp")
    T.eq(xp.award({ zone_num = 1, stars = 0 }), 0)
    T.eq(xp.award({ zone_num = 1, stars = 1, first_try = true }), one + 5)
    T.eq(xp.award({ zone_num = 1, stars = 1, boss = true }), one * 5)
    T.ok(xp.award({ zone_num = 1, stars = 3, replay = true }) < three, "replays give less")
  end)
end)

T.describe("progress", function()
  T.it("saves and loads", function()
    progress.set(progress.empty())
    progress.record("x.1", { success = true, keys = 4, time = 2.5, par = 5 }, 3)
    progress.get().xp = 42
    progress.save(tmp)
    progress.set(nil)
    local d = progress.load(tmp)
    T.eq(d.xp, 42)
    T.eq(d.challenges["x.1"].stars, 3)
    T.eq(d.challenges["x.1"].best_keys, 4)
    T.eq(#d.challenges["x.1"].history, 1)
  end)
  T.it("keeps best results and counts failures", function()
    progress.set(progress.empty())
    progress.record("x.2", { success = true, keys = 9, time = 9, par = 5 }, 1)
    progress.record("x.2", { success = true, keys = 5, time = 12, par = 5 }, 2)
    local c = progress.record("x.2", { success = false, keys = 30, time = 60, par = 5 }, 0)
    T.eq({ c.stars, c.best_keys, c.best_time, c.fails, c.wins, c.plays }, { 2, 5, 9, 1, 2, 3 })
  end)
  T.it("survives a broken file", function()
    vim.fn.mkdir(vim.fn.fnamemodify(tmp, ":h"), "p")
    vim.fn.writefile({ "{not json" }, tmp)
    local notify = vim.notify
    ---@diagnostic disable-next-line: duplicate-set-field
    vim.notify = function() end
    T.eq(progress.load(tmp).xp, 0)
    vim.notify = notify
    T.eq(vim.fn.readfile(tmp .. ".broken"), { "{not json" }, "the broken file is kept")
    T.eq(vim.fn.filereadable(tmp), 0)
  end)
end)

T.describe("world", function()
  T.it("opens zone 1 only, then the next zone after its boss", function()
    progress.set(progress.empty())
    local z1, z2 = content.get("meadows"), content.get("wordwood")
    T.ok(world.zone_unlocked(z1))
    T.ok(not world.zone_unlocked(z2))
    progress.get().bosses.meadows = true
    T.ok(world.zone_unlocked(z2))
  end)
  T.it("opens the boss after the learn quests", function()
    progress.set(progress.empty())
    local z = assert(content.get("meadows"))
    T.eq(world.next_quest(z), 1)
    for qi, q in ipairs(z.quests) do
      if q.optional then
        break
      end
      T.ok(not world.boss_open(z))
      for _, ch in ipairs(z.quests[qi].challenges) do
        progress.record(ch.id, { success = true, keys = 1, time = 1, par = 1 }, 2)
      end
      world.on_quest_complete(z, qi)
    end
    T.ok(world.boss_open(z))
    T.eq(world.next_quest(z), nil)
  end)
  T.it("does not complete a quest with unwon challenges", function()
    progress.set(progress.empty())
    local z = assert(content.get("meadows"))
    progress.record(z.quests[1].challenges[1].id, { success = true, keys = 1, time = 1, par = 1 }, 2)
    world.on_quest_complete(z, 1)
    T.ok(not world.quest_done(z, 1))
  end)
end)
