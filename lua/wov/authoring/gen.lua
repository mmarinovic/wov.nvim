-- Helpers for generated challenges (side quests). A generator gets a random
-- function and returns challenges whose solution and par come either from
-- construction (edits) or from the solver (moves).

local solver = require("wov.authoring.solver")
local util = require("wov.util")

local M = {}

function M.pick(rand, list)
  return list[rand(1, #list)]
end

--- n distinct items from list.
function M.sample(rand, list, n)
  local idx = util.shuffle(vim.fn.range(1, #list), rand)
  local out = {}
  for i = 1, math.min(n, #list) do
    out[i] = list[idx[i]]
  end
  return out
end

local function word_cols(line, at_end)
  local cols, i = {}, 1
  while i <= #line do
    local s, e = line:find("^[%w_]+", i)
    if not s then
      s, e = line:find("^[^%w_%s]+", i)
    end
    if s then
      cols[#cols + 1] = (at_end and e or s) - 1
      i = e + 1
    else
      i = i + 1
    end
  end
  return cols
end

--- Byte columns where words start in `line` (keyword runs or punctuation runs).
function M.word_starts(line)
  return word_cols(line, false)
end

--- Byte columns where words end.
function M.word_ends(line)
  return word_cols(line, true)
end

--- Alphabetic words in `line` as { col, word } (0-based byte column).
function M.words(line)
  local out = {}
  for s, w in line:gmatch("()(%a+)") do
    out[#out + 1] = { col = s - 1, word = w }
  end
  return out
end

--- True when `a` and `b` share neither their first nor their last letter.
function M.differ_ends(a, b)
  return a:sub(1, 1):lower() ~= b:sub(1, 1):lower() and a:sub(-1):lower() ~= b:sub(-1):lower()
end

--- Build a move challenge and let the solver set solution and par.
---@param spec { id: string, ft?: string, lines: string[], cursor: integer[], targets: integer[][], motions: string[], counts?: boolean, forbid?: string[], forbid_normal?: string[], hint?: string, goal?: string, time_limit?: number, slack?: integer }
function M.move(spec)
  local ch = {
    id = spec.id,
    kind = "move",
    ft = spec.ft or "text",
    start = spec.lines,
    cursor = spec.cursor,
    target = #spec.targets == 1 and spec.targets[1] or spec.targets,
    par = 1,
    solution = "",
    hint = spec.hint,
    goal = spec.goal,
    forbid = spec.forbid,
    forbid_normal = spec.forbid_normal,
    time_limit = spec.time_limit,
  }
  local total, segs = solver.solve(ch, solver.expand(spec.motions, spec.counts))
  if not total or not segs then
    return nil
  end
  ch.solution = #segs == 1 and segs[1] or segs
  ch.par = total + (spec.slack or 0)
  return ch
end

--- Edit challenge with a known solution.
---@param spec { id: string, ft?: string, lines: string[], cursor: integer[], want: string[], solution: string|string[], par?: integer, hint?: string, goal?: string, forbid?: string[], forbid_normal?: string[], time_limit?: number }
function M.edit(spec)
  return {
    id = spec.id,
    kind = "edit",
    ft = spec.ft or "text",
    start = spec.lines,
    cursor = spec.cursor,
    target = spec.want,
    solution = spec.solution,
    par = spec.par or util.count_keys(spec.solution),
    hint = spec.hint,
    goal = spec.goal,
    forbid = spec.forbid,
    forbid_normal = spec.forbid_normal,
    time_limit = spec.time_limit,
  }
end

--- Run `make` up to `tries` times until it returns a challenge.
function M.retry(tries, make)
  for _ = 1, tries do
    local ch = make()
    if ch then
      return ch
    end
  end
end

return M
