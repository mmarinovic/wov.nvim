-- Helper for floating windows built from highlighted chunks.

local hl = require("wov.ui.hl")
local util = require("wov.util")

local M = {}

local default_ns = vim.api.nvim_create_namespace("wov_float")

---@alias wov.Chunk {[1]: string, [2]?: string}
---@alias wov.Line wov.Chunk[]|string

--- Render highlighted lines into `buf`. Returns max display width and line count.
---@param buf integer
---@param lines wov.Line[]
---@param ns? integer
---@return integer width, integer height
function M.render(buf, lines, ns)
  ns = ns or default_ns
  local text, marks, width = {}, {}, 0
  for i, line in ipairs(lines) do
    if type(line) == "string" then
      line = { { line } }
    end
    local s, col = {}, 0
    for _, chunk in ipairs(line) do
      local t = chunk[1]
      s[#s + 1] = t
      if chunk[2] and #t > 0 then
        marks[#marks + 1] = { i - 1, col, col + #t, chunk[2] }
      end
      col = col + #t
    end
    text[i] = table.concat(s)
    width = math.max(width, util.width(text[i]))
  end
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, text)
  vim.bo[buf].modifiable = false
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  for _, m in ipairs(marks) do
    vim.api.nvim_buf_set_extmark(buf, ns, m[1], m[2], { end_col = math.min(m[3], #text[m[1] + 1]), hl_group = m[4] })
  end
  return width, #text
end

--- Open a centered float. `content` is either a list of lines or a function
--- returning `lines, cursor_row?` (re-run whenever `redraw()` is called).
---@param content wov.Line[]|fun(): wov.Line[], integer?
---@param opts? { title?: string, footer?: string, width?: integer, fixed_width?: integer, zindex?: integer, cursorline?: boolean, enter?: boolean, backdrop?: boolean, keys?: table<string, fun(close: fun(), redraw: fun())>, on_close?: fun() }
---@return integer buf, integer win, fun() close, fun() redraw
function M.open(content, opts)
  opts = opts or {}
  hl.ensure()

  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  vim.b[buf].completion = false

  local win
  local function redraw()
    local lines, cursor_row ---@type wov.Line[], integer?
    if type(content) == "function" then
      lines, cursor_row = content()
    else
      lines = content
    end
    local max_w, count = M.render(buf, lines, default_ns)
    local width = opts.fixed_width and math.min(opts.fixed_width, vim.o.columns - 4)
      or math.min(math.max(opts.width or 0, max_w) + 2, vim.o.columns - 4)
    local height = math.min(count, vim.o.lines - 4)
    local cfg = {
      relative = "editor",
      width = width,
      height = height,
      row = math.max(0, math.floor((vim.o.lines - height) / 2) - 1),
      col = math.floor((vim.o.columns - width) / 2),
    }
    if win and vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_set_config(win, cfg)
    else
      cfg.style = "minimal"
      cfg.border = "rounded"
      cfg.title = opts.title and (" " .. opts.title .. " ") or nil
      cfg.title_pos = opts.title and "center" or nil
      cfg.footer = opts.footer and (" " .. opts.footer .. " ") or nil
      cfg.footer_pos = opts.footer and "center" or nil
      cfg.zindex = opts.zindex or 60
      win = vim.api.nvim_open_win(buf, opts.enter ~= false, cfg)
      vim.wo[win].winhighlight = "NormalFloat:NormalFloat,FloatBorder:WovBorder"
      vim.wo[win].cursorline = opts.cursorline or false
      vim.wo[win].wrap = false
      if opts.backdrop then
        require("wov.ui.backdrop").hold_for(win)
      end
    end
    if cursor_row then
      pcall(vim.api.nvim_win_set_cursor, win, { cursor_row, 0 })
    end
  end

  local closed = false
  local function close()
    if closed then
      return
    end
    closed = true
    if win and vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_close(win, true)
    end
    if opts.on_close then
      opts.on_close()
    end
  end

  for lhs, fn in pairs(opts.keys or {}) do
    vim.keymap.set("n", lhs, function()
      fn(close, redraw)
    end, { buffer = buf, nowait = true })
  end
  vim.api.nvim_create_autocmd("WinLeave", {
    buffer = buf,
    once = true,
    callback = vim.schedule_wrap(close),
  })
  redraw()
  return buf, win, close, redraw
end

return M
