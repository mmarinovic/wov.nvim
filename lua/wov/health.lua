-- :checkhealth wov

local M = {}

local health = vim.health

local function version_check()
  local v = vim.version()
  local s = string.format("%d.%d.%d", v.major, v.minor, v.patch)
  if vim.fn.has("nvim-0.10") == 0 then
    health.error("Neovim " .. s .. " is too old. World of Vim needs 0.10 or newer.")
  elseif vim.fn.has("nvim-0.11") == 0 then
    health.warn("Neovim " .. s .. ": everything works, but strict mode can only nag, not block keys (needs 0.11).")
  else
    health.ok("Neovim " .. s)
  end
end

local function progress_check()
  local progress = require("wov.progression.progress")
  local path = progress.path()
  if vim.fn.filereadable(path) == 0 then
    health.info("No progress yet. It will be saved to " .. path)
  else
    local data, problem = progress.read(path)
    if not data then
      health.info(problem and (path .. " is " .. problem) or (path .. " is empty: progress starts fresh."))
    end
    if problem then
      health.error(path .. " is " .. problem, "Move it away; World of Vim keeps a copy as .broken when it loads it.")
    elseif data then
      local xp = require("wov.progression.xp")
      health.ok(string.format("Progress: level %d, %d xp (%s)", (xp.level(data.xp or 0)), data.xp or 0, path))
    end
  end
  if vim.fn.filereadable(path .. ".broken") == 1 then
    health.warn("An earlier broken progress file is kept at " .. path .. ".broken")
  end
  local dir = vim.fn.fnamemodify(path, ":h")
  if vim.fn.isdirectory(dir) == 1 and vim.fn.filewritable(dir) ~= 2 then
    health.error("Can't write to " .. dir .. ": progress won't be saved.")
  end
end

local function display_check()
  if vim.o.termguicolors then
    health.ok("'termguicolors' is on: the game's colours show as designed.")
  else
    health.warn(
      "'termguicolors' is off: targets and the cursor may look alike.",
      "Add vim.o.termguicolors = true to your config."
    )
  end
  health.info(
    "The cursor turns cyan during challenges if your terminal lets Neovim colour it. If it doesn't, the '◂ goal' label still marks the target."
  )
end

local function syntax_check()
  local missing = {}
  for _, lang in ipairs({ "typescript", "lua", "markdown" }) do
    if not pcall(vim.treesitter.language.add, lang) then
      missing[#missing + 1] = lang
    end
  end
  if #missing == 0 then
    health.ok("Treesitter parsers for TypeScript, Lua and Markdown: practice code is highlighted.")
  else
    health.warn(
      "No Treesitter parser for " .. table.concat(missing, ", ") .. ": that practice code shows without colours.",
      "With nvim-treesitter: :TSInstall " .. table.concat(missing, " ")
    )
  end
end

local function strict_check()
  local on = require("wov.strict").enabled()
  health.info("Strict mode is " .. (on and "on" or "off") .. " (:WoV strict toggles it).")
end

function M.check()
  health.start("World of Vim")
  version_check()
  progress_check()
  display_check()
  syntax_check()
  strict_check()
end

return M
