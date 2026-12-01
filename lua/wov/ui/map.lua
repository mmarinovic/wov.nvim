-- The world map: zones with locks and stars, level and XP bar, and details
-- of the selected zone (story, what you learn, the trail).

local content = require("wov.content")
local dialog = require("wov.ui.dialog")
local hl = require("wov.hl")
local progress = require("wov.progress")
local util = require("wov.util")

--- Cut `s` to `w` cells, at a space where possible, with … when cut.
local function fit(s, w)
  if util.width(s) <= w then
    return s
  end
  local cut = vim.fn.strcharpart(s, 0, w - 1)
  cut = cut:match("^(.*%S)%s") or cut
  return cut .. "…"
end
local world = require("wov.world")
local xp = require("wov.xp")

local M = {}

local ns = vim.api.nvim_create_namespace("wov_map")
local WIDTH = 80

local selected = nil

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

--- Build the map lines. `pad` blank lines go above the key hints, so the
--- window keeps one height whichever zone is selected.
local function build(pad)
  local d = progress.get()
  local lines, marks = {}, {}
  local zone_rows = {}
  local function add(chunks)
    local s, col = {}, 0
    for _, c in ipairs(chunks) do
      s[#s + 1] = c[1]
      if c[2] then
        marks[#marks + 1] = { #lines, col, col + #c[1], c[2] }
      end
      col = col + #c[1]
    end
    lines[#lines + 1] = table.concat(s)
  end
  local function para(label, text, group)
    for i, l in ipairs(dialog.wrap(text, WIDTH - 15)) do
      add({ { i == 1 and util.pad("  " .. label, 13) or string.rep(" ", 13), "WovMuted" }, { l, group } })
    end
  end

  local lvl, into, span = xp.level(d.xp)
  local full, empty = xp.bar(into, span, 24)
  add({ { "" } })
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
    { "  ", nil },
    { "d", "WovKey" },
    { daily_done and " daily quest ✓   " or " daily quest   ", daily_done and "WovGood" or "WovMuted" },
    { "a", "WovKey" },
    { " arena   ", "WovMuted" },
    { "L", "WovKey" },
    { " quest log   ", "WovMuted" },
    { "E", "WovKey" },
    { require("wov.endgame").unlocked() and " endgame" or " endgame (locked)", "WovMuted" },
  })
  add({ { "  " .. string.rep("─", WIDTH - 4), "WovMuted" } })

  local zones = content.zones()
  for i, z in ipairs(zones) do
    local status, sgroup = zone_status(z)
    local unlocked = world.zone_unlocked(z)
    local got, max = world.stars_of(world.zone_ids(z))
    zone_rows[i] = #lines
    local sel = i == selected
    add({
      { sel and " ▸ " or "   ", "WovStar" },
      { string.format("%2d  ", z.num), "WovMuted" },
      { util.pad(z.name, 22), unlocked and (sel and "WovTitle" or "WovZone") or "WovLocked" },
      { util.pad(unlocked and string.format("★ %d/%d", got, max) or "", 12), "WovStar" },
      { util.pad(unlocked and fit(z.skills, 21) or "", 22), "WovMuted" },
      { status, sgroup },
    })
  end
  for _, p in ipairs(content.missing()) do
    add({ { "   " }, { string.format("%2d  ", p.num), "WovMuted" }, { util.pad(p.name, 22), "WovLocked" }, { "coming soon", "WovLocked" } })
  end
  add({ { "  " .. string.rep("─", WIDTH - 4), "WovMuted" } })

  local z = zones[selected]
  local keys_line
  if z then
    add({ { "  " .. z.name, "WovTitle" } })
    para("", z.tagline, "WovMuted")
    add({ { "" } })
    if world.zone_unlocked(z) then
      para("Story", z.story or "")
      para("You learn", z.learn or z.skills)
      add({ { "" } })
      local stops = dialog.trail(z, world.boss_open(z) and "boss" or (world.next_quest(z) or 1), function(qi)
        return world.quest_done(z, qi)
      end)
      for _, l in ipairs(dialog.trail_lines({ "  Trail      ", "WovMuted" }, stops, WIDTH - 4)) do
        add(l)
      end
      add({ { "" } })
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
      add({ { "" } })
      keys_line = { { "  q", "WovKey" }, { " close", "WovMuted" } }
    end
  end
  for _ = 1, pad or 0 do
    add({ { "" } })
  end
  if keys_line then
    add(keys_line)
  end
  add({ { "" } })
  return lines, marks
end

---@param play { quest: fun(zone: wov.Zone, qi: integer), boss: fun(zone: wov.Zone), log?: fun() }
function M.open(play)
  hl.ensure()
  local zones = content.zones()
  if not selected then
    selected = 1
    for i, z in ipairs(zones) do
      if world.zone_unlocked(z) then
        selected = i
      end
    end
  end

  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  vim.b[buf].completion = false
  local win

  -- The tallest zone sets the height for all of them.
  local function tallest()
    local keep, most = selected, 0
    for i = 1, #zones do
      selected = i
      most = math.max(most, #build())
    end
    selected = keep
    return most
  end

  local function render()
    local lines, marks = build()
    local most = tallest()
    if #lines < most then
      lines, marks = build(most - #lines)
    end
    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    for _, m in ipairs(marks) do
      vim.api.nvim_buf_set_extmark(buf, ns, m[1], m[2], { end_col = math.min(m[3], #lines[m[1] + 1]), hl_group = m[4] })
    end
    local height = math.min(#lines, vim.o.lines - 4)
    local cfg = {
      relative = "editor",
      width = WIDTH,
      height = height,
      row = math.max(0, math.floor((vim.o.lines - height) / 2) - 1),
      col = math.floor((vim.o.columns - WIDTH) / 2),
    }
    if win and vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_set_config(win, cfg)
    else
      cfg.style = "minimal"
      cfg.border = "rounded"
      cfg.title = " ⚔ World of Vim "
      cfg.title_pos = "center"
      cfg.zindex = 50
      win = vim.api.nvim_open_win(buf, true, cfg)
      require("wov.ui.backdrop").hold_for(win)
      vim.wo[win].wrap = false
      vim.wo[win].cursorline = false
      vim.wo[win].winhighlight = "NormalFloat:NormalFloat,FloatBorder:WovBorder"
    end
  end

  local function close()
    if win and vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_close(win, true)
    end
  end

  local function map(lhs, fn)
    vim.keymap.set("n", lhs, fn, { buffer = buf, nowait = true })
  end
  local function move(delta)
    return function()
      selected = math.max(1, math.min(#zones, selected + delta))
      render()
    end
  end
  map("j", move(1))
  map("k", move(-1))
  map("<Down>", move(1))
  map("<Up>", move(-1))
  map("gg", function()
    selected = 1
    render()
  end)
  map("G", function()
    selected = #zones
    render()
  end)
  local function with_zone(fn)
    return function()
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
  map(
    "<CR>",
    with_zone(function(z)
      local nq = world.next_quest(z)
      if nq then
        play.quest(z, nq)
      else
        play.boss(z)
      end
    end)
  )
  for qi = 1, 9 do
    map(
      tostring(qi),
      with_zone(function(z)
        if z.quests[qi] then
          play.quest(z, qi)
        end
      end)
    )
  end
  map(
    "b",
    with_zone(function(z)
      play.boss(z)
    end)
  )
  map(
    "s",
    with_zone(function(z)
      play.side(z)
    end)
  )
  if play.arena then
    map("a", function()
      close()
      vim.schedule(play.arena)
    end)
  end
  if play.daily then
    map("d", function()
      close()
      vim.schedule(play.daily)
    end)
  end
  if play.endgame then
    map("E", function()
      close()
      vim.schedule(play.endgame)
    end)
  end
  if play.log then
    map("L", function()
      close()
      vim.schedule(play.log)
    end)
  end
  map("q", close)
  map("<Esc>", close)
  vim.api.nvim_create_autocmd("WinLeave", { buffer = buf, once = true, callback = vim.schedule_wrap(close) })
  render()
end

return M
