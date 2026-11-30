-- Talking to a quest giver: a portrait, a few lines of speech (typewriter
-- style, Enter to continue), then the quest offer with Accept / Not now.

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
---@field pages string[] speech
---@field offer { title: string, subtitle: string, trail: table, teach: table, reward: string }
---@field on_accept fun()
---@field on_decline fun()

local function build_speech(giver, text, shown)
  local visible = vim.fn.strcharpart(text, 0, shown)
  local wrapped = M.wrap(visible, WIDTH - TEXT_COL - 2)
  local lines, marks = {}, {}
  local rows = math.max(#giver.portrait, #wrapped + 2, 6)
  for i = 1, rows do
    local p = giver.portrait[i] or ""
    local left = util.pad(" " .. p, TEXT_COL)
    local right = ""
    if i == 1 then
      right = giver.name
      marks[#marks + 1] = { i - 1, #left, #left + #right, "WovTitle" }
    elseif wrapped[i - 2] then
      right = wrapped[i - 2]
    end
    lines[i] = left .. right
    marks[#marks + 1] = { i - 1, 0, #left, "WovZone" }
  end
  return lines, marks
end

local function build_offer(o)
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
  local function para(label, text)
    local wrapped = M.wrap(text, WIDTH - 15)
    for i, l in ipairs(wrapped) do
      add({ { i == 1 and util.pad("  " .. label, 14) or string.rep(" ", 14), "WovMuted" }, { l } })
    end
  end
  add({ { "" } })
  add({ { "  ⚑ QUEST  ", "WovStar" }, { o.title, "WovTitle" } })
  add({ { "  " .. o.subtitle, "WovMuted" } })
  add({ { "" } })
  for _, l in ipairs(M.trail_lines({ "  " }, o.trail, WIDTH - 4)) do
    add(l)
  end
  add({ { "" } })
  local caps = M.keycaps(o.teach.keys or {})
  for i, l in ipairs(caps) do
    add({ { i == 2 and util.pad("  You learn", 14) or string.rep(" ", 14), "WovMuted" }, { l, "WovKey" } })
  end
  add({ { "" } })
  para("Hands", o.teach.hands or "")
  add({ { "" } })
  para("Your job", o.teach.job or "")
  add({ { "" } })
  para("Reward", o.reward)
  add({ { "" } })
  add({
    { "  " },
    { " a ", "WovStar" },
    { " Accept quest     ", "WovTitle" },
    { "q", "WovKey" },
    { " Not now", "WovMuted" },
  })
  add({ { "" } })
  return lines, marks
end

---@param opts wov.DialogOpts
function M.show(opts)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  vim.b[buf].completion = false
  local win
  require("wov.hl").ensure()
  local page, shown = 1, 0
  local timer = vim.uv.new_timer()
  local closed = false

  local function set(lines, marks)
    if not vim.api.nvim_buf_is_valid(buf) then
      return
    end
    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    for _, m in ipairs(marks) do
      vim.api.nvim_buf_set_extmark(buf, ns, m[1], m[2], { end_col = math.min(m[3], #lines[m[1] + 1]), hl_group = m[4] })
    end
    local height = math.min(#lines, vim.o.lines - 4)
    if win and vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_set_config(win, {
        relative = "editor",
        width = WIDTH,
        height = height,
        row = math.max(0, math.floor((vim.o.lines - height) / 2) - 1),
        col = math.floor((vim.o.columns - WIDTH) / 2),
      })
    end
  end

  local function on_offer()
    return page > #opts.pages
  end

  local function render()
    if on_offer() then
      set(build_offer(opts.offer))
      return
    end
    local text = opts.pages[page]
    local lines, marks = build_speech(opts.giver, text, shown)
    local done = shown >= vim.fn.strchars(text)
    lines[#lines + 1] = ""
    lines[#lines + 1] = util.pad("", TEXT_COL) .. (done and "⏎ continue" or "")
    marks[#marks + 1] = { #lines - 1, 0, #lines[#lines], "WovMuted" }
    set(lines, marks)
  end

  local function close()
    if closed then
      return
    end
    closed = true
    timer:stop()
    timer:close()
    if win and vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_close(win, true)
    end
  end

  local function type_on()
    shown = 0
    timer:stop()
    timer:start(
      0,
      18,
      vim.schedule_wrap(function()
        if closed or on_offer() then
          return
        end
        local total = vim.fn.strchars(opts.pages[page])
        shown = math.min(total, shown + 2)
        render()
        if shown >= total then
          timer:stop()
        end
      end)
    )
  end

  local function advance()
    if on_offer() then
      return
    end
    local total = vim.fn.strchars(opts.pages[page])
    if shown < total then
      shown = total
      timer:stop()
    else
      page = page + 1
      if not on_offer() then
        type_on()
      end
    end
    render()
  end

  win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = WIDTH,
    height = 8,
    row = 2,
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

  local function map(lhs, fn)
    vim.keymap.set("n", lhs, fn, { buffer = buf, nowait = true })
  end
  for _, lhs in ipairs({ "<CR>", "<Space>", "j", "l" }) do
    map(lhs, advance)
  end
  map("a", function()
    if not on_offer() then
      page, shown = #opts.pages + 1, 0
      render()
      return
    end
    close()
    vim.schedule(opts.on_accept)
  end)
  map("A", function()
    if on_offer() then
      close()
      vim.schedule(opts.on_accept)
    end
  end)
  for _, lhs in ipairs({ "q", "<Esc>" }) do
    map(lhs, function()
      close()
      vim.schedule(opts.on_decline)
    end)
  end
  vim.api.nvim_create_autocmd("WinLeave", { buffer = buf, once = true, callback = vim.schedule_wrap(close) })

  if #opts.pages == 0 then
    page = 1
  end
  render()
  type_on()
  return close
end

return M
