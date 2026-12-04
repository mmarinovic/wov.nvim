-- The world map: zones with locks and stars, level and XP bar, and details
-- of the selected zone (story, what you learn, the trail).

local content = require("wov.content")
local float = require("wov.ui.float")
local progress = require("wov.progression.progress")
local util = require("wov.util")
local world = require("wov.progression.world")
local xp = require("wov.progression.xp")

local M = {}

local WIDTH = 80
local selected = nil

--- Cut `s` to `w` cells, at a space where possible, with … when cut.
local function fit(s, w)
  if util.width(s) <= w then
    return s
  end
  local cut = vim.fn.strcharpart(s, 0, w - 1)
  cut = cut:match("^(.*%S)%s") or cut
  return cut .. "…"
end

--- The trail through a zone: done ✓, current ◉, later ○, boss ☠.
local function trail_chunks(zone, at)
  local chunks = {}
  for qi, q in ipairs(zone.quests) do
    local name = q.name:gsub("^The ", "")
    local mark, group
    if qi == at then
      mark, group = "◉", "WovStar"
    elseif world.quest_done(zone, qi) then
      mark, group = "✓", "WovGood"
    else
      mark, group = "○", "WovMuted"
    end
    chunks[#chunks + 1] = { mark .. " " .. name, group }
    chunks[#chunks + 1] = { " ─ ", "WovMuted" }
  end
  local boss = zone.boss.name:gsub(",.*", ""):gsub("^The ", "")
  chunks[#chunks + 1] = { "☠ " .. boss, at == "boss" and "WovBad" or "WovMuted" }
  return chunks
end

--- Wrap a trail across lines, breaking only between stops.
local function trail_lines(prefix, chunks, width)
  local indent = string.rep(" ", util.width(prefix[1]))
  local lines, line, used = {}, { prefix }, util.width(prefix[1])
  for i = 1, #chunks, 2 do
    local stop, sep = chunks[i], chunks[i + 1]
    local w = util.width(stop[1]) + (sep and util.width(sep[1]) or 0)
    if used + w > width and #line > 1 then
      lines[#lines + 1] = line
      line, used = { { indent } }, #indent
    end
    line[#line + 1] = stop
    if sep then
      line[#line + 1] = sep
    end
    used = used + w
  end
  lines[#lines + 1] = line
  return lines
end

local function zone_status(z)
  if not world.zone_unlocked(z) then
    return "locked", "WovLocked"
  elseif world.boss_beaten(z) then
    return "✓ cleared", "WovGood"
  elseif world.boss_open(z) then
    return "☠ boss awaits", "WovBad"
  elseif world.next_quest(z) == 1 and not world.quest_done(z, 1) then
    return "new", "WovStar"
  end
  return "in progress", "WovStar"
end

--- Paragraph `text` with a label in the left column.
local function para(lines, label, text, group)
  for i, l in ipairs(util.wrap(text, WIDTH - 15)) do
    lines[#lines + 1] = { { i == 1 and util.pad("  " .. label, 13) or string.rep(" ", 13), "WovMuted" }, { l, group } }
  end
end

--- Level, XP bar, stars, streak and the shortcuts to other screens.
---@return wov.Line[]
local function header()
  local d = progress.get()
  local lvl, into, span = xp.level(d.xp)
  local full, empty = xp.bar(into, span, 24)
  local daily_done = type(d.daily) == "table" and d.daily.day == progress.today() and d.daily.done
  return {
    "",
    {
      { "  Lv " .. lvl .. "  ", "WovTitle" },
      { full, "WovXpFull" },
      { empty, "WovXpEmpty" },
      { span > 0 and string.format("  %d/%d xp", into, span) or "  max level", "WovMuted" },
      { "   ★ " .. world.total_stars(), "WovStar" },
      { (d.streak.count or 0) > 1 and ("   " .. d.streak.count .. "-day streak") or "", "WovGood" },
    },
    {
      { "  " },
      { "d", "WovKey" },
      { daily_done and " daily quest ✓   " or " daily quest   ", daily_done and "WovGood" or "WovMuted" },
      { "a", "WovKey" },
      { " arena   ", "WovMuted" },
      { "L", "WovKey" },
      { " quest log   ", "WovMuted" },
      { "E", "WovKey" },
      { require("wov.endgame").unlocked() and " endgame" or " endgame (locked)", "WovMuted" },
    },
  }
end

--- One row per zone: number, name, stars, keys, status.
local function zone_rows(zones, sel)
  local rows = {}
  for i, z in ipairs(zones) do
    local status, sgroup = zone_status(z)
    local unlocked = world.zone_unlocked(z)
    local got, max = world.stars_of(world.zone_ids(z))
    local here = i == sel
    rows[#rows + 1] = {
      { here and " ▸ " or "   ", "WovStar" },
      { string.format("%2d  ", z.num), "WovMuted" },
      { util.pad(z.name, 22), unlocked and (here and "WovTitle" or "WovZone") or "WovLocked" },
      { util.pad(unlocked and string.format("★ %d/%d", got, max) or "", 12), "WovStar" },
      { util.pad(unlocked and fit(z.skills, 21) or "", 22), "WovMuted" },
      { status, sgroup },
    }
  end
  return rows
end

--- What the selected zone is about, and the keys that act on it.
---@return wov.Line[] lines, wov.Line keys
local function details(z)
  local lines = { { { "  " .. z.name, "WovTitle" } } } ---@type wov.Line[]
  para(lines, "", z.tagline, "WovMuted")
  lines[#lines + 1] = ""
  if not world.zone_unlocked(z) then
    local prev = assert(content.get(content.order[z.num - 1]), "zone 1 is never locked")
    para(lines, "Locked", string.format("Defeat %s in %s to open the way.", prev.boss.name, prev.name), "WovLocked")
    para(lines, "You learn", z.learn or z.skills, "WovLocked")
    lines[#lines + 1] = ""
    return lines, { { "  q", "WovKey" }, { " close", "WovMuted" } }
  end
  para(lines, "Story", z.story or "")
  para(lines, "You learn", z.learn or z.skills)
  lines[#lines + 1] = ""
  local stops = trail_chunks(z, world.boss_open(z) and "boss" or (world.next_quest(z) or 1))
  vim.list_extend(lines, trail_lines({ "  Trail      ", "WovMuted" }, stops, WIDTH - 4))
  lines[#lines + 1] = ""
  local beaten, side = world.boss_beaten(z), world.boss_beaten(z) and z.side
  local who = z.giver and z.giver.name or "the quest giver"
  local enter = world.next_quest(z) and ("talk to " .. who) or (beaten and "fight the boss again" or "face the boss")
  return lines,
    {
      { "  ⏎", "WovKey" },
      { " " .. enter .. "   ", "WovMuted" },
      { "1-" .. #z.quests, "WovKey" },
      { " replay quest   ", "WovMuted" },
      { "b", "WovKey" },
      { " boss   ", "WovMuted" },
      { side and "s" or "", "WovKey" },
      { side and " side quest   " or "", "WovMuted" },
      { "q", "WovKey" },
      { " close", "WovMuted" },
    }
end

--- The whole map for selection `sel`, `height` lines tall when given: blank
--- lines go above the key hints so the window keeps one height whichever
--- zone is selected.
---@return wov.Line[]
local function build(zones, sel, height)
  local rule = { { "  " .. string.rep("─", WIDTH - 4), "WovMuted" } }
  local lines = header()
  lines[#lines + 1] = rule
  vim.list_extend(lines, zone_rows(zones, sel))
  lines[#lines + 1] = rule
  local about, keys = details(zones[sel])
  vim.list_extend(lines, about)
  for _ = #lines + 3, height or 0 do
    lines[#lines + 1] = ""
  end
  lines[#lines + 1] = keys
  lines[#lines + 1] = ""
  return lines
end

M._build = build

---@param play { quest: fun(zone: wov.Zone, qi: integer), boss: fun(zone: wov.Zone), side: fun(zone: wov.Zone), daily?: fun(), arena?: fun(), log?: fun(), endgame?: fun() }
function M.open(play)
  local zones = content.zones()
  if not selected then
    selected = 1
    for i, z in ipairs(zones) do
      if world.zone_unlocked(z) then
        selected = i
      end
    end
  end

  -- The tallest zone sets one fixed height for all of them.
  local tallest = 0
  for i = 1, #zones do
    tallest = math.max(tallest, #build(zones, i))
  end

  local function move(delta)
    return function(_, redraw)
      selected = math.max(1, math.min(#zones, selected + delta))
      redraw()
    end
  end
  local function jump(to)
    return function(_, redraw)
      selected = to
      redraw()
    end
  end
  local function with_zone(fn)
    return function(close)
      local z = zones[selected]
      if not world.zone_unlocked(z) then
        vim.notify("WoV: " .. z.name .. " is still locked", vim.log.levels.INFO)
        return
      end
      close()
      vim.schedule(function()
        fn(z)
      end)
    end
  end

  local keys = {
    j = move(1),
    k = move(-1),
    ["<Down>"] = move(1),
    ["<Up>"] = move(-1),
    gg = jump(1),
    G = jump(#zones),
    ["<CR>"] = with_zone(function(z)
      local nq = world.next_quest(z)
      if nq then
        play.quest(z, nq)
      else
        play.boss(z)
      end
    end),
    b = with_zone(play.boss),
    s = with_zone(play.side),
    q = function(close)
      close()
    end,
    ["<Esc>"] = function(close)
      close()
    end,
  }
  for qi = 1, 9 do
    keys[tostring(qi)] = with_zone(function(z)
      if z.quests[qi] then
        play.quest(z, qi)
      end
    end)
  end
  for lhs, field in pairs({ a = "arena", d = "daily", E = "endgame", L = "log" }) do
    if play[field] then
      keys[lhs] = function(close)
        close()
        vim.schedule(play[field])
      end
    end
  end

  float.open(function()
    return build(zones, selected, tallest)
  end, {
    title = "⚔ World of Vim",
    fixed_width = WIDTH,
    zindex = 50,
    backdrop = true,
    keys = keys,
  })
end

return M
