-- Practice on your own code: :WoV here copies the code around your cursor
-- into a scratch game buffer (your file is never touched) and builds a tour
-- of move challenges through it. Each one starts where the last one landed.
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

M.SKILLS = "w b e  W B E  f F t T  0 ^ $  { }"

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

--- A tour of move challenges through `src`.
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
  local out = {}
  for n = 1, M.ROUNDS do
    local near = vim.tbl_filter(function(p)
      local dr = math.abs(p[1] - at[1])
      return dr <= M.REACH and not (dr == 0 and math.abs(p[2] - at[2]) < 4)
    end, all)
    local ch = #near > 0
      and gen.retry(8, function()
        local t = near[rand(1, #near)]
        local motions = util.concat(BASE, COUNTED, finds(lines[t[1]]))
        local par, keys = model.path(m, at, t, motions, 20)
        -- One key away is too easy to teach anything.
        if not par or par < 2 then
          return nil
        end
        local ch = {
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
        return solver.verify(ch) and ch or nil
      end)
    if ch then
      out[#out + 1] = ch
      at = type(ch.target[1]) == "table" and ch.target[1] or ch.target
    end
  end
  return out
end

return M
