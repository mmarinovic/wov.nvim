-- Strict mode (:WoV strict). Outside the games: pressing h j k l or an arrow
-- more than three times in a row suggests a better motion. With
-- `strict = { block = true }` in setup, the extra presses are swallowed
-- (Neovim 0.11+; on 0.10 it only nags).

local M = {}

local ns = vim.api.nvim_create_namespace("wov_strict")

M.limit = 3
M.block = false

local tracked = {
  h = "h",
  j = "j",
  k = "k",
  l = "l",
  ["<Left>"] = "h",
  ["<Down>"] = "j",
  ["<Up>"] = "k",
  ["<Right>"] = "l",
}

local state = { key = nil, n = 0, at = 0 }
local enabled = false

--- A better motion for n presses of key (pure, tested).
function M.suggest(key, n)
  if key == "j" or key == "k" then
    return string.format(
      "%d%s jumps there at once (relative numbers show the count), or use } and { for paragraphs.",
      n,
      key
    )
  end
  if key == "l" then
    return "w or e hops by words, f{char} lands on a letter, $ goes to the end."
  end
  return "b hops back by words, F{char} lands on a letter, ^ goes to the start."
end

local function skip_buffer()
  if vim.b.wov then
    return true
  end
  return vim.bo.buftype ~= ""
end

local function on_key(_, typed)
  if not typed or typed == "" then
    return
  end
  local k = vim.fn.keytrans(typed)
  local mode = vim.api.nvim_get_mode().mode
  local base = tracked[k]
  if not base or not (mode == "n" or mode:sub(1, 1) == "v" or mode == "V") or skip_buffer() then
    state.key, state.n = nil, 0
    return
  end
  local now = vim.uv.now()
  if state.key == base and now - state.at < 1500 then
    state.n = state.n + 1
  else
    state.key, state.n = base, 1
  end
  state.at = now
  if state.n > M.limit then
    local msg = "WoV strict: " .. M.suggest(base, state.n)
    vim.schedule(function()
      vim.api.nvim_echo({ { msg, "WarningMsg" } }, false, {})
    end)
    if M.block then
      return ""
    end
  end
end

function M.enable(opts)
  opts = opts or {}
  if opts.block ~= nil then
    M.block = opts.block
  end
  enabled = true
  vim.on_key(on_key, ns)
end

function M.disable()
  enabled = false
  vim.on_key(nil, ns)
end

function M.enabled()
  return enabled
end

function M.toggle(opts)
  if enabled then
    M.disable()
  else
    M.enable(opts)
  end
  local progress = require("wov.progression.progress")
  progress.get().strict = enabled
  progress.save()
  vim.notify("WoV: strict mode " .. (enabled and "on" or "off"))
  return enabled
end

return M
