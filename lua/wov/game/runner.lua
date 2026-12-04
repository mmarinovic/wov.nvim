-- One challenge being played: buffer setup, targets, success checks, HUD.

local buffer = require("wov.game.buffer")
local diff = require("wov.game.diff")
local float = require("wov.ui.float")
local glossary = require("wov.glossary")
local keys = require("wov.game.keys")
local util = require("wov.util")

local M = {}

local ns = vim.api.nvim_create_namespace("wov_game")
local ns_scene = vim.api.nvim_create_namespace("wov_scene")

local scenery = {
  forest = { glyphs = { "♣", "♣", "♠", "♣", "♠" }, density = 0.16, group = "WovTree" },
}

local mouse_keys = {
  "<LeftMouse>", "<2-LeftMouse>", "<3-LeftMouse>", "<LeftDrag>", "<LeftRelease>",
  "<RightMouse>", "<MiddleMouse>", "<ScrollWheelUp>", "<ScrollWheelDown>",
  "<ScrollWheelLeft>", "<ScrollWheelRight>",
}

local function esc(s)
  return (tostring(s):gsub("%%", "%%%%"))
end

local function fmt_clock(t, limit)
  return limit and (util.fmt_time(math.max(0, limit - t)) .. " left") or util.fmt_time(t)
end

---@class wov.Game
---@field ch wov.Challenge
---@field ctx table
---@field targets integer[][]
---@field ti integer index of the current move target
---@field buf integer
---@field win integer
---@field tbuf? integer
---@field twin? integer
---@field counter? wov.Counter
---@field t0? number
---@field done boolean
local Game = {}
Game.__index = Game

---@param ch wov.Challenge
---@param ctx? { title?: string, progress?: string, goal?: string, forbid?: string[], glyph?: string }
function M.new(ch, ctx)
  local self = setmetatable({ ch = ch, ctx = ctx or {}, ti = 1, done = false, flash_msg = nil }, Game)
  if ch.kind == "move" then
    local t = ch.target
    if type(t) == "string" then
      self.targets = { t }
    else
      self.targets = vim.deepcopy((type(t[1]) == "table" or type(t[1]) == "string") and t or { t })
    end
  end
  return self
end

function Game:forbidden()
  return util.concat(self.ctx.forbid or {}, self.ch.forbid or {})
end

--- The zone's keys minus the ones this challenge blocks, so the panel never
--- suggests a key that would only flash "not allowed". A key is blocked when
--- it, or its first key after any count (d in dw), is forbidden.
---@return string[]
function Game:allowed_skills()
  local blocked = {}
  for _, k in ipairs(self:forbidden()) do
    blocked[k] = true
  end
  local out = {}
  for _, key in ipairs(glossary.split(self.ctx.skills or "")) do
    local first = util.tokenize((key:gsub("^%d+", "")))[1]
    if not (blocked[key] or blocked[first]) then
      out[#out + 1] = key
    end
  end
  return out
end

--- Put the challenge into window `win` (and a target split for edits).
function Game:mount(win)
  local ch = self.ch
  self.win = win
  self.buf = buffer.create(ch.start, ch.ft, { modifiable = ch.kind == "edit" })
  vim.api.nvim_win_set_buf(win, self.buf)
  buffer.setup_win(win)
  buffer.apply_globals()
  if ch.scrolloff then
    vim.wo[win].scrolloff = ch.scrolloff
  end

  for _, lhs in ipairs(mouse_keys) do
    vim.keymap.set({ "n", "x", "o", "i" }, lhs, "<Nop>", { buffer = self.buf })
  end
  for _, lhs in ipairs(self:forbidden()) do
    local modes = lhs:sub(1, 1) == "<" and { "n", "x", "o", "i" } or { "n", "x", "o" }
    vim.keymap.set(modes, lhs, function()
      self:flash((self.ctx.forbid_notes or {})[lhs] or (lhs .. " is not allowed here"))
    end, { buffer = self.buf, nowait = true })
  end

  -- Keys blocked in normal mode only: the visual-mode quests block d, c, y
  -- and friends so you select first, while v...d still works.
  for _, lhs in ipairs(ch.forbid_normal or {}) do
    vim.keymap.set("n", lhs, function()
      self:flash((self.ctx.forbid_notes or {})[lhs] or (lhs .. " is blocked here: select with v or V first"))
    end, { buffer = self.buf, nowait = true })
  end

  if ch.kind == "edit" then
    self.tbuf = buffer.create(ch.target, ch.ft, { modifiable = false })
    vim.api.nvim_set_current_win(win)
    vim.cmd("rightbelow vsplit")
    self.twin = vim.api.nvim_get_current_win()
    vim.api.nvim_win_set_buf(self.twin, self.tbuf)
    buffer.setup_win(self.twin, { relativenumber = false })
    vim.wo[self.twin].winbar = "%#WovHudTitle# ◎ target%#WovHudMuted#  (read-only, make yours match)"
    vim.api.nvim_set_current_win(win)
  end

  vim.api.nvim_win_set_cursor(win, { ch.cursor[1], ch.cursor[2] })
  if ch.topline then
    vim.api.nvim_win_call(win, function()
      vim.fn.winrestview({ topline = ch.topline, lnum = ch.cursor[1], col = ch.cursor[2] })
    end)
  end
  self.max_line_width = 0
  for _, l in ipairs(ch.start) do
    self.max_line_width = math.max(self.max_line_width, util.width(l))
  end
  self:resolve_targets()
  self:scenery()
  self:render()
  return self
end

--- Targets given as a motion string ("H", "L", "M") depend on the window
--- size: find them by running the motion from the start position.
function Game:resolve_targets()
  if self.ch.kind ~= "move" then
    return
  end
  for i, t in ipairs(self.targets) do
    if type(t) == "string" then
      vim.api.nvim_win_call(self.win, function()
        local view = vim.fn.winsaveview()
        vim.api.nvim_feedkeys(util.termcodes(t), "x", false)
        local pos = vim.api.nvim_win_get_cursor(0)
        vim.fn.winrestview(view)
        self.targets[i] = { pos[1], pos[2] }
      end)
    end
  end
end

--- Decorative overlays (trees on a forest grid). Purely visual: the buffer
--- text is unchanged, so motions and tests are unaffected.
function Game:scenery()
  local sc = scenery[self.ctx.scenery or ""]
  if not sc or self.ch.kind ~= "move" then
    return
  end
  local rand = util.rng(util.seed_of(self.ch.id .. "scene"))
  local keep = { [self.ch.cursor[1] .. ":" .. self.ch.cursor[2]] = true }
  for _, t in ipairs(self.targets) do
    keep[t[1] .. ":" .. t[2]] = true
  end
  -- On a page of code, trees only grow in the indentation, so no code is hidden.
  local code = self.ch.ft ~= "text"
  for r, line in ipairs(self.ch.start) do
    if not code then
      vim.api.nvim_buf_set_extmark(self.buf, ns_scene, r - 1, 0, { end_col = #line, hl_group = "WovGround", priority = 50 })
    end
    local indent = #line:match("^ *")
    for _, b in ipairs(vim.str_utf_pos(line)) do
      local col = b - 1
      local ok = not code or (col < indent - 1 and col % 2 == 0)
      if ok and not keep[r .. ":" .. col] and rand() < (code and sc.density * 0.6 or sc.density) then
        vim.api.nvim_buf_set_extmark(self.buf, ns_scene, r - 1, col, {
          virt_text = { { sc.glyphs[rand(1, #sc.glyphs)], sc.group } },
          virt_text_pos = "overlay",
          priority = 100,
        })
      end
    end
  end
end

function Game:render()
  if self.ch.kind ~= "move" then
    self.hunks = diff.render(self.buf, self.tbuf)
    return
  end
  vim.api.nvim_buf_clear_namespace(self.buf, ns, 0, -1)
  for i = self.ti, #self.targets do
    local t = self.targets[i]
    local line = vim.api.nvim_buf_get_lines(self.buf, t[1] - 1, t[1], false)[1] or ""
    local cur = i == self.ti
    local prio = cur and 300 or 250
    local group = cur and "WovTarget" or "WovTargetNext"
    local glyph = self.ctx.glyph and (cur and self.ctx.glyph or (self.ctx.glyph_next or "○"))
    local len = #(line:sub(t[2] + 1):match("^[%z\1-\127\194-\244][\128-\191]*") or "")
    if glyph and self.ch.mark == "highlight" then
      -- Code pages: light up the character itself and hang the lantern at EOL.
      vim.api.nvim_buf_set_extmark(self.buf, ns, t[1] - 1, t[2], {
        end_col = t[2] + math.max(len, 1),
        hl_group = group,
        priority = prio,
      })
      vim.api.nvim_buf_set_extmark(self.buf, ns, t[1] - 1, 0, {
        virt_text = { { "  " .. glyph, cur and "WovLantern" or "WovLanternNext" } },
        virt_text_pos = "eol",
        priority = prio,
      })
    elseif glyph then
      vim.api.nvim_buf_set_extmark(self.buf, ns, t[1] - 1, t[2], {
        virt_text = { { glyph, group } },
        virt_text_pos = "overlay",
        priority = prio,
      })
    elseif len == 0 then
      vim.api.nvim_buf_set_extmark(self.buf, ns, t[1] - 1, t[2], {
        virt_text = { { "◂", group } },
        virt_text_pos = "overlay",
      })
    else
      vim.api.nvim_buf_set_extmark(self.buf, ns, t[1] - 1, t[2], {
        end_col = t[2] + len,
        hl_group = group,
        priority = prio,
      })
    end
    -- Name the goal at the end of its line, so it can't be confused with the
    -- cursor (code pages already hang a lantern there).
    if cur and not (glyph and self.ch.mark == "highlight") then
      vim.api.nvim_buf_set_extmark(self.buf, ns, t[1] - 1, 0, {
        virt_text = { { "  ◂ goal", "WovGoalLabel" } },
        virt_text_pos = "eol",
        priority = prio,
      })
    end
  end
end

function Game:buffer_matches()
  local a = vim.api.nvim_buf_get_lines(self.buf, 0, -1, false)
  local b = self.ch.target
  if #a ~= #b then
    return false
  end
  for i = 1, #a do
    if a[i] ~= b[i] then
      return false
    end
  end
  return true
end

--- Check progress. Returns true when the challenge is complete.
--- For moves, collects the current target when the cursor is on it.
function Game:check()
  if self.done then
    return true
  end
  local mode = vim.api.nvim_get_mode().mode
  if self.ch.kind == "move" then
    if mode ~= "n" or vim.api.nvim_get_current_win() ~= self.win then
      return false
    end
    local pos = vim.api.nvim_win_get_cursor(self.win)
    local t = self.targets[self.ti]
    if pos[1] == t[1] and pos[2] == t[2] then
      self.ti = self.ti + 1
      self:render()
    end
    return self.ti > #self.targets
  else
    self:render()
    return self:buffer_matches() and mode == "n"
  end
end

function Game:elapsed()
  if not self.t0 then
    return 0
  end
  return (self.t_end or util.now()) - self.t0
end

function Game:flash(msg)
  self.flash_msg = msg
  self.flash_until = util.now() + 1.6 + #msg / 25
  self:hud()
end

function Game:hud()
  if not (self.win and vim.api.nvim_win_is_valid(self.win)) then
    return
  end
  local ch, ctx = self.ch, self.ctx
  local n = self.counter and self.counter.count or 0
  local over = n > ch.par
  local t = self:elapsed()
  local tl = ch.time_limit
  local parts = {
    "%#WovHudMuted# keys ",
    (over and "%#WovHudOver#" or "%#WovHudKeys#") .. n,
    "%#WovHudMuted#/" .. ch.par,
    "%#WovHudMuted#  ⏱ ",
    ((tl and t > tl * 0.75) and "%#WovHudOver#" or "%#WovHudMuted#") .. fmt_clock(t, tl),
  }
  if self.ch.kind == "move" and #self.targets > 1 then
    parts[#parts + 1] = "%#WovHudMuted#  ◆ " .. (self.ti - 1) .. "/" .. #self.targets
  end
  -- Point the way when the current target is scrolled out of view.
  local tg = self.ch.kind == "move" and self.targets[self.ti]
  if type(tg) == "table" then
    local top, bot = vim.fn.line("w0", self.win), vim.fn.line("w$", self.win)
    if tg[1] < top then
      parts[#parts + 1] = "%#WovHudOver#  ▲ " .. (top - tg[1]) .. " above view"
    elseif tg[1] > bot then
      parts[#parts + 1] = "%#WovHudOver#  ▼ " .. (tg[1] - bot) .. " below view"
    end
  end
  parts[#parts + 1] = "%#WovHudTitle#  ⚔ " .. esc(ctx.title or ch.id)
  if ctx.progress then
    parts[#parts + 1] = "%#WovHudMuted# " .. esc(ctx.progress)
  end
  local msg
  if self.flash_msg and util.now() < (self.flash_until or 0) then
    msg = "%#WovFlash#  " .. esc(self.flash_msg)
  elseif ch.kind == "edit" and self.tbuf and self:buffer_matches() and vim.api.nvim_get_mode().mode ~= "n" then
    msg = "%#WovGood#  ✓ matches. <Esc> to finish"
  else
    msg = "%#WovHudMuted#  " .. esc(ch.goal or ctx.goal or "")
  end
  -- Truncate from here on narrow windows, keep the counters visible.
  parts[#parts + 1] = "%<" .. msg
  vim.wo[self.win].winbar = table.concat(parts)
  self:panel()
end

local ns_panel = vim.api.nvim_create_namespace("wov_panel")

--- Quest panel in the top-right corner of a move challenge: what to do, how
--- far along you are, keys against par. The winbar says the same in one line;
--- this is the version you can read at a glance.
function Game:panel()
  if not (self.win and vim.api.nvim_win_is_valid(self.win)) then
    return
  end
  local ch, ctx = self.ch, self.ctx
  local move = ch.kind == "move"
  local width = vim.api.nvim_win_get_width(self.win)
  local height = vim.api.nvim_win_get_height(self.win)
  local inner = 34
  -- Moves: top right, only where it can't cover the page (the number column
  -- is about 6 wide). Edits sit beside the target split, so the panel goes
  -- under the text instead, where short edit buffers leave room.
  if move and width < (self.max_line_width or 0) + 6 + inner + 4 or not move and width < inner + 2 then
    self:close_panel()
    return
  end
  local n = self.counter and self.counter.count or 0
  local quest = (ctx.title or ch.id):match("· (.+)$") or ctx.title or ch.id
  local lines = {}
  local function add(l)
    lines[#lines + 1] = l
  end
  local function para(text, group)
    for _, l in ipairs(util.wrap(text, inner - 1)) do
      add({ { " " .. l, group } })
    end
  end

  add({ { " ⚑ ", "WovHudTitle" }, { quest, "WovHudTitle" } })
  if ctx.progress then
    add({ { "   challenge " .. ctx.progress:gsub("/", " of "), "WovMuted" } })
  end
  add("")
  para(ch.goal or ctx.goal or "Reach the highlighted spot")
  if ch.hint then
    add("")
    para("Tip: " .. ch.hint, "WovKey")
  end
  add("")
  if move then
    local got, total = math.min(self.ti - 1, #self.targets), #self.targets
    local glyph, nextg = ctx.glyph or "◆", ctx.glyph_next or "◇"
    local row = {}
    for i = 1, total do
      row[#row + 1] = i <= got and "✓" or (i == got + 1 and glyph or nextg)
    end
    add({ { " lanterns ", "WovMuted" }, { table.concat(row, " "), "WovLantern" }, { "   " .. got .. " of " .. total, "WovHudKeys" } })
  end
  local over = n > ch.par
  add({ { " keys     ", "WovMuted" }, { tostring(n), over and "WovHudOver" or "WovHudKeys" }, { " / par " .. ch.par, "WovMuted" } })
  add({ { " time     ", "WovMuted" }, { fmt_clock(self:elapsed(), ch.time_limit), "WovMuted" } })
  -- One row per key with what it does, when the window is tall enough for it.
  local skills = self:allowed_skills()
  -- Room left for the panel: the whole window for moves, below the text for edits.
  local room = move and height or height - vim.api.nvim_buf_line_count(self.buf) - 1
  if #skills > 0 and #lines + #skills + 8 <= room then
    add("")
    add({ { " keys you can use", "WovMuted" } })
    for _, key in ipairs(skills) do
      local desc = glossary.describe(key) or ""
      add({ { "  " .. util.pad(key, 8), "WovKey" }, { desc, "WovMuted" } })
    end
    add("")
  elseif #skills > 0 then
    for i, l in ipairs(util.wrap(table.concat(skills, " "), inner - 11)) do
      add({ { i == 1 and " use      " or "          ", "WovMuted" }, { l, "WovKey" } })
    end
  end
  if move then
    add({ { " you      ", "WovMuted" }, { " ", "WovCursor" }, { "   goal ", "WovMuted" }, { " ", "WovTarget" } })
  else
    add({ { " done     ", "WovMuted" }, { "<Esc>", "WovKey" }, { " when it matches", "WovMuted" } })
  end
  add({ { " map      ", "WovMuted" }, { ":WoV", "WovKey" }, { "  (ends quest)", "WovMuted" } })
  if self.flash_msg and util.now() < (self.flash_until or 0) then
    add("")
    para(self.flash_msg, "WovFlash")
  end

  if not (self.pbuf and vim.api.nvim_buf_is_valid(self.pbuf)) then
    self.pbuf = vim.api.nvim_create_buf(false, true)
    vim.bo[self.pbuf].bufhidden = "wipe"
  end
  if not move and #lines + 2 > room then
    self:close_panel()
    return
  end
  float.render(self.pbuf, lines, ns_panel)
  local cfg = {
    relative = "win",
    win = self.win,
    anchor = move and "NE" or "SW",
    row = move and 0 or height,
    col = move and width - 1 or 0,
    width = inner,
    height = #lines,
  }
  if self.pwin and vim.api.nvim_win_is_valid(self.pwin) then
    vim.api.nvim_win_set_config(self.pwin, cfg)
  else
    cfg.style = "minimal"
    cfg.border = "rounded"
    cfg.focusable = false
    cfg.zindex = 45
    cfg.noautocmd = true
    self.pwin = vim.api.nvim_open_win(self.pbuf, false, cfg)
    vim.wo[self.pwin].winhighlight = "NormalFloat:NormalFloat,FloatBorder:WovBorder"
  end
end

function Game:close_panel()
  if self.pwin and vim.api.nvim_win_is_valid(self.pwin) then
    pcall(vim.api.nvim_win_close, self.pwin, true)
  end
  self.pwin = nil
end

--- Start the live game: count keys, watch for success, run the clock.
---@param on_done fun(result: table)
function Game:start(on_done)
  self.on_done = on_done
  self.counter = keys.start(self.buf, function()
    if not self.t0 then
      self.t0 = util.now()
    end
    vim.schedule(function()
      self:hud()
    end)
  end)
  local group = vim.api.nvim_create_augroup("wov_game", { clear = true })
  self.group = group
  local events = self.ch.kind == "move" and { "CursorMoved" }
    or { "TextChanged", "TextChangedI", "TextChangedP", "InsertLeave", "ModeChanged" }
  vim.api.nvim_create_autocmd(events, {
    group = group,
    buffer = self.buf,
    callback = function()
      if self:check() then
        self:finish(true)
      else
        self:hud()
      end
    end,
  })
  if self.ch.kind == "move" then
    vim.api.nvim_create_autocmd("ModeChanged", {
      group = group,
      buffer = self.buf,
      callback = function()
        if self:check() then
          self:finish(true)
        end
      end,
    })
  end
  self.timer = vim.uv.new_timer()
  self.timer:start(
    200,
    200,
    vim.schedule_wrap(function()
      if self.done then
        return
      end
      if self.ch.time_limit and self:elapsed() > self.ch.time_limit then
        self:finish(false, "Out of time")
        return
      end
      self:hud()
    end)
  )
  self:hud()
end

function Game:result(success, reason)
  return {
    id = self.ch.id,
    success = success,
    reason = reason,
    keys = self.counter and self.counter.count or 0,
    log = self.counter and vim.deepcopy(self.counter.log) or {},
    time = self:elapsed(),
    par = self.ch.par,
  }
end

function Game:finish(success, reason)
  if self.done then
    return
  end
  self.done = true
  self.t_end = util.now()
  local res = self:result(success, reason)
  self:stop()
  self:hud()
  if vim.api.nvim_get_mode().mode ~= "n" then
    vim.cmd("stopinsert")
    vim.api.nvim_feedkeys(util.termcodes("<Esc>"), "n", false)
  end
  vim.schedule(function()
    if self.on_done then
      self.on_done(res)
    end
  end)
end

function Game:stop()
  keys.stop()
  if self.timer then
    self.timer:stop()
    self.timer:close()
    self.timer = nil
  end
  if self.group then
    pcall(vim.api.nvim_del_augroup_by_id, self.group)
    self.group = nil
  end
end

--- Remove buffers and the target split.
function Game:destroy()
  self.done = true
  self:stop()
  self:close_panel()
  if self.twin and vim.api.nvim_win_is_valid(self.twin) then
    pcall(vim.api.nvim_win_close, self.twin, true)
  end
  if self.win and vim.api.nvim_win_is_valid(self.win) and vim.api.nvim_win_get_buf(self.win) == self.buf then
    local placeholder = vim.api.nvim_create_buf(false, true)
    vim.bo[placeholder].bufhidden = "wipe"
    vim.api.nvim_win_set_buf(self.win, placeholder)
  end
  for _, b in ipairs({ self.tbuf, self.buf }) do
    if b and vim.api.nvim_buf_is_valid(b) then
      pcall(vim.api.nvim_buf_delete, b, { force = true })
    end
  end
  buffer.restore_globals()
end

M.Game = Game
return M
