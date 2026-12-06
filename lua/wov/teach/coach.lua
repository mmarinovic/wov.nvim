-- The coach reads the keys you actually pressed and points at the exact waste:
-- "jjjj (4 keys) → 4j (2)", "⎋ in normal mode does nothing", and the tools
-- the par run used that you didn't. Pure: works on the key log alone.

local explain = require("wov.teach.explain")
local util = require("wov.util")

local M = {}

---@class wov.Finding
---@field kind "waste"|"habit"|"new"
---@field you? string what you pressed, pretty
---@field better? string what to press instead, pretty
---@field saves? integer keys saved
---@field why string
---@field runs? integer how many runs were merged into this one
---@field biggest? integer the savings of the biggest of them
---@field cmd? string the repeated command

-- Commands that take a count to mean "do it n times".
local COUNTABLE = {}
for _, k in ipairs({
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
  "}",
  "{",
  ")",
  "(",
  "n",
  "N",
  ";",
  ",",
  "+",
  "-",
  "<CR>",
  "<Space>",
  "<BS>",
  "<Left>",
  "<Right>",
  "<Up>",
  "<Down>",
  "x",
  "X",
  "dd",
  "yy",
  ">>",
  "<<",
  "u",
  "<C-r>",
  "p",
  "P",
  "J",
  "~",
  "<C-a>",
  "<C-x>",
  "<C-d>",
  "<C-u>",
  "<C-e>",
  "<C-y>",
}) do
  COUNTABLE[k] = true
end

local ARROWS = { ["<Left>"] = "h", ["<Right>"] = "l", ["<Up>"] = "k", ["<Down>"] = "j" }

-- Better ideas for long runs, beyond the count.
local LONG_RUN = {
  h = { 4, "or F{char} to land on a letter" },
  l = { 4, "or f{char} to land on a letter" },
  j = { 5, "relative numbers show the count" },
  k = { 5, "relative numbers show the count" },
  w = { 4, "or f{char} straight to it" },
  b = { 4, "or F{char} straight to it" },
  x = { 4, "or dw / de for a whole word" },
}

--- "jjjjjjjj" reads worse than "j×8" past a handful.
local function run_text(keys, r)
  local p = explain.pretty(keys)
  if r * util.width(p) <= 6 then
    return p:rep(r)
  end
  return p .. "×" .. r
end

--- Findings for one run, most useful first.
---@param log string[]|string the keys pressed (a wov.Counter log)
---@param par_solution? string|string[] the par solution, for "new tools"
---@param limit? integer at most this many findings (default 3)
---@param forbidden? string[] keys blocked in this challenge
---@return wov.Finding[]
function M.analyze(log, par_solution, limit, forbidden)
  local blocked = {}
  for _, k in ipairs(forbidden or {}) do
    blocked[k] = true
  end
  local steps = explain.parse(type(log) == "table" and table.concat(log) or log)
  local waste, habits = {}, {}

  -- Runs of the same countable command: jjjj → 4j.
  local i = 1
  while i <= #steps do
    local s = steps[i]
    local r = 1
    if COUNTABLE[s.head] and not s.count and s.keys == s.head then
      while steps[i + r] and steps[i + r].keys == s.keys and not steps[i + r].count do
        r = r + 1
      end
    end
    if blocked[s.head] then
      waste[#waste + 1] = {
        kind = "waste",
        you = run_text(s.keys, r),
        saves = r * s.n,
        why = explain.pretty(s.head) .. " is blocked here: " .. (r * s.n == 1 and "it" or "they") .. " did nothing",
      }
    elseif r >= 2 then
      local you = r * s.n
      local base = ARROWS[s.head] or s.head
      local better = r .. base
      local cost = util.count_keys(better)
      if cost < you then
        local long = LONG_RUN[base]
        local why = (long and r >= long[1]) and long[2] or "one count instead of repeats"
        waste[#waste + 1] = {
          kind = "waste",
          cmd = base,
          you = run_text(s.keys, r),
          better = explain.pretty(better),
          saves = you - cost,
          why = why,
        }
      end
    end
    i = i + r
  end

  -- Esc in normal mode.
  local idle = 0
  for _, s in ipairs(steps) do
    if s.kind == "noop" and s.head == "<Esc>" then
      idle = idle + 1
    end
  end
  if idle > 0 then
    waste[#waste + 1] = {
      kind = "waste",
      you = run_text("<Esc>", idle),
      saves = idle,
      why = "already in normal mode: ⎋ does nothing there",
    }
  end

  -- Habits: arrows, backspacing a word away.
  local arrows = 0
  for _, s in ipairs(steps) do
    if ARROWS[s.head] then
      arrows = arrows + 1
    end
    local typed = s.typed or ""
    if typed:find("[←→↑↓]") then
      arrows = arrows + 1
    end
    local bs = 0
    -- "⌫" is three bytes: count runs of the whole character, not its last byte.
    for run in typed:gsub("⌫", "\1"):gmatch("\1+") do
      bs = math.max(bs, #run)
    end
    if bs >= 3 then
      habits[#habits + 1] = {
        kind = "habit",
        you = "⌫×" .. bs,
        better = "⌃w",
        why = "⌃w erases the word before the cursor",
      }
    end
  end
  if arrows > 0 then
    habits[#habits + 1] = {
      kind = "habit",
      you = "←↓↑→",
      better = "hjkl",
      why = "arrows pull your hand off the home row",
    }
  end

  -- Several runs of one command: one finding, the biggest run, all savings.
  local by, merged = {}, {}
  for _, f in ipairs(waste) do
    local key = f.cmd or f.why
    local seen = by[key]
    if seen then
      seen.runs = seen.runs + 1
      seen.saves = seen.saves + f.saves
      if f.saves > seen.biggest then
        seen.you, seen.better, seen.why, seen.biggest = f.you, f.better, f.why, f.saves
      end
    else
      f.runs, f.biggest = 1, f.saves
      by[key] = f
      merged[#merged + 1] = f
    end
  end
  waste = merged
  for _, f in ipairs(waste) do
    if f.runs > 1 and f.better then
      f.why = f.runs .. " runs like this; " .. f.why
    end
    f.runs, f.biggest, f.cmd = nil, nil, nil
  end
  table.sort(waste, function(a, b)
    return a.saves > b.saves
  end)
  local out = {}
  for _, f in ipairs(waste) do
    out[#out + 1] = f
  end
  for _, f in ipairs(habits) do
    out[#out + 1] = f
  end

  -- What the par run used that you didn't.
  if par_solution then
    local used = {}
    for _, s in ipairs(steps) do
      used[s.head] = true
    end
    local basic = { h = true, j = true, k = true, l = true, ["<Esc>"] = true }
    for _, s in ipairs(explain.parse(par_solution)) do
      if not used[s.head] and not basic[s.head] and s.text ~= "" then
        used[s.head] = true
        local text = s.text:gsub(" → .*$", "")
        out[#out + 1] = { kind = "new", better = explain.pretty(s.typed and s.head or s.keys), why = text }
        break
      end
    end
  end

  limit = limit or 3
  while #out > limit do
    table.remove(out)
  end
  return out
end

return M
