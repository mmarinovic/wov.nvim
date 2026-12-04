-- Helpers for writing challenge content.
--
-- Text is written with two markers that are stripped before play:
--   ▮  the start cursor (placed before the character it sits on)
--   ◎  a move target (several allowed, collected in order)
-- Go text is written with 4-space indents and converted to tabs.

local util = require("wov.util")

local M = {}

M.CURSOR = "▮"
M.TARGET = "◎"

M.ARROWS = { "<Left>", "<Right>", "<Up>", "<Down>" }
M.NAV = { "<Left>", "<Right>", "<Up>", "<Down>", "<Home>", "<End>", "<PageUp>", "<PageDown>" }
M.NAV_DEL = { "<Left>", "<Right>", "<Up>", "<Down>", "<Home>", "<End>", "<PageUp>", "<PageDown>", "<Del>" }
M.DIGITS = { "1", "2", "3", "4", "5", "6", "7", "8", "9" }

local function split(text)
  text = text:gsub("\n$", "")
  return vim.split(text, "\n", { plain = true })
end

local function tabify(lines)
  for i, l in ipairs(lines) do
    local lead = l:match("^ *")
    local tabs = math.floor(#lead / 4)
    lines[i] = string.rep("\t", tabs) .. l:sub(tabs * 4 + 1)
  end
  return lines
end

--- Parse marked-up text into plain lines, cursor and targets.
---@return string[] lines, integer[]? cursor, integer[][] targets
function M.parse(text, ft)
  local lines = split(text)
  if ft == "go" then
    tabify(lines)
  end
  local cursor, targets = nil, {}
  for r, line in ipairs(lines) do
    local out, i = {}, 1
    while i <= #line do
      if line:sub(i, i + #M.CURSOR - 1) == M.CURSOR then
        cursor = { r, #table.concat(out) }
        i = i + #M.CURSOR
      elseif line:sub(i, i + #M.TARGET - 1) == M.TARGET then
        targets[#targets + 1] = { r, #table.concat(out) }
        i = i + #M.TARGET
      else
        out[#out + 1] = line:sub(i, i)
        i = i + 1
      end
    end
    lines[r] = table.concat(out)
  end
  return lines, cursor, targets
end

---@class wov.Challenge
---@field id string
---@field kind "move"|"edit"
---@field ft string
---@field start string[]
---@field cursor integer[]
---@field target integer[]|integer[][]|string[]
---@field par integer
---@field solution string|string[]
---@field hint? string
---@field goal? string
---@field forbid? string[]
---@field forbid_normal? string[] keys blocked in normal mode only
---@field time_limit? number
---@field time? number seconds for the "fast" star
---@field dynamic? boolean the target is a motion, resolved when mounted
---@field topline? integer first visible line at the start
---@field scrolloff? integer 'scrolloff' while playing
---@field mark? "highlight" light up the target character itself (code pages)

local function build(kind, spec, lines, cursor, target)
  return {
    id = spec.id,
    kind = kind,
    ft = spec.ft or "text",
    start = lines,
    cursor = cursor,
    target = target,
    par = spec.par or (spec.solution and util.count_keys(spec.solution)),
    solution = spec.solution,
    hint = spec.hint,
    goal = spec.goal,
    forbid = spec.forbid,
    forbid_normal = spec.forbid_normal,
    time_limit = spec.time_limit,
    time = spec.time,
  }
end

--- A move challenge. `text` holds ▮ and one or more ◎.
--- For several targets, `solution` is a list with one segment per target.
function M.move(spec)
  local lines, cursor, targets = M.parse(spec.text, spec.ft)
  assert(cursor, spec.id .. ": no cursor marker")
  -- `target_motion` (e.g. "H", "L", "<C-d>") makes a window-relative target:
  -- it is found at mount time by running that motion from the start.
  if spec.target_motion then
    targets = { spec.target_motion }
  end
  assert(#targets > 0, spec.id .. ": no target marker")
  local ch = build("move", spec, lines, cursor, #targets == 1 and targets[1] or targets)
  ch.dynamic = spec.target_motion ~= nil
  ch.topline = spec.topline
  return ch
end

--- An edit challenge. `text` holds ▮; `want` is the target text.
function M.edit(spec)
  local lines, cursor = M.parse(spec.text, spec.ft)
  assert(cursor, spec.id .. ": no cursor marker")
  local want = M.parse(spec.want, spec.ft)
  return build("edit", spec, lines, cursor, want)
end

--- Positional shorthand for M.edit:
---   D.e(id, ft, text, want, solution, par, hint[, extra])
---   D.e(id, ft, text, want, solution, hint[, extra]) -- par = solution key count
function M.e(id, ft, text, want, solution, par, hint, extra)
  if type(par) ~= "number" then
    par, hint, extra = nil, par, hint
  end
  local spec = { id = id, ft = ft, text = text, want = want, solution = solution, par = par, hint = hint }
  for k, v in pairs(extra or {}) do
    spec[k] = v
  end
  return M.edit(spec)
end

return M
