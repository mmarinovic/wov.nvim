local M = {}

local groups = {
  WovTarget = { fg = "#1a1b26", bg = "#e0af68", bold = true },
  -- The player's cursor during a challenge: cyan, so it never looks like the
  -- orange goal. Needs a terminal that lets Neovim colour the cursor.
  WovCursor = { fg = "#1a1b26", bg = "#7dcfff" },
  WovGoalLabel = { fg = "#e0af68", italic = true },
  WovTargetNext = { fg = "#e0af68", underline = true },
  WovBackdrop = { link = "Normal" },
  WovLantern = { fg = "#e0af68", bold = true },
  WovLanternNext = { fg = "#8a7650" },
  WovCollected = { link = "Comment" },
  WovHud = { link = "StatusLine" },
  WovHudTitle = { link = "Title" },
  WovHudKeys = { link = "DiagnosticOk" },
  WovHudOver = { link = "DiagnosticError" },
  WovHudMuted = { link = "Comment" },
  WovFlash = { link = "DiagnosticWarn" },
  WovDiffLine = { link = "DiffChange" },
  WovDiffText = { link = "DiffText" },
  WovDiffAdd = { link = "DiffAdd" },
  WovDiffDel = { link = "DiffDelete" },
  WovTitle = { link = "Title" },
  WovStar = { fg = "#e0af68", bold = true },
  WovStarEmpty = { link = "Comment" },
  WovMuted = { link = "Comment" },
  WovGood = { link = "DiagnosticOk" },
  WovBad = { link = "DiagnosticError" },
  WovKey = { link = "Special" },
  WovLocked = { link = "Comment" },
  WovXpFull = { fg = "#9ece6a", bold = true },
  WovXpEmpty = { link = "Comment" },
  WovZone = { link = "Function" },
  WovBorder = { link = "FloatBorder" },
  WovTree = { fg = "#5f8f4e" },
  WovGround = { fg = "#6b5d4a" },
}

function M.setup()
  for name, spec in pairs(groups) do
    spec = vim.tbl_extend("force", { default = true }, spec)
    vim.api.nvim_set_hl(0, name, spec)
  end
end

local did = false
function M.ensure()
  if did then
    return
  end
  did = true
  M.setup()
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("wov_hl", { clear = true }),
    callback = M.setup,
  })
end

return M
