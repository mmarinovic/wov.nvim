-- What a move challenge draws on its buffer: the targets to reach and the
-- decorative scenery. Purely visual: the buffer text never changes, so
-- motions, counts and tests are unaffected.

local util = require("wov.util")

local M = {}

local ns = vim.api.nvim_create_namespace("wov_game")
local ns_scene = vim.api.nvim_create_namespace("wov_scene")

local scenery = {
  forest = { glyphs = { "♣", "♣", "♠", "♣", "♠" }, density = 0.16, group = "WovTree" },
}

--- Byte length of the character starting at byte `col` of `line` (0 at EOL).
local function char_len(line, col)
  return #(line:sub(col + 1):match("^[%z\1-\127\194-\244][\128-\191]*") or "")
end

--- Targets given as a motion string ("H", "L", "M") depend on the window
--- size: find them by running the motion from the start position.
---@param game wov.Game
function M.resolve(game)
  for i, t in ipairs(game.targets) do
    if type(t) == "string" then
      vim.api.nvim_win_call(game.win, function()
        local view = vim.fn.winsaveview()
        vim.api.nvim_feedkeys(util.termcodes(t), "x", false)
        local pos = vim.api.nvim_win_get_cursor(0)
        vim.fn.winrestview(view)
        game.targets[i] = { pos[1], pos[2] }
      end)
    end
  end
end

--- Trees and ground on a forest grid. On a page of code, trees only grow in
--- the indentation, so no code is hidden.
---@param game wov.Game
function M.scenery(game)
  local sc = scenery[game.ctx.scenery or ""]
  if not sc then
    return
  end
  local ch = game.ch
  local rand = util.rng(util.seed_of(ch.id .. "scene"))
  local keep = { [ch.cursor[1] .. ":" .. ch.cursor[2]] = true }
  for _, t in ipairs(game.targets) do
    keep[t[1] .. ":" .. t[2]] = true
  end
  local code = ch.ft ~= "text"
  for r, line in ipairs(ch.start) do
    if not code then
      vim.api.nvim_buf_set_extmark(
        game.buf,
        ns_scene,
        r - 1,
        0,
        { end_col = #line, hl_group = "WovGround", priority = 50 }
      )
    end
    local indent = #line:match("^ *")
    for _, b in ipairs(vim.str_utf_pos(line)) do
      local col = b - 1
      local ok = not code or (col < indent - 1 and col % 2 == 0)
      if ok and not keep[r .. ":" .. col] and rand() < (code and sc.density * 0.6 or sc.density) then
        vim.api.nvim_buf_set_extmark(game.buf, ns_scene, r - 1, col, {
          virt_text = { { sc.glyphs[rand(1, #sc.glyphs)], sc.group } },
          virt_text_pos = "overlay",
          priority = 100,
        })
      end
    end
  end
end

--- Draw the targets still to collect: the current one bright, later ones dim.
---@param game wov.Game
function M.targets(game)
  local buf, ctx, lantern_page = game.buf, game.ctx, game.ch.mark == "highlight"
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  for i = game.ti, #game.targets do
    local row, col = game.targets[i][1] - 1, game.targets[i][2]
    local line = vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1] or ""
    local cur = i == game.ti
    local prio = cur and 300 or 250
    local group = cur and "WovTarget" or "WovTargetNext"
    local glyph = ctx.glyph and (cur and ctx.glyph or (ctx.glyph_next or "○"))
    local len = char_len(line, col)
    if glyph and lantern_page then
      -- Code pages: light up the character itself and hang the lantern at EOL.
      vim.api.nvim_buf_set_extmark(
        buf,
        ns,
        row,
        col,
        { end_col = col + math.max(len, 1), hl_group = group, priority = prio }
      )
      vim.api.nvim_buf_set_extmark(buf, ns, row, 0, {
        virt_text = { { "  " .. glyph, cur and "WovLantern" or "WovLanternNext" } },
        virt_text_pos = "eol",
        priority = prio,
      })
    elseif glyph or len == 0 then
      -- A glyph on the grid, or an arrow where there is no character to light.
      vim.api.nvim_buf_set_extmark(buf, ns, row, col, {
        virt_text = { { glyph or "◂", group } },
        virt_text_pos = "overlay",
        priority = prio,
      })
    else
      vim.api.nvim_buf_set_extmark(buf, ns, row, col, { end_col = col + len, hl_group = group, priority = prio })
    end
    -- Name the goal at the end of its line, so it can't be confused with the
    -- cursor (lantern pages already hang a lantern there).
    if cur and not (glyph and lantern_page) then
      vim.api.nvim_buf_set_extmark(buf, ns, row, 0, {
        virt_text = { { "  ◂ goal", "WovGoalLabel" } },
        virt_text_pos = "eol",
        priority = prio,
      })
    end
  end
end

return M
