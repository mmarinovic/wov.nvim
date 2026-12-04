-- Talking to a quest giver: one window with the quest's description,
-- objective and reward, and Accept / Decline.

local float = require("wov.ui.float")
local util = require("wov.util")

local M = {}

local WIDTH = 66
local TEXT_COL = 14

local function keycap_width(k)
  return math.max(util.width(k[1]) + 2, util.width(k[2] or ""), 3)
end

--- Keycap drawing: { {"h","←"}, {"12l","12 →"} } -> lines.
function M.keycaps(keys)
  local top, mid, bot, lab = {}, {}, {}, {}
  for _, k in ipairs(keys) do
    local w = keycap_width(k)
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

---@class wov.DialogOpts
---@field giver { name: string, portrait: string[] }
---@field pages string[] what the giver says, shown as one paragraph
---@field offer { title: string, subtitle: string, teach: table, reward: string, code?: string[], status?: table, accept_label?: string, decline_label?: string }
---@field extra? { key: string, label: string, fn: fun(close: fun()) }[] more buttons
---@field on_accept fun()
---@field on_decline fun()

--- One page, like a quest window in an MMO: who is talking, the quest name,
--- a paragraph of description, then Objective, Keys, Tip and Reward.
local function build(opts)
  local o, giver = opts.offer, opts.giver
  local lines = {}
  local function add(l)
    lines[#lines + 1] = l
  end
  local function para(label, text, group)
    if not text or text == "" then
      return
    end
    for i, l in ipairs(util.wrap(text, WIDTH - 15)) do
      add({ { i == 1 and util.pad("  " .. label, TEXT_COL) or string.rep(" ", TEXT_COL), "WovMuted" }, { l, group } })
    end
    add("")
  end

  local portrait = giver.portrait or {}
  local head = {
    { { giver.name, "WovZone" } },
    { { "" } },
    { { "⚑ ", "WovStar" }, { o.title, "WovTitle" } },
    { { o.subtitle, "WovMuted" } },
  }
  add("")
  for i = 1, math.max(#portrait, #head) do
    local row = { { util.pad(" " .. (portrait[i] or ""), TEXT_COL), "WovZone" } }
    vim.list_extend(row, head[i] or {})
    add(row)
  end
  add("")

  for _, l in ipairs(util.wrap(table.concat(opts.pages or {}, " "), WIDTH - 4)) do
    add({ { "  " .. l } })
  end
  add("")

  para("Objective", o.teach.job, "WovTitle")
  -- Wrap keycaps onto more rows when long keys don't fit side by side.
  local rows, row, used = {}, {}, 0
  for _, k in ipairs(o.teach.keys or {}) do
    local w = keycap_width(k) + 3
    if used + w > WIDTH - TEXT_COL and #row > 0 then
      rows[#rows + 1], row, used = row, {}, 0
    end
    row[#row + 1], used = k, used + w
  end
  rows[#rows + 1] = #row > 0 and row or nil
  for ri, keys in ipairs(rows) do
    for i, l in ipairs(M.keycaps(keys)) do
      add({
        { ri == 1 and i == 2 and util.pad("  Keys", TEXT_COL) or string.rep(" ", TEXT_COL), "WovMuted" },
        { l, "WovKey" },
      })
    end
  end
  if #rows > 0 then
    add("")
  end
  if o.code then
    for i, l in ipairs(o.code) do
      add({ { i == 1 and util.pad("  Code", TEXT_COL) or string.rep(" ", TEXT_COL), "WovMuted" }, { l, "WovKey" } })
    end
    add("")
  end
  para("Tip", o.teach.hands)
  para("Reward", o.reward, "WovStar")
  if o.status then
    add(vim.list_extend({ { util.pad("  Progress", TEXT_COL), "WovMuted" } }, o.status))
    add("")
  end

  local buttons = {
    { "  " },
    { " a ", "WovStar" },
    { " " .. (o.accept_label or "Accept") .. "     ", "WovTitle" },
  }
  for _, x in ipairs(opts.extra or {}) do
    vim.list_extend(buttons, { { " " .. x.key .. " ", "WovKey" }, { " " .. x.label .. "     ", "WovMuted" } })
  end
  vim.list_extend(buttons, { { " d ", "WovKey" }, { " " .. (o.decline_label or "Decline"), "WovMuted" } })
  add(buttons)
  add("")
  return lines
end

---@param opts wov.DialogOpts
function M.show(opts)
  local function accept(close)
    close()
    vim.schedule(opts.on_accept)
  end
  local function decline(close)
    close()
    vim.schedule(opts.on_decline)
  end
  local keys = {
    a = accept,
    A = accept,
    ["<CR>"] = accept,
    d = decline,
    q = decline,
    ["<Esc>"] = decline,
  }
  for _, x in ipairs(opts.extra or {}) do
    keys[x.key] = x.fn
  end
  local _, _, close = float.open(build(opts), {
    title = opts.offer.subtitle,
    fixed_width = WIDTH,
    backdrop = true,
    keys = keys,
  })
  return close
end

return M
