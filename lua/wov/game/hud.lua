-- The one-line status bar (winbar) above a challenge: keys against par, the
-- clock, progress, the quest title and the goal or a flash message.

local util = require("wov.util")

local M = {}

--- Escape `%` for statusline syntax.
local function esc(s)
  return (tostring(s):gsub("%%", "%%%%"))
end

--- Statusline string for `game`'s winbar.
---@param game wov.Game
---@return string
function M.winbar(game)
  local ch, ctx = game.ch, game.ctx
  local n = game:keys()
  local t, tl = game:elapsed(), ch.time_limit
  local parts = {
    "%#WovHudMuted# keys ",
    (n > ch.par and "%#WovHudOver#" or "%#WovHudKeys#") .. n,
    "%#WovHudMuted#/" .. ch.par,
    "%#WovHudMuted#  ⏱ ",
    ((tl and t > tl * 0.75) and "%#WovHudOver#" or "%#WovHudMuted#") .. util.fmt_clock(t, tl),
  }
  if ch.kind == "move" then
    if #game.targets > 1 then
      parts[#parts + 1] = "%#WovHudMuted#  ◆ " .. (game.ti - 1) .. "/" .. #game.targets
    end
    -- Point the way when the current target is scrolled out of view.
    local tg = game.targets[game.ti]
    if type(tg) == "table" then
      local top, bot = vim.fn.line("w0", game.win), vim.fn.line("w$", game.win)
      if tg[1] < top then
        parts[#parts + 1] = "%#WovHudOver#  ▲ " .. (top - tg[1]) .. " above view"
      elseif tg[1] > bot then
        parts[#parts + 1] = "%#WovHudOver#  ▼ " .. (tg[1] - bot) .. " below view"
      end
    end
  end
  parts[#parts + 1] = "%#WovHudTitle#  ⚔ " .. esc(ctx.title or ch.id)
  if ctx.progress then
    parts[#parts + 1] = "%#WovHudMuted# " .. esc(ctx.progress)
  end
  local msg
  local flash = game:flash_text()
  if flash then
    msg = "%#WovFlash#  " .. esc(flash)
  elseif ch.kind == "edit" and game:buffer_matches() and vim.api.nvim_get_mode().mode ~= "n" then
    msg = "%#WovGood#  ✓ matches. <Esc> to finish"
  else
    msg = "%#WovHudMuted#  " .. esc(ch.goal or ctx.goal or "")
  end
  -- Truncate from here on narrow windows, keep the counters visible.
  parts[#parts + 1] = "%<" .. msg
  return table.concat(parts)
end

return M
