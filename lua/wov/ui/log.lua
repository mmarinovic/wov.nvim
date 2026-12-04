-- :WoV log: the quest log. Zones and quests with stars and best times, the
-- next goal, and achievements.

local achievements = require("wov.progression.achievements")
local content = require("wov.content")
local float = require("wov.ui.float")
local progress = require("wov.progression.progress")
local util = require("wov.util")
local world = require("wov.progression.world")
local xp = require("wov.progression.xp")

local M = {}

local function best_time(ids)
  local cs = progress.get().challenges
  local total, all = 0, true
  for _, id in ipairs(ids) do
    local c = cs[id]
    if c and c.best_time then
      total = total + c.best_time
    else
      all = false
    end
  end
  return all and total or nil
end

--- The next thing worth doing, as a sentence.
function M.next_goal()
  for _, z in ipairs(content.zones()) do
    if world.zone_unlocked(z) and not world.boss_beaten(z) then
      local nq = world.next_quest(z)
      if nq and not z.quests[nq].optional then
        return string.format("%s: quest %d, %s.", z.name, nq, z.quests[nq].name)
      end
      return string.format("%s: defeat %s.", z.name, z.boss.name)
    end
  end
  return "Every boss is down. Daily quests and side quests keep you sharp."
end

function M.open(on_close)
  local d = progress.get()
  local lines = {}
  local function add(l)
    lines[#lines + 1] = l
  end
  local lvl, into, span = xp.level(d.xp)
  local full, empty = xp.bar(into, span, 20)
  add("")
  add({
    { "  Lv " .. lvl .. "  ", "WovTitle" },
    { full, "WovXpFull" },
    { empty, "WovXpEmpty" },
    {
      string.format(
        "  %d xp total   ★ %d   streak %d (best %d)",
        d.xp,
        world.total_stars(),
        d.streak.count or 0,
        d.streak.best or 0
      ),
      "WovMuted",
    },
  })
  add({ { "  Next: ", "WovMuted" }, { M.next_goal(), "WovGood" } })
  add("")
  for _, z in ipairs(content.zones()) do
    if world.zone_unlocked(z) then
      local got, max = world.stars_of(world.zone_ids(z))
      add({
        { string.format("  %2d ", z.num), "WovMuted" },
        { util.pad(z.name, 24), "WovZone" },
        {
          string.format("★ %d/%d", got, max),
          "WovStar",
        },
        { world.boss_beaten(z) and "   ☠ defeated" or "", "WovGood" },
      })
      for qi, q in ipairs(z.quests) do
        local ids = world.quest_ids(z, qi)
        local qg, qm = world.stars_of(ids)
        local bt = best_time(ids)
        add({
          {
            "      " .. (world.quest_done(z, qi) and "✓ " or "· "),
            world.quest_done(z, qi) and "WovGood" or "WovMuted",
          },
          { util.pad(q.name .. (q.optional and " (" .. (q.kind or "optional") .. ")" or ""), 34) },
          { util.pad(string.format("★ %d/%d", qg, qm), 10), "WovStar" },
          { bt and ("best total " .. util.fmt_time(bt)) or "", "WovMuted" },
        })
      end
      local bc = d.challenges[z.boss.challenge.id]
      add({
        { "      ☠ ", "WovBad" },
        { util.pad(z.boss.name, 34) },
        { util.pad(string.format("★ %d/3", bc and bc.stars or 0), 10), "WovStar" },
        {
          bc and bc.best_time and ("best " .. util.fmt_time(bc.best_time) .. ", " .. bc.best_keys .. " keys") or "",
          "WovMuted",
        },
      })
    else
      add({
        { string.format("  %2d ", z.num), "WovMuted" },
        { util.pad(z.name, 24), "WovLocked" },
        { "locked", "WovLocked" },
      })
    end
  end
  add("")
  add({
    { "  Achievements ", "WovTitle" },
    { string.format("%d/%d", vim.tbl_count(d.achievements), #achievements.list), "WovMuted" },
  })
  for _, a in ipairs(achievements.list) do
    local got = d.achievements[a.id]
    add({
      { got and "  ✪ " or "  ○ ", got and "WovStar" or "WovMuted" },
      { util.pad(a.name, 22), got and "WovTitle" or "WovMuted" },
      { a.desc, "WovMuted" },
    })
  end
  add("")
  add({ { "  q", "WovKey" }, { " close   ", "WovMuted" }, { "j k", "WovKey" }, { " scroll", "WovMuted" } })
  add("")
  float.open(lines, {
    backdrop = true,
    cursorline = true,
    title = "Quest log",
    keys = {
      q = function(close)
        close()
        if on_close then
          vim.schedule(on_close)
        end
      end,
      ["<Esc>"] = function(close)
        close()
      end,
    },
  })
end

return M
