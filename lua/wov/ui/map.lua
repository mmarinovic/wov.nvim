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

--- Build the map lines for selection `sel`. `pad` blank lines go above the
--- key hints so the window keeps one height whichever zone is selected.
local function build(zones, sel, pad)
  local d = progress.get()
  local lines = {}
  local function add(l)
    lines[#lines + 1] = l
  end
  local function para(label, text, group)
    for i, l in ipairs(util.wrap(text, WIDTH - 15)) do
      add({ { i == 1 and util.pad("  " .. label, 13) or string.rep(" ", 13), "WovMuted" }, { l, group } })
    end
  end

  local lvl, into, span = xp.level(d.xp)
  local full, empty = xp.bar(into, span, 24)
  add("")
  add({
    { "  Lv " .. lvl .. "  ", "WovTitle" },
    { full, "WovXpFull" },
    { empty, "WovXpEmpty" },
    { span > 0 and string.format("  %d/%d xp", into, span) or "  max level", "WovMuted" },
    { "   ★ " .. world.total_stars(), "WovStar" },
    { (d.streak.count or 0) > 1 and ("   " .. d.streak.count .. "-day streak") or "", "WovGood" },
  })
  local daily_done = type(d.daily) == "table" and d.daily.day == progress.today() and d.daily.done
  add({
    { "  " },
    { "d", "WovKey" },
    { daily_done and " daily quest ✓   " or " daily quest   ", daily_done and "WovGood" or "WovMuted" },
    { "a", "WovKey" },
    { " arena   ", "WovMuted" },
    { "L", "WovKey" },
    { " quest log   ", "WovMuted" },
    { "E", "WovKey" },
    { require("wov.endgame").unlocked() and " endgame" or " endgame (locked)", "WovMuted" },
  })
  local rule = { { "  " .. string.rep("─", WIDTH - 4), "WovMuted" } }
  add(rule)

  for i, z in ipairs(zones) do
    local status, sgroup = zone_status(z)
    local unlocked = world.zone_unlocked(z)
    local got, max = world.stars_of(world.zone_ids(z))
    local here = i == sel
    add({
      { here and " ▸ " or "   ", "WovStar" },
      { string.format("%2d  ", z.num), "WovMuted" },
      { util.pad(z.name, 22), unlocked and (here and "WovTitle" or "WovZone") or "WovLocked" },
      { util.pad(unlocked and string.format("★ %d/%d", got, max) or "", 12), "WovStar" },
      { util.pad(unlocked and fit(z.skills, 21) or "", 22), "WovMuted" },
      { status, sgroup },
    })
  end
  add(rule)

  local z = zones[sel]
  local keys_line
  if z then
    add({ { "  " .. z.name, "WovTitle" } })
    para("", z.tagline, "WovMuted")
    add("")
    if world.zone_unlocked(z) then
      para("Story", z.story or "")
      para("You learn", z.learn or z.skills)
      add("")
      local stops = trail_chunks(z, world.boss_open(z) and "boss" or (world.next_quest(z) or 1))
      for _, l in ipairs(trail_lines({ "  Trail      ", "WovMuted" }, stops, WIDTH - 4)) do
        add(l)
      end
      add("")
      local nq = world.next_quest(z)
      local who = z.giver and z.giver.name or "the quest giver"
      local enter = nq and ("talk to " .. who) or (world.boss_beaten(z) and "fight the boss again" or "face the boss")
      keys_line = {
        { "  ⏎", "WovKey" },
        { " " .. enter .. "   ", "WovMuted" },
        { "1-" .. #z.quests, "WovKey" },
        { " replay quest   ", "WovMuted" },
        { "b", "WovKey" },
        { " boss   ", "WovMuted" },
        { world.boss_beaten(z) and z.side and "s" or "", "WovKey" },
        { world.boss_beaten(z) and z.side and " side quest   " or "", "WovMuted" },
        { "q", "WovKey" },
        { " close", "WovMuted" },
      }
    else
      local prev_zone = content.get(content.order[z.num - 1])
      para("Locked", string.format("Defeat %s in %s to open the way.", prev_zone.boss.name, prev_zone.name), "WovLocked")
      para("You learn", z.learn or z.skills, "WovLocked")
      add("")
      keys_line = { { "  q", "WovKey" }, { " close", "WovMuted" } }
    end
  end
  for _ = 1, pad or 0 do
    add("")
  end
  if keys_line then
    add(keys_line)
  end
  add("")
  return lines
end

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
    local lines = build(zones, selected)
    return #lines < tallest and build(zones, selected, tallest - #lines) or lines
  end, {
    title = "⚔ World of Vim",
    fixed_width = WIDTH,
    zindex = 50,
    backdrop = true,
    keys = keys,
  })
end

return M
