-- Keystroke counter. Counts keys the player actually typed (not what
-- mappings expand to) while a game buffer is focused, in every mode.

local util = require("wov.util")

local M = {}

local ns = vim.api.nvim_create_namespace("wov_keys")

local ignored = {
  "Mouse", "Drag", "Release", "ScrollWheel", "Focus", "Ignore", "Cmd", "SNR", "Plug", "CursorHold",
  "Paste", "Nop", "Event",
}

local function is_ignored(k)
  if k == "" then
    return true
  end
  if k:sub(1, 1) == "<" and #k > 2 then
    for _, pat in ipairs(ignored) do
      if k:find(pat, 1, true) then
        return true
      end
    end
  end
  return false
end

M.is_ignored = is_ignored

---@class wov.Counter
---@field count integer
---@field log string[]
---@field buf integer
---@field on_key? fun(key: string)

local active = nil ---@type wov.Counter?

--- Start counting keys typed while `buf` is the current buffer.
---@param buf integer
---@param on_key? fun(key: string)
---@return wov.Counter
function M.start(buf, on_key)
  active = { count = 0, log = {}, buf = buf, on_key = on_key }
  vim.on_key(function(_, typed)
    local c = active
    if not c or not typed or typed == "" then
      return
    end
    if vim.api.nvim_get_current_buf() ~= c.buf then
      return
    end
    -- A mapped sequence (e.g. "ge") arrives as one chunk: count each key.
    for _, k in ipairs(util.tokenize(vim.fn.keytrans(typed))) do
      if not is_ignored(k) then
        c.count = c.count + 1
        c.log[#c.log + 1] = k
        if c.on_key then
          c.on_key(k)
        end
      end
    end
  end, ns)
  return active
end

function M.stop()
  active = nil
  vim.on_key(nil, ns)
end

function M.active()
  return active
end

return M
