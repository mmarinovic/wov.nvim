-- Talking to a quest giver: one window with the quest's description,
-- objective and reward, and Accept / Decline.

local util = require("wov.util")

local M = {}

local ns = vim.api.nvim_create_namespace("wov_dialog")
local WIDTH = 66
local TEXT_COL = 14

--- Word-wrap `text` to `width` display cells.
function M.wrap(text, width)
  local lines, cur = {}, ""
  for word in text:gmatch("%S+") do
    if cur == "" then
      cur = word
    elseif util.width(cur) + 1 + util.width(word) <= width then
      cur = cur .. " " .. word
    else
      lines[#lines + 1] = cur
      cur = word
    end
  end
  if cur ~= "" then
    lines[#lines + 1] = cur
  end
  return lines
end

--- Keycap drawing: { {"h","←"}, {"12l","12 →"} } -> lines.
function M.keycaps(keys)
  local top, mid, bot, lab = {}, {}, {}, {}
  for _, k in ipairs(keys) do
    local w = math.max(util.width(k[1]) + 2, util.width(k[2] or "") + 0, 3)
    local function center(s)
      local left = math.floor((w - util.width(s)) / 2)
      return string.rep(" ", left) .. s .. string.rep(" ", w - left - util.width(s))
    end
    top[#top + 1] = "┌" .. string.rep("─", w) .. "┐"
    mid[#mid + 1] = "│" .. center(k[1]) .. "│"
    bot[#bot + 1] = "└" .. string.rep("─", w) .. "┘"
    lab[#lab + 1] = " " .. center(k[2] or "") .. " "
  end
  return { table.concat(top, " "), table.concat(mid, " "), table.concat(bot, " "), table.concat(lab, " ") }
end

--- The trail through a zone: done ✓, current ◉, later ○, boss ☠.
---@param zone wov.Zone
---@param at integer|"boss" the quest being offered or played
---@param done fun(qi: integer): boolean
function M.trail(zone, at, done)
  local chunks = {}
  for qi, q in ipairs(zone.quests) do
    local name = q.name:gsub("^The ", "")
    local mark, group
    if qi == at then
      mark, group = "◉", "WovStar"
    elseif done(qi) then
      mark, group = "✓", "WovGood"
    else
      mark, group = "○", "WovMuted"
    end
    chunks[#chunks + 1] = { mark .. " " .. name, group }
    chunks[#chunks + 1] = { " ─ ", "WovMuted" }
  end
  local boss = zone.boss.name:gsub(",.*", ""):gsub("^The ", "")
  chunks[#chunks + 1] = { "☠ " .. boss, at == "boss" and "WovBad" or "WovMuted" }
  return chunks
end

--- Lay out a trail on as many lines as it needs. `prefix` starts the first
--- line; later lines are indented to the same width. Breaks only between
--- stops, so a quest name never splits.
function M.trail_lines(prefix, chunks, width)
  local indent = string.rep(" ", util.width(prefix[1]))
  local lines, line, used = {}, { prefix }, util.width(prefix[1])
  local i = 1
  while i <= #chunks do
    local stop, sep = chunks[i], chunks[i + 1]
    local w = util.width(stop[1]) + (sep and util.width(sep[1]) or 0)
    if used + w > width and #line > 1 then
      lines[#lines + 1] = line
      line, used = { { indent } }, #indent
    end
    line[#line + 1] = stop
    if sep then
      line[#line + 1] = sep
    end
    used = used + w
    i = i + 2
  end
  lines[#lines + 1] = line
  return lines
end

---@class wov.DialogOpts
---@field giver { name: string, portrait: string[] }
---@field pages string[] what the giver says, shown as one paragraph
---@field offer { title: string, subtitle: string, teach: table, reward: string, code?: string[], status?: table, accept_label?: string, decline_label?: string }
---@field extra? { key: string, label: string, fn: fun(close: fun()) }[] more buttons
---@field on_accept fun()
---@field on_decline fun()

--- One page, like a quest window in an MMO: who is talking, the quest name,
--- a paragraph of description, then Objective, Keys, Tip and Reward.
local function build(o, giver, pages)
  local lines, marks = {}, {}
  local function add(chunks)
    local s, col = {}, 0
    for _, c in ipairs(chunks) do
      s[#s + 1] = c[1]
      if c[2] then
        marks[#marks + 1] = { #lines, col, col + #c[1], c[2] }
      end
      col = col + #c[1]
    end
    lines[#lines + 1] = table.concat(s)
  end
  local function para(label, text, group)
    if not text or text == "" then
      return
    end
    for i, l in ipairs(M.wrap(text, WIDTH - 15)) do
      add({ { i == 1 and util.pad("  " .. label, 14) or string.rep(" ", 14), "WovMuted" }, { l, group } })
    end
    add({ { "" } })
  end

  -- Portrait on the left, name and quest title beside it.
  local portrait = giver.portrait or {}
  local head = {
    { { giver.name, "WovZone" } },
    { { "" } },
    { { "⚑ ", "WovStar" }, { o.title, "WovTitle" } },
    { { o.subtitle, "WovMuted" } },
  }
  add({ { "" } })
  for i = 1, math.max(#portrait, #head) do
    local left = util.pad(" " .. (portrait[i] or ""), TEXT_COL)
    local row = { { left, "WovZone" } }
    for _, c in ipairs(head[i] or {}) do
      row[#row + 1] = c
    end
    add(row)
  end
  add({ { "" } })

  for _, l in ipairs(M.wrap(table.concat(pages or {}, " "), WIDTH - 4)) do
    add({ { "  " .. l } })
  end
  add({ { "" } })

  para("Objective", o.teach.job, "WovTitle")
  -- Keycaps, wrapped onto more rows when long keys don't fit side by side.
  local rows, row, used = {}, {}, 0
  for _, k in ipairs(o.teach.keys or {}) do
    local w = math.max(util.width(k[1]) + 2, util.width(k[2] or ""), 3) + 3
    if used + w > WIDTH - 14 and #row > 0 then
      rows[#rows + 1], row, used = row, {}, 0
    end
    row[#row + 1], used = k, used + w
  end
  rows[#rows + 1] = #row > 0 and row or nil
  for ri, keys in ipairs(rows) do
    for i, l in ipairs(M.keycaps(keys)) do
      add({ { ri == 1 and i == 2 and util.pad("  Keys", 14) or string.rep(" ", 14), "WovMuted" }, { l, "WovKey" } })
    end
  end
  if #rows > 0 then
    add({ { "" } })
  end
  if o.code then
    for i, l in ipairs(o.code) do
      add({ { i == 1 and util.pad("  Code", 14) or string.rep(" ", 14), "WovMuted" }, { l, "WovKey" } })
    end
    add({ { "" } })
  end
  para("Tip", o.teach.hands)
  para("Reward", o.reward, "WovStar")
  if o.status then
    add(vim.list_extend({ { util.pad("  Progress", 14), "WovMuted" } }, o.status))
    add({ { "" } })
  end
  local buttons = {
    { "  " },
    { " a ", "WovStar" },
    { " " .. (o.accept_label or "Accept") .. "     ", "WovTitle" },
  }
  for _, x in ipairs(o.extra or {}) do
    vim.list_extend(buttons, { { " " .. x.key .. " ", "WovKey" }, { " " .. x.label .. "     ", "WovMuted" } })
  end
  vim.list_extend(buttons, { { " d ", "WovKey" }, { " " .. (o.decline_label or "Decline"), "WovMuted" } })
  add(buttons)
  add({ { "" } })
  return lines, marks
end

---@param opts wov.DialogOpts
function M.show(opts)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  vim.b[buf].completion = false
  require("wov.hl").ensure()
  local closed = false

  opts.offer.extra = opts.extra
  local lines, marks = build(opts.offer, opts.giver, opts.pages)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  for _, m in ipairs(marks) do
    vim.api.nvim_buf_set_extmark(buf, ns, m[1], m[2], { end_col = math.min(m[3], #lines[m[1] + 1]), hl_group = m[4] })
  end
  local height = math.min(#lines, vim.o.lines - 4)
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = WIDTH,
    height = height,
    row = math.max(0, math.floor((vim.o.lines - height) / 2) - 1),
    col = math.floor((vim.o.columns - WIDTH) / 2),
    style = "minimal",
    border = "rounded",
    title = " " .. opts.offer.subtitle .. " ",
    title_pos = "center",
    zindex = 60,
  })
  vim.wo[win].wrap = false
  vim.wo[win].cursorline = false
  vim.wo[win].winhighlight = "NormalFloat:NormalFloat,FloatBorder:WovBorder"
  require("wov.ui.backdrop").hold_for(win)

  local function close()
    if closed then
      return
    end
    closed = true
    if vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_close(win, true)
    end
  end
  local function map(lhs, fn)
    vim.keymap.set("n", lhs, fn, { buffer = buf, nowait = true })
  end
  for _, lhs in ipairs({ "a", "A", "<CR>" }) do
    map(lhs, function()
      close()
      vim.schedule(opts.on_accept)
    end)
  end
  for _, lhs in ipairs({ "d", "q", "<Esc>" }) do
    map(lhs, function()
      close()
      vim.schedule(opts.on_decline)
    end)
  end
  for _, x in ipairs(opts.extra or {}) do
    map(x.key, function()
      x.fn(close)
    end)
  end
  vim.api.nvim_create_autocmd("WinLeave", { buffer = buf, once = true, callback = vim.schedule_wrap(close) })
  return close
end

return M
