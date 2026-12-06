-- World of Vim entry point: configuration, :WoV command dispatch and completion.

local M = {}

---@class wov.Config
---@field strict? boolean|{ block?: boolean } turn strict mode on at setup
M.config = {}

local function play()
  return require("wov.play")
end

function M.setup(opts)
  M.config = vim.tbl_deep_extend("force", M.config, opts or {})
  local strict_opts = type(M.config.strict) == "table" and M.config.strict or {}
  if M.config.strict or require("wov.progression.progress").get().strict then
    require("wov.strict").enable(strict_opts)
  end
  require("wov.endgame").setup()
end

for _, name in ipairs({
  "map",
  "play",
  "boss",
  "side",
  "daily",
  "arena",
  "log",
  "endgame",
  "here",
  "talk",
  "quest_items",
  "start_quest",
  "start_boss",
}) do
  M[name] = function(...)
    return play()[name](...)
  end
end

function M.strict()
  local s = M.config.strict
  require("wov.strict").toggle(type(s) == "table" and s or {})
end

function M.reset()
  vim.ui.input({ prompt = "Reset all World of Vim progress? Type yes: " }, function(answer)
    if answer == "yes" then
      require("wov.progression.progress").reset()
      vim.notify("WoV: progress reset. Back to the forest edge.")
    end
  end)
end

M.subcommands = {
  play = function(args)
    M.play(args[1], args[2])
  end,
  boss = function(args)
    M.boss(args[1])
  end,
  map = M.map,
  here = M.here,
  daily = M.daily,
  log = M.log,
  endgame = M.endgame,
  arena = function(args)
    M.arena(args[1])
  end,
  strict = M.strict,
  reset = M.reset,
  quit = function()
    require("wov.session").quit(false)
  end,
  -- Pick up code changes without restarting Neovim (for development).
  reload = function()
    pcall(function()
      require("wov.session").quit(false)
    end)
    local config = M.config
    for name in pairs(package.loaded) do
      if name == "wov" or name:match("^wov%.") then
        package.loaded[name] = nil
      end
    end
    require("wov").setup(config)
    vim.notify("WoV: reloaded")
  end,
}

function M.command(opts)
  local args = opts.fargs
  local sub = table.remove(args, 1)
  if not sub then
    return M.map()
  end
  local fn = M.subcommands[sub]
  if not fn then
    return vim.notify("WoV: unknown command " .. sub, vim.log.levels.WARN)
  end
  fn(args)
end

function M.complete(arglead, line)
  local words = vim.split(line, "%s+", { trimempty = true })
  local n = #words + (line:sub(-1) == " " and 1 or 0)
  local out = {}
  if n <= 2 then
    out = vim.tbl_keys(M.subcommands)
  elseif n == 3 and (words[2] == "play" or words[2] == "boss") then
    out = vim.deepcopy(require("wov.content").order)
  end
  table.sort(out)
  return vim.tbl_filter(function(s)
    return s:find(arglead, 1, true) == 1
  end, out)
end

return M
