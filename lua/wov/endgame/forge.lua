-- The Forge: endgame quests that change your own Neovim config. Each quest
-- has a small piece of code to write and a check that asks Neovim whether
-- it's there (a keymap, an option, an autocmd, a command, a module). The
-- last one is a pull request to a real plugin, on your word.

local M = {}

local CONFIG = vim.fn.fnamemodify(vim.fn.stdpath("config"), ":~")

---@class wov.ForgeQuest
---@field id string
---@field name string
---@field xp integer
---@field text string
---@field objective string
---@field code string[]
---@field tip string
---@field check? fun(): boolean, string? nil means you confirm it yourself

---@type wov.ForgeQuest[]
M.list = {
  {
    id = "keymap",
    name = "Your Own Key",
    xp = 300,
    text = "Every Vim user ends up with their own keys. Yours start here: one mapping that saves and quits, written by you, in your config.",
    objective = "Map <leader>wq in normal mode so it saves and quits.",
    code = {
      "-- " .. CONFIG .. "/lua/config/keymaps.lua",
      'vim.keymap.set("n", "<leader>wq", "<cmd>wq<cr>",',
      '  { desc = "Save and quit" })',
    },
    tip = "Save the file, restart Neovim (or :source it), then come back and press a to check.",
    check = function()
      local m = vim.fn.maparg("<leader>wq", "n", false, true)
      return type(m) == "table" and next(m) ~= nil, "No normal-mode mapping for <leader>wq yet."
    end,
  },
  {
    id = "options",
    name = "Settle In",
    xp = 250,
    text = "Options shape how Vim feels. Relative numbers make counted jumps easy to read, and a bigger scrolloff keeps some code visible around the cursor.",
    objective = "Turn on relativenumber and set scrolloff to 8 or more.",
    code = {
      "-- " .. CONFIG .. "/lua/config/options.lua",
      "vim.opt.relativenumber = true",
      "vim.opt.scrolloff = 8",
    },
    tip = "LazyVim already turns on relativenumber. You only need scrolloff.",
    check = function()
      if not vim.go.relativenumber then
        return false, "relativenumber is off."
      end
      return vim.go.scrolloff >= 8, "scrolloff is " .. vim.go.scrolloff .. ", needs 8 or more."
    end,
  },
  {
    id = "autocmd",
    name = "Clean Saves",
    xp = 350,
    text = "Autocommands run your code when something happens. This one strips trailing spaces every time you save, so your diffs stay clean.",
    objective = "Add a BufWritePre autocmd in an augroup named Forge.",
    code = {
      "-- " .. CONFIG .. "/lua/config/autocmds.lua",
      'vim.api.nvim_create_autocmd("BufWritePre", {',
      '  group = vim.api.nvim_create_augroup("Forge", {}),',
      "  callback = function()",
      "    local view = vim.fn.winsaveview()",
      [[    vim.cmd("keeppatterns %s/\\s\\+$//e")]],
      "    vim.fn.winrestview(view)",
      "  end,",
      "})",
    },
    tip = "The view is saved and restored so the cursor doesn't jump when lines change.",
    check = function()
      local ok, list = pcall(vim.api.nvim_get_autocmds, { group = "Forge", event = "BufWritePre" })
      return ok and #list > 0, "No BufWritePre autocmd in a group called Forge yet."
    end,
  },
  {
    id = "command",
    name = "Words of Power",
    xp = 300,
    text = "Your own : commands. This one puts today's date under the cursor, handy for notes and changelogs.",
    objective = "Create a user command :Today.",
    code = {
      'vim.api.nvim_create_user_command("Today", function()',
      '  vim.api.nvim_put({ os.date("%Y-%m-%d") }, "c", true, true)',
      'end, { desc = "Insert today\'s date" })',
    },
    tip = "User commands must start with a capital letter.",
    check = function()
      return vim.api.nvim_get_commands({ builtin = false }).Today ~= nil, "There's no :Today command yet."
    end,
  },
  {
    id = "plugin",
    name = "Your First Plugin",
    xp = 500,
    text = "A Neovim plugin is just a Lua module on the runtime path. Write one: a module called forge with a function that returns a greeting.",
    objective = "Create the module forge with a function greet() that returns a string.",
    code = {
      "-- " .. CONFIG .. "/lua/forge/init.lua",
      "local M = {}",
      "function M.greet(name)",
      '  return "Well met, " .. (name or "traveler") .. "!"',
      "end",
      "return M",
    },
    tip = "Try it with :lua print(require('forge').greet()). Then grow it: a command, a keymap, a setup().",
    check = function()
      package.loaded.forge = nil
      local ok, mod = pcall(require, "forge")
      if not ok or type(mod) ~= "table" or type(mod.greet) ~= "function" then
        return false, "require('forge').greet isn't there yet."
      end
      local ok2, out = pcall(mod.greet)
      return ok2 and type(out) == "string", "greet() should return a string."
    end,
  },
  {
    id = "pull_request",
    name = "Into the Wild",
    xp = 1000,
    text = "The last forge is somebody else's. Find a plugin you use (or Neovim itself), fix a typo, a doc, a small bug, and open a pull request. That's how this whole ecosystem was built.",
    objective = "Open a pull request to a Neovim plugin or to Neovim.",
    code = {
      "gh repo fork owner/plugin --clone",
      "# make the change, then:",
      'git commit -am "docs: fix typo" && gh pr create',
    },
    tip = "Good first targets: README typos, missing doc tags, issues labelled 'good first issue'. Press a when it's open.",
  },
}

local by_id = {}
for _, q in ipairs(M.list) do
  by_id[q.id] = q
end
M.by_id = by_id

local function store()
  local d = require("wov.progression.progress").get()
  d.endgame = d.endgame or {}
  d.endgame.forge = d.endgame.forge or {}
  return d.endgame.forge
end

function M.done(id)
  return store()[id] ~= nil
end

--- Run a quest's check. Completes it (and awards XP) when it passes.
---@return boolean ok, string message
function M.try(id)
  local q = by_id[id]
  if M.done(id) then
    return true, "Already forged."
  end
  local ok, why = true, nil
  if q.check then
    local okc, res, msg = pcall(q.check)
    ok, why = okc and res == true, okc and msg or tostring(res)
  end
  if not ok then
    return false, why or "Not yet."
  end
  store()[id] = require("wov.progression.progress").today()
  local extra = require("wov.endgame").award(q.xp)
  require("wov.progression.progress").save()
  return true, string.format("Forged: %s! +%d xp%s", q.name, q.xp, extra)
end

return M
