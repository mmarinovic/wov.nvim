-- Live difference highlighting between the player's buffer and the target.

local M = {}

local ns = vim.api.nvim_create_namespace("wov_diff")
M.ns = ns

local text_diff = (vim.text and vim.text.diff) or vim.diff

local function span(a, b)
  local p = 0
  local max = math.min(#a, #b)
  while p < max and a:byte(p + 1) == b:byte(p + 1) do
    p = p + 1
  end
  local s = 0
  while s < max - p and a:byte(#a - s) == b:byte(#b - s) do
    s = s + 1
  end
  return p, #a - s, #b - s -- 0-based start, exclusive ends for a and b
end

local function line_hl(buf, row, group)
  vim.api.nvim_buf_set_extmark(buf, ns, row, 0, { line_hl_group = group, priority = 100 })
end

local function text_hl(buf, row, s, e, len, group)
  if e <= s then
    -- Pure insertion/deletion point: mark one cell so it is visible.
    s = math.min(s, math.max(len - 1, 0))
    e = math.min(s + 1, len)
    if e <= s then
      return
    end
  end
  vim.api.nvim_buf_set_extmark(buf, ns, row, s, { end_col = e, hl_group = group, priority = 200 })
end

--- Highlight differences. `pbuf` is the player buffer, `tbuf` the target.
function M.render(pbuf, tbuf)
  local a = vim.api.nvim_buf_get_lines(pbuf, 0, -1, false)
  local b = vim.api.nvim_buf_get_lines(tbuf, 0, -1, false)
  vim.api.nvim_buf_clear_namespace(pbuf, ns, 0, -1)
  vim.api.nvim_buf_clear_namespace(tbuf, ns, 0, -1)
  local hunks = text_diff(table.concat(a, "\n") .. "\n", table.concat(b, "\n") .. "\n", { result_type = "indices" })
  ---@cast hunks integer[][]
  for _, h in ipairs(hunks) do
    local sa, ca, sb, cb = h[1], h[2], h[3], h[4]
    local paired = math.min(ca, cb)
    for i = 0, paired - 1 do
      local ra, rb = sa + i - 1, sb + i - 1
      local la, lb = a[ra + 1], b[rb + 1]
      local p, ea, eb = span(la, lb)
      line_hl(pbuf, ra, "WovDiffLine")
      line_hl(tbuf, rb, "WovDiffLine")
      text_hl(pbuf, ra, p, ea, #la, "WovDiffDel")
      text_hl(tbuf, rb, p, eb, #lb, "WovDiffText")
    end
    for i = paired, ca - 1 do
      line_hl(pbuf, sa + i - 1, "WovDiffDel")
    end
    for i = paired, cb - 1 do
      line_hl(tbuf, sb + i - 1, "WovDiffAdd")
    end
    if ca == 0 and cb > 0 and #a > 0 then
      -- Lines missing in the player buffer: mark where they go.
      local row = math.min(math.max(sa - 1, 0), #a - 1)
      vim.api.nvim_buf_set_extmark(pbuf, ns, row, 0, {
        virt_text = { { string.format(" ⟵ %d line%s missing", cb, cb > 1 and "s" or ""), "WovFlash" } },
        virt_text_pos = "eol",
      })
    end
  end
  return #hunks
end

function M.clear(buf)
  if vim.api.nvim_buf_is_valid(buf) then
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  end
end

return M
