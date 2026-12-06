-- Watch the par run: the challenge plays itself, one real keystroke at a
-- time, while a narrator panel explains each command as it happens. The keys
-- go through Neovim's own input (no mappings), so what you see is exactly
-- what those keys do.

local explain = require("wov.teach.explain")
local float = require("wov.ui.float")
local runner = require("wov.game.runner")
local util = require("wov.util")

local M = {}

M.KEY_MS = 240 -- between keys of one command
M.STEP_MS = 700 -- after a command, to let it sink in
M.WIDTH = 48 -- beside a move challenge's text
M.WIDE = 64 -- along the bottom of the editor
local ROWS = 7 -- steps shown at once

local ns = vim.api.nvim_create_namespace("wov_replay")

---@class wov.Replay
---@field game wov.Game
---@field steps wov.Step[]
---@field feed { keys: string, step: integer, last: boolean }[] what to type, in order
---@field at integer feeds done
---@field paused boolean
---@field stopped boolean
---@field buf? integer narrator buffer
---@field win? integer narrator window
---@field timer? uv.uv_timer_t
---@field width? integer narrator width, set by draw()
---@field on_done fun(finished: boolean, again?: boolean)
---@field again? boolean the player asked to watch again
local Replay = {}
Replay.__index = Replay

--- Keys to type, in groups fed one at a time. Each command goes in whole
--- (ci" as one group): fed key by key, Neovim would sit in operator-pending
--- between timer ticks, where plugin mappings on i and a (mini.ai and
--- friends) and pending-state edge cases break it. Text typed in insert mode
--- and on the command line goes key by key, which is safe and looks like
--- typing. The y/n answers to a :s///c prompt go in with the <CR> that opens
--- it: the prompt waits for keys and would not let a timer run in between.
---@param steps wov.Step[]
function M.schedule(steps)
  local out = {}
  local function add(keys, si)
    out[#out + 1] = { keys = keys, step = si, last = false }
  end
  for si, s in ipairs(steps) do
    local toks = util.tokenize(s.keys)
    if s.head == "answer" and #out > 0 then
      out[#out].keys = out[#out].keys .. s.keys
      out[#out].step = si
    elseif s.cmd_n then
      add(table.concat(toks, "", 1, s.cmd_n), si)
      for k = s.cmd_n + 1, #toks do
        add(toks[k], si)
      end
    elseif s.kind == "search" or s.kind == "ex" then
      for _, tok in ipairs(toks) do
        add(tok, si)
      end
    else
      -- One command per feed, even when the narrator shows repeats as one
      -- step ("%%"): a move challenge collects each target as the cursor
      -- passes it, so the game must look after every single command.
      for _, sub in ipairs(explain.parse(s.keys)) do
        add(sub.keys, si)
      end
    end
    out[#out].last = true
  end
  return out
end

--- How far into step `si` the replay has typed: the number of keys fed.
function Replay:typed_in(si)
  local n = 0
  for f = 1, self.at do
    if self.feed[f].step == si then
      n = n + #util.tokenize(self.feed[f].keys)
    end
  end
  return n
end

--- The step being typed (or just finished).
function Replay:current()
  return self.at > 0 and self.feed[self.at].step or 1
end

--- Narrator lines: the steps, done ones ticked, the current one lit key by key.
---@return wov.Line[]
function Replay:lines()
  local cur, done = self:current(), self.at >= #self.feed
  local keyw = 0
  for _, s in ipairs(self.steps) do
    keyw = math.max(keyw, math.min(util.width(explain.pretty(s.keys)), 14))
  end
  local textw = (self.width or M.WIDTH) - keyw - 7
  local out = {
    {
      { done and " ✓ " or (self.paused and " ‖ " or " ▶ "), done and "WovGood" or "WovStar" },
      { done and "Par run complete" or "Watching the par run", "WovTitle" },
      { "  " .. self.game.ch.par .. " keys", "WovMuted" },
    },
    "",
  }
  local first = math.max(1, math.min(cur - math.floor(ROWS / 2), #self.steps - ROWS + 1))
  for si = first, math.min(#self.steps, first + ROWS - 1) do
    local s = self.steps[si]
    local toks = util.tokenize(s.keys)
    local typed = self:typed_in(si)
    local mark, mark_hl, text_hl = "  ", "WovMuted", "WovMuted"
    if si < cur or (si == cur and done) then
      mark, mark_hl = "✓ ", "WovGood"
    elseif si == cur then
      mark, mark_hl, text_hl = "▸ ", "WovStar", "Normal"
    end
    local line = { { " " .. mark, mark_hl } }
    local shown = util.fit(explain.pretty(toks), keyw)
    local lit = si < cur and #toks or typed
    -- Light the keys typed so far, the rest dim.
    local lit_text = explain.pretty(vim.list_slice(toks, 1, lit))
    if util.width(lit_text) >= util.width(shown) then
      line[#line + 1] = { shown, si <= cur and "WovKey" or "WovMuted" }
    else
      local rest = vim.fn.strcharpart(shown, vim.fn.strchars(lit_text))
      line[#line + 1] = { lit_text, "WovKey" }
      line[#line + 1] = { rest, "WovMuted" }
    end
    line[#line + 1] = { string.rep(" ", keyw - util.width(shown) + 2) }
    line[#line + 1] = { util.fit(explain.short(s), textw), text_hl }
    out[#out + 1] = line
  end
  out[#out + 1] = ""
  if done then
    out[#out + 1] = {
      { " " },
      { "⏎", "WovKey" },
      { " back to your result   ", "WovMuted" },
      { "r", "WovKey" },
      { " again", "WovMuted" },
    }
  else
    out[#out + 1] = {
      { " " },
      { "␣", "WovKey" },
      { self.paused and " resume   " or " pause   ", "WovMuted" },
      { "q", "WovKey" },
      { " stop", "WovMuted" },
    }
  end
  return out
end

--- Draw the narrator: top right beside a move challenge's text when there
--- is room, otherwise along the bottom of the editor (edit challenges are
--- split in two, too narrow for it).
function Replay:draw()
  local win = self.game.win
  if not (win and vim.api.nvim_win_is_valid(win)) then
    return
  end
  local width = vim.api.nvim_win_get_width(win)
  local beside = self.game.ch.kind == "move" and width >= self.game.max_line_width + 6 + M.WIDTH + 4
  self.width = beside and M.WIDTH or math.min(M.WIDE, vim.o.columns - 4)
  local lines = self:lines()
  if not (self.buf and vim.api.nvim_buf_is_valid(self.buf)) then
    self.buf = vim.api.nvim_create_buf(false, true)
    vim.bo[self.buf].bufhidden = "wipe"
  end
  float.render(self.buf, lines, ns)
  local cfg = beside
      and { relative = "win", win = win, anchor = "NE", row = 0, col = width - 1, width = self.width, height = #lines }
    or {
      relative = "editor",
      anchor = "SW",
      row = vim.o.lines - vim.o.cmdheight - 1,
      col = math.floor((vim.o.columns - self.width) / 2),
      width = self.width,
      height = #lines,
    }
  if self.win and vim.api.nvim_win_is_valid(self.win) then
    vim.api.nvim_win_set_config(self.win, cfg)
  else
    cfg.style, cfg.border, cfg.focusable, cfg.zindex, cfg.noautocmd = "minimal", "rounded", false, 50, true
    cfg.title, cfg.title_pos = " watch ", "center"
    self.win = vim.api.nvim_open_win(self.buf, false, cfg)
    vim.wo[self.win].winhighlight = "NormalFloat:NormalFloat,FloatBorder:WovBorder"
  end
  local step = self.steps[self:current()]
  vim.wo[win].winbar = "%#WovHudTitle# ▶ watch %#WovHudMuted# step "
    .. self:current()
    .. "/"
    .. #self.steps
    .. "  "
    .. (step and vim.fn.escape(explain.pretty(step.keys), "%") or "")
    .. "  "
    .. (step and vim.fn.escape(step.text, "%") or "")
end

function Replay:close_narrator()
  if self.win and vim.api.nvim_win_is_valid(self.win) then
    pcall(vim.api.nvim_win_close, self.win, true)
  end
  self.win = nil
end

--- Stop typing. `finished` says whether the whole run played.
function Replay:stop(finished)
  if self.stopped then
    return
  end
  self.stopped = true
  if self.timer then
    self.timer:stop()
    self.timer:close()
    self.timer = nil
  end
  if vim.api.nvim_buf_is_valid(self.game.buf) then
    for _, lhs in ipairs({ "q", "<Space>", "<Esc>" }) do
      pcall(vim.keymap.del, { "n", "x", "o", "i", "c" }, lhs, { buffer = self.game.buf })
    end
  end
  if vim.api.nvim_get_mode().mode ~= "n" then
    vim.api.nvim_feedkeys(util.termcodes("<C-\\><C-n>"), "n", false)
  end
  self:close_narrator()
  vim.schedule(function()
    self.on_done(finished, self.again)
  end)
end

function Replay:wait(ms)
  self.timer:start(
    ms,
    0,
    vim.schedule_wrap(function()
      self:tick()
    end)
  )
end

--- Type the next group of keys, then look at what it did.
function Replay:tick()
  if self.stopped then
    return
  end
  if self.paused then
    return
  end
  if self.at >= #self.feed then
    return
  end
  self.at = self.at + 1
  local f = self.feed[self.at]
  if vim.api.nvim_win_is_valid(self.game.win) then
    vim.api.nvim_set_current_win(self.game.win)
  end
  -- "n": no mappings, so plugins can't change what the keys do. "t": as if
  -- typed, or q would record nothing into a macro.
  vim.api.nvim_feedkeys(util.termcodes(f.keys), "nt", false)
  -- Let Neovim process the keys before reading the result.
  vim.defer_fn(function()
    if self.stopped then
      return
    end
    self.game:check()
    if self.game.ch.kind == "edit" then
      self.game:render()
    end
    self:draw()
    if self.at >= #self.feed then
      self:finished()
    else
      self:wait(math.max(0, (f.last and M.STEP_MS or M.KEY_MS) - 20))
    end
  end, 20)
end

--- The run is over: leave the board as par left it until the player
--- goes back (⏎) or watches again (r).
function Replay:finished()
  local buf = self.game.buf
  for _, lhs in ipairs({ "q", "<Space>", "<Esc>" }) do
    pcall(vim.keymap.del, { "n", "x", "o", "i", "c" }, lhs, { buffer = buf })
  end
  for _, lhs in ipairs({ "<CR>", "<Space>", "q", "<Esc>" }) do
    vim.keymap.set("n", lhs, function()
      self:stop(true)
    end, { buffer = buf, nowait = true })
  end
  vim.keymap.set("n", "r", function()
    self.again = true
    self:stop(true)
  end, { buffer = buf, nowait = true })
end

--- Play `ch`'s par solution in window `win`.
---@param win integer
---@param ch wov.Challenge
---@param ctx? wov.GameCtx
---@param on_done fun(finished: boolean, again?: boolean) called when the player leaves the replay
---@return wov.Replay
function M.play(win, ch, ctx, on_done)
  local game = runner.new(ch, ctx or {})
  game:mount(win)
  local steps = explain.group(explain.parse(ch.solution))
  local self = setmetatable({
    game = game,
    steps = steps,
    feed = M.schedule(steps),
    at = 0,
    paused = false,
    stopped = false,
    on_done = on_done,
  }, Replay)
  self.timer = assert(vim.uv.new_timer())
  local modes = { "n", "x", "o", "i", "c" }
  vim.keymap.set(modes, "q", function()
    self:stop(false)
  end, { buffer = game.buf, nowait = true })
  vim.keymap.set(modes, "<Esc>", function()
    self:stop(false)
  end, { buffer = game.buf, nowait = true })
  vim.keymap.set(modes, "<Space>", function()
    self.paused = not self.paused
    self:draw()
    if not self.paused then
      self:wait(150)
    end
  end, { buffer = game.buf, nowait = true })
  self:draw()
  self:wait(M.STEP_MS)
  return self
end

return M
