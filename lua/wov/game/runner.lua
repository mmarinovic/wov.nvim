-- One challenge being played: its buffers and windows, blocked keys, the
-- success check, the clock and the end. What it draws lives elsewhere:
-- game/marks.lua (targets, scenery), game/hud.lua (winbar), ui/panel.lua.

local buffer = require("wov.game.buffer")
local diff = require("wov.game.diff")
local glossary = require("wov.content.glossary")
local hud = require("wov.game.hud")
local keys = require("wov.game.keys")
local marks = require("wov.game.marks")
local panel = require("wov.ui.panel")
local util = require("wov.util")

local M = {}

local MOUSE_KEYS = {
  "<LeftMouse>",
  "<2-LeftMouse>",
  "<3-LeftMouse>",
  "<LeftDrag>",
  "<LeftRelease>",
  "<RightMouse>",
  "<MiddleMouse>",
  "<ScrollWheelUp>",
  "<ScrollWheelDown>",
  "<ScrollWheelLeft>",
  "<ScrollWheelRight>",
}

---@class wov.GameCtx
---@field title? string
---@field progress? string "2/6"
---@field goal? string
---@field forbid? string[]
---@field forbid_notes? table<string, string> friendlier messages per key
---@field glyph? string
---@field glyph_next? string
---@field scenery? string
---@field skills? string the zone's keys, "w b e  W B E"

---@class wov.Game
---@field ch wov.Challenge
---@field ctx wov.GameCtx
---@field targets (integer[]|string)[] move targets; strings are motions resolved at mount
---@field ti integer index of the current move target
---@field buf integer
---@field win integer
---@field tbuf? integer target buffer (edits)
---@field twin? integer target window (edits)
---@field max_line_width integer
---@field counter? wov.Counter
---@field t0? number
---@field t_end? number
---@field done boolean
---@field panel wov.Panel
local Game = {}
Game.__index = Game

---@param ch wov.Challenge
---@param ctx? wov.GameCtx
---@return wov.Game
function M.new(ch, ctx)
  local self = setmetatable({ ch = ch, ctx = ctx or {}, ti = 1, done = false, max_line_width = 0 }, Game)
  self.panel = panel.new()
  if ch.kind == "move" then
    local t = ch.target
    local many = type(t) == "table" and (type(t[1]) == "table" or type(t[1]) == "string")
    self.targets = type(t) == "string" and { t } or vim.deepcopy(many and t or { t })
  end
  return self
end

---@return string[]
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

--- Make `lhs` flash a message instead of acting.
---@param lhs string
---@param modes string|string[]
---@param message string shown unless the zone has a friendlier note for `lhs`
function Game:block(lhs, modes, message)
  vim.keymap.set(modes, lhs, function()
    self:flash((self.ctx.forbid_notes or {})[lhs] or message)
  end, { buffer = self.buf, nowait = true })
end

--- Put the challenge into window `win` (and a target split for edits).
---@param win integer
---@return wov.Game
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

  for _, lhs in ipairs(MOUSE_KEYS) do
    vim.keymap.set({ "n", "x", "o", "i" }, lhs, "<Nop>", { buffer = self.buf })
  end
  for _, lhs in ipairs(self:forbidden()) do
    local modes = lhs:sub(1, 1) == "<" and { "n", "x", "o", "i" } or { "n", "x", "o" }
    self:block(lhs, modes, lhs .. " is not allowed here")
  end
  -- Keys blocked in normal mode only: the visual-mode quests block d, c, y
  -- and friends so you select first, while v...d still works.
  for _, lhs in ipairs(ch.forbid_normal or {}) do
    self:block(lhs, "n", lhs .. " is blocked here: select with v or V first")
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
  for _, l in ipairs(ch.start) do
    self.max_line_width = math.max(self.max_line_width, util.width(l))
  end
  if ch.kind == "move" then
    marks.resolve(self)
    marks.scenery(self)
  end
  self:render()
  return self
end

--- Redraw what the buffer shows: targets for moves, the live diff for edits.
function Game:render()
  if self.ch.kind == "move" then
    marks.targets(self)
  else
    diff.render(self.buf, self.tbuf)
  end
end

function Game:buffer_matches()
  return vim.deep_equal(vim.api.nvim_buf_get_lines(self.buf, 0, -1, false), self.ch.target)
end

--- Check progress. Returns true when the challenge is complete.
--- For moves, collects the current target when the cursor is on it.
---@return boolean
function Game:check()
  if self.done then
    return true
  end
  local mode = vim.api.nvim_get_mode().mode
  if self.ch.kind ~= "move" then
    self:render()
    return mode == "n" and self:buffer_matches()
  end
  if self.ti > #self.targets then
    return true
  end
  if mode ~= "n" or vim.api.nvim_get_current_win() ~= self.win then
    return false
  end
  local pos, t = vim.api.nvim_win_get_cursor(self.win), self.targets[self.ti]
  if pos[1] == t[1] and pos[2] == t[2] then
    self.ti = self.ti + 1
    self:render()
  end
  return self.ti > #self.targets
end

---@return integer keys pressed so far
function Game:keys()
  return self.counter and self.counter.count or 0
end

---@return number seconds since the first key
function Game:elapsed()
  if not self.t0 then
    return 0
  end
  return (self.t_end or util.now()) - self.t0
end

--- Show `msg` in the winbar and panel for a moment.
function Game:flash(msg)
  self.flash_msg = msg
  self.flash_until = util.now() + 1.6 + #msg / 25
  self:hud()
end

---@return string? the flash message, while it is showing
function Game:flash_text()
  if self.flash_msg and util.now() < (self.flash_until or 0) then
    return self.flash_msg
  end
end

--- Refresh the winbar and the quest panel.
function Game:hud()
  if not (self.win and vim.api.nvim_win_is_valid(self.win)) then
    return
  end
  vim.wo[self.win].winbar = hud.winbar(self)
  self.panel:update(self)
end

--- Start the live game: count keys, watch for success, run the clock.
---@param on_done fun(result: table)
function Game:start(on_done)
  self.on_done = on_done
  self.counter = keys.start(self.buf, function()
    self.t0 = self.t0 or util.now()
    vim.schedule(function()
      self:hud()
    end)
  end)
  self.group = vim.api.nvim_create_augroup("wov_game", { clear = true })
  local function on_change()
    if self:check() then
      self:finish(true)
    else
      self:hud()
    end
  end
  -- Moves also check on ModeChanged: leaving visual mode on a target counts.
  local events = self.ch.kind == "move" and { "CursorMoved", "ModeChanged" }
    or { "TextChanged", "TextChangedI", "TextChangedP", "InsertLeave", "ModeChanged" }
  vim.api.nvim_create_autocmd(events, { group = self.group, buffer = self.buf, callback = on_change })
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
    keys = self:keys(),
    log = self.counter and vim.deepcopy(self.counter.log) or {},
    forbidden = self:forbidden(),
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

--- Stop counting, checking and ticking. Windows stay.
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

--- Remove buffers, the panel and the target split.
function Game:destroy()
  self.done = true
  self:stop()
  self.panel:close()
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
