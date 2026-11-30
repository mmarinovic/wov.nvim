-- Small helper for centered floating windows built from highlighted chunks.

local util = require("wov.util")

local M = {}

local ns = vim.api.nvim_create_namespace("wov_float")

---@alias wov.Chunk {[1]: string, [2]?: string}
---@alias wov.Line wov.Chunk[]|string

--- Open a centered float.
---@param lines wov.Line[]
---@param opts { title?: string, width?: integer, keys?: table<string, function>, on_close?: function, footer?: string, enter?: boolean, backdrop?: boolean }
---@return integer buf, integer win, function close
function M.open(lines, opts)
  opts = opts or {}
  local text, marks = {}, {}
  local width = opts.width or 0
  for i, line in ipairs(lines) do
    if type(line) == "string" then
      line = { { line } }
    end
    local s, col = {}, 0
    for _, chunk in ipairs(line) do
      s[#s + 1] = chunk[1]
      if chunk[2] then
        marks[#marks + 1] = { i - 1, col, col + #chunk[1], chunk[2] }
      end
      col = col + #chunk[1]
    end
    text[i] = table.concat(s)
    width = math.max(width, util.width(text[i]))
  end

  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, text)
  for _, m in ipairs(marks) do
    vim.api.nvim_buf_set_extmark(buf, ns, m[1], m[2], { end_col = m[3], hl_group = m[4] })
  end
  vim.bo[buf].modifiable = false
  vim.b[buf].completion = false

  width = math.min(width + 2, vim.o.columns - 4)
  local height = math.min(#text, vim.o.lines - 4)
  local win = vim.api.nvim_open_win(buf, opts.enter ~= false, {
    relative = "editor",
    width = width,
    height = height,
    row = math.max(0, math.floor((vim.o.lines - height) / 2) - 1),
    col = math.floor((vim.o.columns - width) / 2),
    style = "minimal",
    border = "rounded",
    title = opts.title and (" " .. opts.title .. " ") or nil,
    title_pos = opts.title and "center" or nil,
    footer = opts.footer and (" " .. opts.footer .. " ") or nil,
    footer_pos = opts.footer and "center" or nil,
    zindex = 60,
  })
  vim.wo[win].winhighlight = "NormalFloat:NormalFloat,FloatBorder:WovBorder"
  vim.wo[win].cursorline = false
  vim.wo[win].wrap = false
  if opts.backdrop then
    require("wov.ui.backdrop").hold_for(win)
  end

  local closed = false
  local function close()
    if closed then
      return
    end
    closed = true
    if vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_close(win, true)
    end
    if opts.on_close then
      opts.on_close()
    end
  end

  for lhs, fn in pairs(opts.keys or {}) do
    vim.keymap.set("n", lhs, function()
      fn(close)
    end, { buffer = buf, nowait = true })
  end
  vim.api.nvim_create_autocmd("WinLeave", {
    buffer = buf,
    once = true,
    callback = function()
      vim.schedule(close)
    end,
  })
  return buf, win, close
end

return M
