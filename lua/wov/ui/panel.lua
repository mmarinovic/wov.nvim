-- The quest panel beside a challenge: what to do, a tip, progress, keys
-- against par, and every key you may use with what it does. The winbar says
-- the essentials in one line; this is the version you can learn from.
--
-- Moves: top right of the page, only where it can't cover the text.
-- Edits: under the text, since the target split takes the right side.

local float = require("wov.ui.float")
local glossary = require("wov.content.glossary")
local util = require("wov.util")

local M = {}

local ns = vim.api.nvim_create_namespace("wov_panel")

M.WIDTH = 34

---@param game wov.Game
---@param room integer rows available for the panel, border included
---@return wov.Line[]
function M.lines(game, room)
  local ch, ctx, inner = game.ch, game.ctx, M.WIDTH
  local move = ch.kind == "move"
  local lines = {}
  local function add(l)
    lines[#lines + 1] = l
  end
  local function para(text, group)
    for _, l in ipairs(util.wrap(text, inner - 1)) do
      add({ { " " .. l, group } })
    end
  end

  local quest = (ctx.title or ch.id):match("· (.+)$") or ctx.title or ch.id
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
    local got, total = math.min(game.ti - 1, #game.targets), #game.targets
    local glyph, nextg = ctx.glyph or "◆", ctx.glyph_next or "◇"
    local row = {}
    for i = 1, total do
      row[#row + 1] = i <= got and "✓" or (i == got + 1 and glyph or nextg)
    end
    add({
      { " lanterns ", "WovMuted" },
      { table.concat(row, " "), "WovLantern" },
      { "   " .. got .. " of " .. total, "WovHudKeys" },
    })
  end
  local n = game:keys()
  add({
    { " keys     ", "WovMuted" },
    { tostring(n), n > ch.par and "WovHudOver" or "WovHudKeys" },
    { " / par " .. ch.par, "WovMuted" },
  })
  add({ { " time     ", "WovMuted" }, { util.fmt_clock(game:elapsed(), ch.time_limit), "WovMuted" } })

  -- Every allowed key with what it does when there's room, else one line.
  local skills = game:allowed_skills()
  if #skills > 0 and #lines + #skills + 8 <= room then
    add("")
    add({ { " keys you can use", "WovMuted" } })
    for _, key in ipairs(skills) do
      add({ { "  " .. util.pad(key, 8), "WovKey" }, { glossary.describe(key) or "", "WovMuted" } })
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
  local flash = game:flash_text()
  if flash then
    add("")
    para(flash, "WovFlash")
  end
  return lines
end

--- Where the panel goes in `game`'s window, or nil when it would cover text.
---@param game wov.Game
---@return { anchor: string, row: integer, col: integer, room: integer }?
function M.placement(game)
  local width = vim.api.nvim_win_get_width(game.win)
  local height = vim.api.nvim_win_get_height(game.win)
  if game.ch.kind == "move" then
    -- The number column is about 6 wide.
    if width < game.max_line_width + 6 + M.WIDTH + 4 then
      return nil
    end
    return { anchor = "NE", row = 0, col = width - 1, room = height }
  end
  if width < M.WIDTH + 2 then
    return nil
  end
  return { anchor = "SW", row = height, col = 0, room = height - vim.api.nvim_buf_line_count(game.buf) - 1 }
end

---@class wov.Panel
---@field buf? integer
---@field win? integer
local Panel = {}
Panel.__index = Panel

---@return wov.Panel
function M.new()
  return setmetatable({}, Panel)
end

--- Draw or redraw the panel for `game`, or hide it when there is no room.
---@param game wov.Game
function Panel:update(game)
  local at = M.placement(game)
  local lines = at and M.lines(game, at.room) or {}
  if not at or #lines + 2 > at.room then
    self:close()
    return
  end
  if not (self.buf and vim.api.nvim_buf_is_valid(self.buf)) then
    self.buf = vim.api.nvim_create_buf(false, true)
    vim.bo[self.buf].bufhidden = "wipe"
  end
  float.render(self.buf, lines, ns)
  local cfg = {
    relative = "win",
    win = game.win,
    anchor = at.anchor,
    row = at.row,
    col = at.col,
    width = M.WIDTH,
    height = #lines,
  }
  if self.win and vim.api.nvim_win_is_valid(self.win) then
    vim.api.nvim_win_set_config(self.win, cfg)
    return
  end
  cfg.style = "minimal"
  cfg.border = "rounded"
  cfg.focusable = false
  cfg.zindex = 45
  cfg.noautocmd = true
  self.win = vim.api.nvim_open_win(self.buf, false, cfg)
  vim.wo[self.win].winhighlight = "NormalFloat:NormalFloat,FloatBorder:WovBorder"
end

function Panel:close()
  if self.win and vim.api.nvim_win_is_valid(self.win) then
    pcall(vim.api.nvim_win_close, self.win, true)
  end
  self.win = nil
end

return M
