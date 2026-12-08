-- Practice on your own code: :WoV here copies the code around your cursor
-- into a scratch game buffer (your file is never touched) and builds a tour
-- through it: moves, and edits a day of real work is made of (rename a word,
-- delete a line, rewrite what's inside ( ) or " "). Each challenge starts
-- where the last one ended.
-- Par comes from a pure-Lua model of Vim's motions (fast enough for a whole
-- file), and every solution is replayed in real Neovim before you see it.

local gen = require("wov.authoring.gen")
local model = require("wov.authoring.model")
local solver = require("wov.authoring.solver")
local util = require("wov.util")

local M = {}

M.ROUNDS = 6 -- challenges per tour
M.ABOVE, M.BELOW = 6, 14 -- lines of context taken around the cursor
M.REACH = 7 -- the farthest a target sits from the last one, in lines

-- The motions par may use.
local BASE = { "0", "^", "$", "{", "}", "ge", "gE", ";", "," }
local COUNTED = solver.expand({ "h", "j", "k", "l", "w", "b", "e", "W", "B", "E" }, true, 9)

M.SKILLS = 'w b e  W B E  f F t T  0 ^ $  { }  cw ciw ci( ci"  dd'

--- f/F/t/T to every character on the target's line: the last hop is
--- usually one of these, and they only matter on that line.
---@param line string
---@return string[]
local function finds(line)
  local seen, out = {}, {}
  for c in line:gmatch("%S") do
    if not seen[c] and c ~= "<" and c:match("^[%w%p]$") then
      seen[c] = true
      for _, f in ipairs({ "f", "F", "t", "T" }) do
        out[#out + 1] = f .. c
      end
    end
  end
  return out
end

--- The code to practise on: up to ABOVE lines above the cursor and BELOW
--- below, tabs expanded so columns read the same everywhere, trailing
--- spaces dropped. Returns nil when there's too little to work with.
---@param buf integer
---@param row integer 1-based cursor line
---@return { lines: string[], ft: string, name: string }?, string? problem
function M.source(buf, row)
  local total = vim.api.nvim_buf_line_count(buf)
  local first = math.max(1, row - M.ABOVE)
  local last = math.min(total, first + M.ABOVE + M.BELOW)
  local ts = vim.bo[buf].tabstop
  local lines = {}
  for _, l in ipairs(vim.api.nvim_buf_get_lines(buf, first - 1, last, false)) do
    l = l:gsub("\t", string.rep(" ", ts)):gsub("%s+$", "")
    lines[#lines + 1] = l
  end
  local words = 0
  for _, l in ipairs(lines) do
    words = words + #gen.word_starts(l)
  end
  if words < 12 then
    return nil, "too little text here. Open a file with some code or prose in it."
  end
  local name = vim.api.nvim_buf_get_name(buf)
  return {
    lines = lines,
    ft = vim.bo[buf].filetype ~= "" and vim.bo[buf].filetype or "text",
    name = name ~= "" and vim.fn.fnamemodify(name, ":t") or "[No Name]",
  }
end

--- Places worth landing on: starts and ends of words, skipping the dull
--- ones (very first column, single punctuation in a long run).
---@param lines string[]
---@return integer[][] { row, col } 1-based rows, 0-based byte columns
local function spots(lines)
  local out = {}
  for r, l in ipairs(lines) do
    local seen = {}
    for _, c in ipairs(util.concat(gen.word_starts(l), gen.word_ends(l))) do
      if not seen[c] and l:sub(c + 1, c + 1):match("%w") then
        seen[c] = true
        out[#out + 1] = { r, c }
      end
    end
  end
  return out
end

-- Language keywords: renaming `local` to `vim` teaches nothing.
local KEYWORDS = {}
for w in
  ([[and break const continue class def do else elseif end export false
  fn for from func function go if import in interface let local match mod nil
  not null or package pub return self struct then this true type use var void
  while with async await enum impl static public private]]):gmatch("%a+")
do
  KEYWORDS[w] = true
end

--- Identifiers worth renaming: { row, col, word }, 3+ characters, no
--- keywords.
local function words_of(lines)
  local out = {}
  for r, l in ipairs(lines) do
    for c, w in l:gmatch("()([%a_][%w_]*)") do
      if #w >= 3 and not KEYWORDS[w] and (c == 1 or not l:sub(c - 1, c - 1):match("[%w_]")) then
        out[#out + 1] = { r, c - 1, w }
      end
    end
  end
  return out
end

--- What sits between ( ) or " " on a line: { row, open col, close col, kind }.
--- Only simple cases: no nesting, something inside, one pair of quotes.
local function pairs_of(lines)
  local out = {}
  for r, l in ipairs(lines) do
    for o, inner, cl in l:gmatch("()%(([^()]*)()%)") do
      if inner:find("%S") then
        out[#out + 1] = { r, o - 1, cl - 1, "(" }
      end
    end
    local q1, q2 = l:find('"'), select(2, l:gsub('"', ""))
    if q1 and q2 == 2 then
      local close = l:find('"', q1 + 1)
      if close > q1 + 1 then
        out[#out + 1] = { r, q1 - 1, close - 1, '"' }
      end
    end
  end
  return out
end

local function range(a, b)
  local out = {}
  for c = a, b do
    out[#out + 1] = c
  end
  return out
end

--- Text that types cleanly: no key notation, no tabs.
local function typeable(t)
  return t ~= "" and not t:find("[<\t]")
end

--- Edit challenges. Each returns the challenge and where the cursor ends
--- up, or nil. Par: the cheapest way to reach a spot the command works
--- from, plus the command, plus what you type.
local EDITS = {}

--- Rename one word: cw from its start, or ciw from anywhere inside it.
function EDITS.rename(ctx)
  local cands = vim.tbl_filter(ctx.near_row, ctx.words)
  if #cands < 1 or #ctx.words < 2 then
    return nil
  end
  local w = cands[ctx.rand(1, #cands)]
  local new = ctx.words[ctx.rand(1, #ctx.words)][3]
  if new:lower() == w[3]:lower() or #new > 14 then
    return nil
  end
  local r, c, word = w[1], w[2], w[3]
  local c1, k1 = ctx.reach({ r, c })
  local c2, k2 = ctx.reach({ r, cols = range(c, c + #word - 1) })
  if not c1 or not c2 then
    return nil
  end
  local keys = (c1 + 2 <= c2 + 3) and (k1 .. "cw") or (k2 .. "ciw")
  local target = vim.deepcopy(ctx.lines)
  target[r] = target[r]:sub(1, c) .. new .. target[r]:sub(c + #word + 1)
  return {
    goal = "Rename " .. word .. " to " .. new,
    hint = "cw changes from the start of a word; ciw from anywhere inside it.",
    target = target,
    solution = keys .. new .. "<Esc>",
  }, { r, c }
end

--- Delete one line.
function EDITS.delete(ctx)
  if #ctx.lines < 4 then
    return nil
  end
  local rows = {}
  for r, l in ipairs(ctx.lines) do
    if l:find("%S") and ctx.near_row({ r, 0 }) then
      rows[#rows + 1] = r
    end
  end
  if #rows == 0 then
    return nil
  end
  local r = rows[ctx.rand(1, #rows)]
  local cost, keys = ctx.reach({ r })
  if not cost then
    return nil
  end
  local target = vim.deepcopy(ctx.lines)
  table.remove(target, r)
  local back = math.min(r, #target)
  return {
    goal = "Delete the line that's gone from the target",
    hint = "Count with relative numbers, jump with 5j or 5k, then dd.",
    target = target,
    solution = keys .. "dd",
  }, { back, ((ctx.lines[back] or ""):find("%S") or 1) - 1 }
end

--- Rewrite what's inside ( ) or " ": swap two arguments, or put a word in.
function EDITS.inside(ctx)
  local cands = vim.tbl_filter(ctx.near_row, ctx.pairs)
  if #cands == 0 then
    return nil
  end
  local p = cands[ctx.rand(1, #cands)]
  local r, open, close, kind = p[1], p[2], p[3], p[4]
  local inner = ctx.lines[r]:sub(open + 2, close)
  local parts = vim.split(inner, ",%s*")
  local new
  if kind == "(" and #parts == 2 and parts[1] ~= parts[2] then
    new = parts[2] .. ", " .. parts[1]
  else
    new = ctx.words[ctx.rand(1, #ctx.words)][3]
  end
  if new == inner or not typeable(new) or #new > 30 then
    return nil
  end
  -- ci( works on the parens or between them; ci" also from before the
  -- opening quote, looking ahead along the line.
  local cols = kind == "(" and range(open, close) or range(0, close - 1)
  local cost, keys = ctx.reach({ r, cols = cols })
  if not cost then
    return nil
  end
  local target = vim.deepcopy(ctx.lines)
  target[r] = target[r]:sub(1, open + 1) .. new .. target[r]:sub(close + 1)
  return {
    goal = kind == "(" and "Change what's inside the ( )" or 'Change what\'s inside the " "',
    hint = kind == "(" and "ci( works from anywhere inside the parens."
      or 'ci" even works from before the opening quote.',
    target = target,
    solution = keys .. "ci" .. kind .. new .. "<Esc>",
  }, { r, open + 1 }
end

--- A tour through `src`: moves on odd rounds, edits on even ones.
---@param src { lines: string[], ft: string, name: string }
---@param rand fun(a: integer, b: integer): integer
---@return wov.Challenge[]
function M.tour(src, rand)
  local lines = src.lines
  local m = model.new(lines)
  local all = spots(lines)
  -- Start on the first word of the first line with words.
  local at
  for r, l in ipairs(lines) do
    local c = l:find("%w")
    if c then
      at = { r, c - 1 }
      break
    end
  end
  local words, pairs = words_of(lines), pairs_of(lines)
  local out = {}
  for n = 1, M.ROUNDS do
    local function reach(to)
      return model.path(m, at, to, util.concat(BASE, COUNTED, finds(lines[to[1]])), 20)
    end
    local ch, next_at
    -- Even rounds edit (when the code offers something to edit).
    if n % 2 == 0 then
      local ctx = {
        lines = lines,
        rand = rand,
        words = words,
        pairs = pairs,
        reach = reach,
        near_row = function(p)
          return math.abs(p[1] - at[1]) <= M.REACH
        end,
      }
      local kinds = { "rename", "inside", "delete" }
      for _ = 1, 8 do
        local spec, land = EDITS[kinds[rand(1, #kinds)]](ctx)
        if spec then
          local cand = {
            id = "here." .. n,
            kind = "edit",
            ft = src.ft,
            start = lines,
            cursor = at,
            target = spec.target,
            solution = spec.solution,
            par = util.count_keys(spec.solution),
            goal = spec.goal,
            hint = spec.hint,
          }
          if solver.verify_edit(cand) then
            ch, next_at = cand, land
            break
          end
        end
      end
    end
    if not ch then
      local near = vim.tbl_filter(function(p)
        local dr = math.abs(p[1] - at[1])
        return dr <= M.REACH and not (dr == 0 and math.abs(p[2] - at[2]) < 4)
      end, all)
      ch = #near > 0
        and gen.retry(8, function()
          local t = near[rand(1, #near)]
          local par, keys = reach(t)
          -- One key away is too easy to teach anything.
          if not par or par < 2 then
            return nil
          end
          local cand = {
            id = "here." .. n,
            kind = "move",
            ft = src.ft,
            start = lines,
            cursor = at,
            target = t,
            solution = keys,
            par = par,
            goal = "Land on the marked character",
            hint = "Count lines with relative numbers, then hop by words or f to a letter.",
          }
          return solver.verify(cand) and cand or nil
        end)
      next_at = ch and ch.target
    end
    if ch then
      out[#out + 1] = ch
      at = next_at
    end
  end
  return out
end

return M
