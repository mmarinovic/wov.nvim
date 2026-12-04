-- A full-screen backdrop behind the World of Vim menus (map, quest giver,
-- log), so whatever was open before (a dashboard, a file) doesn't show
-- around them. Shared and counted: it stays up while any menu holds it, and
-- closing one menu just before the next opens doesn't flicker.

local M = {}

local holders = 0
local win, buf

local function size()
  return { width = vim.o.columns, height = math.max(1, vim.o.lines - vim.o.cmdheight) }
end

local function close_win()
  if win and vim.api.nvim_win_is_valid(win) then
    pcall(vim.api.nvim_win_close, win, true)
  end
  win = nil
end

local function open_win()
  -- Floats belong to a tab page: rebuild if we are on another tab now.
  if
    win
    and vim.api.nvim_win_is_valid(win)
    and vim.api.nvim_win_get_tabpage(win) == vim.api.nvim_get_current_tabpage()
  then
    return
  end
  close_win()
  if not (buf and vim.api.nvim_buf_is_valid(buf)) then
    buf = vim.api.nvim_create_buf(false, true)
    vim.bo[buf].bufhidden = "hide"
    vim.b[buf].completion = false
  end
  local s = size()
  win = vim.api.nvim_open_win(buf, false, {
    relative = "editor",
    row = 0,
    col = 0,
    width = s.width,
    height = s.height,
    style = "minimal",
    focusable = false,
    zindex = 40,
    noautocmd = true,
  })
  vim.wo[win].winhighlight = "Normal:WovBackdrop,NormalFloat:WovBackdrop,EndOfBuffer:WovBackdrop"
end

vim.api.nvim_create_autocmd("VimResized", {
  group = vim.api.nvim_create_augroup("wov_backdrop", { clear = true }),
  callback = function()
    if win and vim.api.nvim_win_is_valid(win) then
      local s = size()
      vim.api.nvim_win_set_config(win, { relative = "editor", row = 0, col = 0, width = s.width, height = s.height })
    end
  end,
})

--- Hold the backdrop. Returns a release function (safe to call twice).
---@return fun()
function M.hold()
  holders = holders + 1
  open_win()
  local released = false
  return function()
    if released then
      return
    end
    released = true
    holders = holders - 1
    vim.schedule(function()
      if holders <= 0 then
        holders = 0
        close_win()
      end
    end)
  end
end

--- Hold the backdrop for as long as window `w` is open.
function M.hold_for(w)
  local release = M.hold()
  vim.api.nvim_create_autocmd("WinClosed", {
    pattern = tostring(w),
    once = true,
    callback = release,
  })
  return release
end

return M
