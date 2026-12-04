-- Clean game buffers: no swap, no LSP, no completion, no autopairs, no plugin
-- remaps of the motions we teach. What the player presses is what Vim does,
-- identical to the headless tests.

local M = {}

local ts_lang = { go = "go", typescript = "typescript", rust = "rust", markdown = "markdown", lua = "lua" }

local ft_opts = {
  go = { expandtab = false, tabstop = 4, shiftwidth = 4 },
  typescript = { expandtab = true, tabstop = 2, shiftwidth = 2 },
  rust = { expandtab = true, tabstop = 4, shiftwidth = 4 },
  markdown = { expandtab = true, tabstop = 2, shiftwidth = 2 },
  lua = { expandtab = true, tabstop = 2, shiftwidth = 2 },
  csv = { expandtab = true, tabstop = 4, shiftwidth = 4 },
  text = { expandtab = true, tabstop = 4, shiftwidth = 4 },
}

-- Buffer flags understood by common plugins (LazyVim and friends).
local plugin_off = {
  completion = false, -- blink.cmp
  minipairs_disable = true,
  miniai_disable = true,
  minisurround_disable = true,
  miniindentscope_disable = true,
  minianimate_disable = true,
  autoformat = false, -- LazyVim / conform
  snacks_scroll = false,
  snacks_indent = false,
  snacks_animate = false,
  snacks_words = false,
  cmp_enabled = false,
  copilot_enabled = false,
  lsp_inlay_hints = false,
  render_markdown = false,
}

-- Motions that plugins love to remap (flash on f/t/;/, LazyVim on H/L, j/k,
-- n/N, visual < >, insert-mode , . ; undo breakpoints). Map them back to the
-- builtin for game buffers only.
local restore = {
  {
    { "n", "x", "o" },
    {
      "h",
      "j",
      "k",
      "l",
      "w",
      "b",
      "e",
      "W",
      "B",
      "E",
      "ge",
      "gE",
      "0",
      "^",
      "$",
      "f",
      "F",
      "t",
      "T",
      ";",
      ",",
      "gg",
      "G",
      "%",
      "{",
      "}",
      "H",
      "M",
      "L",
      "n",
      "N",
      "*",
      "#",
      "<C-d>",
      "<C-u>",
      "<C-f>",
      "<C-b>",
      "<C-e>",
      "<C-y>",
    },
  },
  { { "x" }, { "<", ">", "J", "p", "P", "y", "d", "c", "U", "u", "~", "o" } },
  {
    { "n" },
    { "u", "<C-r>", ".", "x", "r", "s", "S", "J", "p", "P", "q", "@", "<C-v>", "<<", ">>", "v", "V", "y", "Y" },
  },
  { { "i" }, { ",", ".", ";", "<C-w>", "<C-u>", "<Tab>", "<CR>", "<BS>", "<Esc>", "<C-c>" } },
}

-- Global options that change motion/search results. Applied while a game
-- buffer is current, restored when leaving it.
local global_defaults = {
  ignorecase = false,
  smartcase = false,
  whichwrap = "b,s",
  startofline = false,
  cpoptions = "aABceFs_",
  selection = "inclusive",
  tildeop = false,
  gdefault = false,
  wrapscan = true,
  magic = true,
  joinspaces = false,
  clipboard = "",
  timeoutlen = 1000,
  -- A cyan cursor, so it can't be mistaken for the orange goal.
  guicursor = "n-v-c-sm:block-WovCursor,i-ci-ve:ver25-WovCursor,r-cr-o:hor20-WovCursor",
}

local saved = nil

function M.apply_globals()
  if saved then
    return
  end
  saved = {}
  for k, v in pairs(global_defaults) do
    saved[k] = vim.go[k]
    vim.go[k] = v
  end
end

function M.restore_globals()
  if not saved then
    return
  end
  for k, v in pairs(saved) do
    pcall(function()
      vim.go[k] = v
    end)
  end
  saved = nil
end

--- Create a clean scratch buffer.
---@param lines string[]
---@param ft string
---@param opts? { modifiable?: boolean, name?: string }
function M.create(lines, ft, opts)
  opts = opts or {}
  local b = vim.api.nvim_create_buf(false, true)
  local bo = vim.bo[b]
  bo.buftype = "nofile"
  bo.bufhidden = "wipe"
  bo.swapfile = false
  bo.buflisted = false
  bo.undolevels = -1
  vim.api.nvim_buf_set_lines(b, 0, -1, false, lines)
  bo.undolevels = 1000
  bo.modified = false

  local o = ft_opts[ft] or ft_opts.text
  bo.expandtab = o.expandtab
  bo.tabstop = o.tabstop
  bo.shiftwidth = o.shiftwidth
  bo.softtabstop = 0
  bo.autoindent = true
  bo.smartindent = false
  bo.cindent = false
  bo.indentexpr = ""
  bo.formatoptions = ""
  bo.textwidth = 0
  bo.iskeyword = "@,48-57,_,192-255"
  bo.matchpairs = "(:),{:},[:]"
  bo.nrformats = "bin,hex"
  bo.omnifunc = ""
  bo.completefunc = ""
  bo.spelllang = "en"

  for k, v in pairs(plugin_off) do
    vim.b[b][k] = v
  end
  vim.b[b].wov = true
  pcall(vim.diagnostic.enable, false, { bufnr = b })

  -- Syntax without setting 'filetype': no FileType autocmds means no LSP,
  -- no formatter, no ftplugin indent rules, no spell/wrap from user config.
  local lang = ts_lang[ft]
  local ok = lang and pcall(vim.treesitter.start, b, lang)
  if not ok and ft ~= "text" then
    bo.syntax = ft
  end

  for _, group in ipairs(restore) do
    for _, lhs in ipairs(group[2]) do
      vim.keymap.set(group[1], lhs, lhs, { buffer = b, noremap = true, nowait = true })
    end
  end

  vim.api.nvim_create_autocmd({ "BufEnter", "WinEnter" }, { buffer = b, callback = M.apply_globals })
  vim.api.nvim_create_autocmd({ "BufLeave", "WinLeave", "BufWipeout" }, { buffer = b, callback = M.restore_globals })

  -- Belt and braces: never keep an LSP client on a game buffer.
  vim.api.nvim_create_autocmd("LspAttach", {
    buffer = b,
    callback = function(ev)
      vim.schedule(function()
        pcall(vim.lsp.buf_detach_client, b, ev.data.client_id)
      end)
    end,
  })

  bo.modifiable = opts.modifiable ~= false
  return b
end

--- Window options for a game window.
function M.setup_win(win, opts)
  opts = opts or {}
  local wo = vim.wo[win]
  wo.number = true
  wo.relativenumber = opts.relativenumber ~= false
  wo.wrap = false
  wo.spell = false
  wo.list = false
  wo.scrolloff = 0
  wo.sidescrolloff = 0
  wo.virtualedit = ""
  wo.foldenable = false
  wo.cursorline = opts.cursorline or false
  wo.signcolumn = "no"
  wo.conceallevel = 0
  wo.colorcolumn = ""
  wo.statuscolumn = ""
end

return M
