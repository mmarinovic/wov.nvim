-- The endgame: opens at level 30 with every boss beaten. Three kinds of quest:
-- Expeditions (habits tracked in your real editor), the Forge (changes to
-- your own config, checked by asking Neovim) and Raids (long timed edits).

local content = require("wov.content")
local float = require("wov.ui.float")
local progress = require("wov.progression.progress")
local util = require("wov.util")
local xp = require("wov.progression.xp")

local M = {}

M.LEVEL = 30

M.giver = {
  name = "Warden Ysolde",
  portrait = {
    "    _|_    ",
    "   (o o)   ",
    "  /|-+-|\\  ",
    "   |___|   ",
    "   /   \\   ",
  },
}

--- What's still needed to open the endgame. Empty when it's open.
---@return string[]
function M.missing()
  local d = progress.get()
  local out = {}
  local lvl = xp.level(d.xp)
  if lvl < M.LEVEL then
    out[#out + 1] = string.format("Reach level %d (you are level %d).", M.LEVEL, lvl)
  end
  local beaten, total = 0, #content.order
  for _, id in ipairs(content.order) do
    if d.bosses[id] then
      beaten = beaten + 1
    end
  end
  if beaten < total then
    out[#out + 1] = string.format("Defeat every zone's boss (%d of %d).", beaten, total)
  end
  return out
end

function M.unlocked()
  return #M.missing() == 0
end

--- Add XP. Returns a short note for level-ups ("", or " · Level 42!").
function M.award(amount)
  local d = progress.get()
  local before = xp.level(d.xp)
  d.xp = d.xp + amount
  local after = xp.level(d.xp)
  return after > before and string.format(" · Level %d!", after) or ""
end

--- Start tracking on startup when there's something to track.
function M.setup()
  local e = require("wov.endgame.expeditions")
  if #e.active() > 0 then
    e.start()
  end
end

---------------------------------------------------------------------------
-- Quest windows
---------------------------------------------------------------------------

local function bar(n, goal, width)
  local full, empty = xp.bar(n, goal, width)
  return { { full, "WovXpFull" }, { empty, "WovMuted" }, { string.format("  %d / %d", n, goal), "WovTitle" } }
end

local function show_expedition(e, back)
  local ex = require("wov.endgame.expeditions")
  local st = ex.state(e.id)
  local status = st and (st.done and { { "✓ complete", "WovGood" } } or bar(st.count or 0, e.goal, 20)) or nil
  require("wov.ui.dialog").show({
    giver = M.giver,
    pages = { e.text },
    offer = {
      title = e.name,
      subtitle = "Endgame · expedition",
      teach = { keys = e.keys, hands = e.tip, job = e.objective .. " Tracked while you work in your own files." },
      reward = e.xp .. " xp",
      status = status,
      accept_label = st and not st.done and "Keep going" or (st and "Back" or "Accept"),
      decline_label = st and not st.done and "Abandon" or "Decline",
    },
    on_accept = function()
      if not st then
        ex.accept(e.id)
        vim.notify("WoV: expedition accepted: " .. e.name .. ". Close the game and work as usual; it's tracked.")
      end
      back()
    end,
    on_decline = function()
      if st and not st.done then
        ex.abandon(e.id)
      end
      back()
    end,
  })
end

local function show_forge(q, back)
  local forge = require("wov.endgame.forge")
  local done = forge.done(q.id)
  require("wov.ui.dialog").show({
    giver = M.giver,
    pages = { q.text },
    offer = {
      title = q.name,
      subtitle = "Endgame · the Forge",
      teach = { keys = {}, hands = q.tip, job = q.objective },
      code = q.code,
      reward = q.xp .. " xp",
      status = done and { { "✓ forged", "WovGood" } } or nil,
      accept_label = done and "Back" or (q.check and "Check now" or "I did it"),
      decline_label = "Back",
    },
    extra = {
      {
        key = "y",
        label = "Copy code",
        fn = function(close)
          local text = table.concat(q.code, "\n")
          vim.fn.setreg('"', text)
          pcall(vim.fn.setreg, "+", text)
          vim.notify("WoV: code copied")
          close()
          vim.schedule(back)
        end,
      },
    },
    on_accept = function()
      if not done then
        local ok, msg = forge.try(q.id)
        vim.notify("WoV: " .. msg, ok and vim.log.levels.INFO or vim.log.levels.WARN)
      end
      back()
    end,
    on_decline = back,
  })
end

local function play_raid(r, back)
  require("wov.ui.dialog").show({
    giver = M.giver,
    pages = { r.text },
    offer = {
      title = "⚔ " .. r.name,
      subtitle = "Endgame · raid",
      teach = { keys = r.keys, hands = r.tip, job = r.objective },
      reward = "Boss-sized XP · beat par for the stars",
      accept_label = "Enter the raid",
    },
    on_accept = function()
      local world = require("wov.progression.world")
      require("wov.session").start({
        {
          challenge = r.challenge,
          ctx = { title = "Raid · " .. r.name, goal = "Make yours match the target" },
          quest = "raid",
          raid = true,
          zone_num = #content.order + 1,
        },
      }, { title = "Raid · " .. r.name, on_result = world.on_result, on_exit = back })
    end,
    on_decline = back,
  })
end

---------------------------------------------------------------------------
-- Menu
---------------------------------------------------------------------------

--- Rows of the endgame menu: headings and selectable entries.
function M.rows()
  local ex = require("wov.endgame.expeditions")
  local forge = require("wov.endgame.forge")
  local cs = progress.get().challenges
  local rows = { { heading = "Expeditions", note = "habits, tracked in your own files" } }
  for _, e in ipairs(ex.list) do
    local st = ex.state(e.id)
    local status = not st and { "", "WovMuted" }
      or st.done and { "✓ done", "WovGood" }
      or { string.format("%d / %d", st.count or 0, e.goal), "WovStar" }
    rows[#rows + 1] = { kind = "expedition", item = e, name = e.name, status = status, xp = e.xp }
  end
  rows[#rows + 1] = { heading = "The Forge", note = "build your own Neovim" }
  for _, q in ipairs(forge.list) do
    rows[#rows + 1] = {
      kind = "forge",
      item = q,
      name = q.name,
      status = forge.done(q.id) and { "✓ forged", "WovGood" } or { "", "WovMuted" },
      xp = q.xp,
    }
  end
  rows[#rows + 1] = { heading = "Raids", note = "long timed edits on whole files" }
  for _, r in ipairs(require("wov.endgame.raids").list) do
    local c = cs[r.challenge.id]
    local status = c
        and (c.wins or 0) > 0
        and { string.rep("★", c.stars or 1) .. "  best " .. (c.best_keys or "?") .. " keys", "WovStar" }
      or { "par " .. r.challenge.par, "WovMuted" }
    rows[#rows + 1] = { kind = "raid", item = r, name = r.name, status = status }
  end
  return rows
end

local function close_and(fn)
  return function(close)
    close()
    vim.schedule(fn)
  end
end

local function open_locked(on_back)
  local lines = {
    "",
    { { "  ⚔ The Endgame", "WovTitle" } },
    "",
    { { "  Beyond the last zone, real work waits: expeditions in your own", "WovMuted" } },
    { { "  files, a forge for your config, and raids on whole files.", "WovMuted" } },
    "",
    { { "  To open it:", "WovMuted" } },
  }
  for _, m in ipairs(M.missing()) do
    lines[#lines + 1] = { { "   ○ ", "WovLocked" }, { m } }
  end
  vim.list_extend(lines, { "", { { "  q", "WovKey" }, { " back", "WovMuted" } }, "" })
  local back = close_and(on_back)
  float.open(lines, {
    title = "Endgame",
    width = 66,
    backdrop = true,
    keys = { q = back, ["<Esc>"] = back },
  })
end

--- Open the endgame menu (or what's still needed to open it).
---@param on_back fun() where q goes
---@param force? boolean open even when locked (tests)
function M.open(on_back, force)
  on_back = on_back or function() end
  if not force and not M.unlocked() then
    return open_locked(on_back)
  end
  local rows = M.rows()
  local selectable = {}
  for i, r in ipairs(rows) do
    if not r.heading then
      selectable[#selectable + 1] = i
    end
  end
  local sel = 1

  local function render_lines()
    local lines = {}
    local function add(l)
      lines[#lines + 1] = l
    end
    local lvl, into, span = xp.level(progress.get().xp)
    local full, empty = xp.bar(into, span, 20)
    add("")
    add({
      { "  Lv " .. lvl .. "  ", "WovTitle" },
      { full, "WovXpFull" },
      { empty, "WovMuted" },
      { span > 0 and string.format("  %d/%d xp", into, span) or "  max level", "WovMuted" },
    })
    local cursor_line = 1
    for i, r in ipairs(rows) do
      if r.heading then
        add("")
        add({ { "  " .. r.heading, "WovZone" }, { "   " .. r.note, "WovMuted" } })
      else
        local here = selectable[sel] == i
        if here then
          cursor_line = #lines + 1
        end
        add({
          { here and "  ▸ " or "    ", "WovStar" },
          { util.pad(r.name, 28), here and "WovTitle" or nil },
          { util.pad(r.xp and (r.xp .. " xp") or "", 10), "WovMuted" },
          r.status,
        })
      end
    end
    add("")
    add({
      { "  j/k", "WovKey" },
      { " choose   ", "WovMuted" },
      { "⏎", "WovKey" },
      { " open   ", "WovMuted" },
      { "q", "WovKey" },
      { " back", "WovMuted" },
    })
    add("")
    return lines, cursor_line
  end

  local function reopen()
    M.open(on_back, force)
  end
  local function move(d)
    return function(_, redraw)
      sel = math.max(1, math.min(#selectable, sel + d))
      redraw()
    end
  end
  local back = close_and(on_back)
  local openers = { expedition = show_expedition, forge = show_forge, raid = play_raid }
  float.open(render_lines, {
    title = "⚔ Endgame",
    fixed_width = 66,
    zindex = 50,
    backdrop = true,
    keys = {
      j = move(1),
      k = move(-1),
      ["<Down>"] = move(1),
      ["<Up>"] = move(-1),
      ["<CR>"] = function(close)
        local r = rows[selectable[sel]]
        close()
        vim.schedule(function()
          openers[r.kind](r.item, reopen)
        end)
      end,
      q = back,
      ["<Esc>"] = back,
    },
  })
end

return M
