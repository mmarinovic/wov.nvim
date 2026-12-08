-- A pure-Lua model of Vim's cursor motions, ported from Neovim's C source
-- (textobject.c fwd_word / bck_word / end_word / bckend_word, search.c
-- searchc, findpar, and coladvance). It lets the solver explore thousands
-- of cursor states per millisecond instead of driving a real window.
--
-- It is a model, so whatever it finds is replayed once in real Neovim
-- (solver.verify) before a player sees it. tests/spec/model_spec.lua
-- checks it against Neovim on real text, motion by motion.
--
-- Positions are { row, i, want, cs }: 1-based row, 1-based character index
-- (#chars + 1 is the end-of-line NUL), the column j/k aim for in display
-- cells (math.huge after $), and the last f/t search for ; and ,.

local M = {}

local INF = math.huge

---@class wov.ModelChar
---@field b integer 0-based byte column
---@field w integer display width
---@field cls integer 0 blank, 1 punctuation, 2 keyword (iskeyword @,48-57,_,192-255)
---@field c string the character
---@field v integer 0-based display column where it starts

---@class wov.Model
---@field lines string[]
---@field chars wov.ModelChar[][]

local function class_of(c)
  if c == " " or c == "\t" then
    return 0
  end
  if #c == 1 then
    return c:match("[%w_]") and 2 or 1
  end
  local cp = vim.fn.char2nr(c)
  return (cp >= 192 and cp <= 255) and 2 or 1
end

--- Build a model of `lines`.
---@param lines string[]
---@return wov.Model
function M.new(lines)
  local chars = {}
  for r, line in ipairs(lines) do
    local row, v = {}, 0
    for _, c in ipairs(vim.fn.split(line, "\\zs")) do
      local b = (#row > 0) and (row[#row].b + #row[#row].c) or 0
      local w = #c == 1 and 1 or vim.api.nvim_strwidth(c)
      row[#row + 1] = { b = b, w = w, cls = class_of(c), c = c, v = v }
      v = v + w
    end
    chars[r] = row
  end
  return { lines = lines, chars = chars }
end

--- Byte column of character index i on row r (normal mode: never past the
--- last character).
function M.col(m, r, i)
  local row = m.chars[r]
  if #row == 0 then
    return 0
  end
  return row[math.min(i, #row)].b
end

--- Character index of byte column `col`.
function M.index(m, r, col)
  for i, ch in ipairs(m.chars[r]) do
    if ch.b >= col then
      return i
    end
  end
  return math.max(1, #m.chars[r])
end

-- A cursor being moved: the C functions' `curwin->w_cursor`.
local Cur = {}
Cur.__index = Cur

local function cursor(m, r, i, big)
  return setmetatable({ m = m, r = r, i = i, big = big }, Cur)
end

function Cur:cls()
  local ch = self.m.chars[self.r][self.i]
  if not ch then
    return 0
  end
  if ch.cls ~= 0 and self.big then
    return 1
  end
  return ch.cls
end

function Cur:empty_line()
  return self.i == 1 and #self.m.chars[self.r] == 0
end

--- inc(): 0 moved within the line, 2 moved onto the NUL, 1 to the next
--- line, -1 at the end of the buffer.
function Cur:inc()
  local n = #self.m.chars[self.r]
  if self.i <= n then
    self.i = self.i + 1
    return self.i <= n and 0 or 2
  end
  if self.r < #self.m.chars then
    self.r, self.i = self.r + 1, 1
    return 1
  end
  return -1
end

--- dec(): 0 within the line, 1 to the previous line's NUL, -1 at the start.
function Cur:dec()
  if self.i > 1 then
    self.i = self.i - 1
    return 0
  end
  if self.r > 1 then
    self.r = self.r - 1
    self.i = #self.m.chars[self.r] + 1
    return 1
  end
  return -1
end

function Cur:skip_chars(cls, forward)
  while self:cls() == cls do
    if (forward and self:inc() or self:dec()) == -1 then
      return true
    end
  end
  return false
end

local function fwd_word(c, count)
  for _ = 1, count do
    local sclass = c:cls()
    local last_line = c.r == #c.m.chars
    local i = c:inc()
    if i == -1 or (i >= 1 and last_line) then
      return false
    end
    if sclass ~= 0 then
      while c:cls() == sclass do
        if c:inc() == -1 then
          return true
        end
      end
    end
    while c:cls() == 0 do
      if c:empty_line() then
        break
      end
      if c:inc() == -1 then
        return true
      end
    end
  end
  return true
end

local function bck_word(c, count)
  for _ = 1, count do
    if c:dec() == -1 then
      return false
    end
    local finished = false
    while c:cls() == 0 do
      if c:empty_line() then
        finished = true
        break
      end
      if c:dec() == -1 then
        return true
      end
    end
    if not finished then
      if c:skip_chars(c:cls(), false) then
        return true
      end
      c:inc()
    end
  end
  return true
end

local function end_word(c, count)
  for _ = 1, count do
    local sclass = c:cls()
    if c:inc() == -1 then
      return false
    end
    if c:cls() == sclass and sclass ~= 0 then
      if c:skip_chars(sclass, true) then
        return false
      end
    else
      while c:cls() == 0 do
        if c:inc() == -1 then
          return false
        end
      end
      if c:skip_chars(c:cls(), true) then
        return false
      end
    end
    c:dec()
  end
  return true
end

local function bckend_word(c, count)
  for _ = 1, count do
    local sclass = c:cls()
    if c:dec() == -1 then
      return false
    end
    if sclass ~= 0 then
      while c:cls() == sclass do
        if c:dec() == -1 then
          return true
        end
      end
    end
    while c:cls() == 0 do
      if c:empty_line() then
        break
      end
      if c:dec() == -1 then
        return true
      end
    end
  end
  return true
end

--- coladvance(): the character on row r covering display column `want`.
local function coladvance(m, r, want)
  local row = m.chars[r]
  if #row == 0 then
    return 1
  end
  if want == INF then
    return #row
  end
  for i, ch in ipairs(row) do
    if ch.v + ch.w > want then
      return i
    end
  end
  return #row
end

local function vcol(m, r, i)
  local ch = m.chars[r][i]
  return ch and ch.v or 0
end

--- searchc(): f F t T and their repeats. Returns the new index or nil.
local function searchc(m, r, i, char, dir, till, count, is_repeat)
  local row = m.chars[r]
  local stop = true
  if is_repeat and count == 1 and till then
    stop = false
  end
  local col = i
  for _ = 1, count do
    while true do
      if dir > 0 then
        col = col + 1
        if col > #row then
          return nil
        end
      else
        if col <= 1 then
          return nil
        end
        col = col - 1
      end
      if row[col].c == char and stop then
        break
      end
      stop = true
    end
  end
  if till then
    col = col - dir
  end
  return col
end

--- findpar(): { and }.
local function findpar(m, r, dir, count)
  local n = #m.chars
  local curr = r
  for k = count, 1, -1 do
    local did_skip, first = false, true
    while true do
      if #m.chars[curr] > 0 then
        did_skip = true
      end
      if not first and did_skip and #m.chars[curr] == 0 then
        break
      end
      curr = curr + dir
      if curr < 1 or curr > n then
        if k > 1 then
          return nil
        end
        curr = curr - dir
        break
      end
      first = false
    end
  end
  if curr == n and dir > 0 then
    return curr, math.max(1, #m.chars[curr])
  end
  return curr, 1
end

local parsed = {}

--- Split "12fx" into 12, "f", "x" (memoised: the solver asks millions of times).
local function split_motion(motion)
  local p = parsed[motion]
  if p then
    return p[1], p[2], p[3]
  end
  local count, base, arg = M.split(motion)
  parsed[motion] = { count, base, arg }
  return count, base, arg
end

--- Split "12fx" into 12, "f", "x".
---@param motion string
---@return integer? count, string base, string? arg
function M.split(motion)
  local count, rest = motion:match("^([1-9]%d*)(.*)$")
  count = tonumber(count)
  rest = rest or motion
  local base, arg = rest:match("^([fFtT])(.)$")
  if base then
    return count, base, arg
  end
  return count, rest, nil
end

M.MOTIONS = {
  h = true,
  l = true,
  j = true,
  k = true,
  w = true,
  b = true,
  e = true,
  W = true,
  B = true,
  E = true,
  ge = true,
  gE = true,
  ["0"] = true,
  ["^"] = true,
  ["$"] = true,
  ["{"] = true,
  ["}"] = true,
  f = true,
  F = true,
  t = true,
  T = true,
  [";"] = true,
  [","] = true,
}

--- Apply `motion` ("5w", "fx", ";") at state `s`. Returns the new state, or
--- nil when the motion fails without moving.
---@param m wov.Model
---@param s { [1]: integer, [2]: integer, [3]: number, [4]: string? } row, index, want, charsearch
---@param motion string
---@return { [1]: integer, [2]: integer, [3]: number, [4]: string? }?
function M.apply(m, s, motion)
  local count, base, arg = split_motion(motion)
  local n = count or 1
  local r, i, want, cs = s[1], s[2], s[3], s[4]
  local nrows = #m.chars
  local function at(nr, ni, nwant)
    return { nr, ni, nwant or vcol(m, nr, ni), cs }
  end

  if base == "h" then
    if i <= 1 then
      return nil
    end
    local ni = math.max(1, i - n)
    return at(r, ni)
  elseif base == "l" then
    local last = math.max(1, #m.chars[r])
    if i >= last then
      return nil
    end
    return at(r, math.min(last, i + n))
  elseif base == "j" or base == "k" then
    local nr
    if base == "j" then
      if r >= nrows then
        return nil
      end
      nr = math.min(nrows, r + n)
    else
      if r <= 1 then
        return nil
      end
      nr = math.max(1, r - n)
    end
    return { nr, coladvance(m, nr, want), want, cs }
  elseif base == "0" then
    return at(r, 1)
  elseif base == "^" then
    local ni = 1
    for k, ch in ipairs(m.chars[r]) do
      ni = k
      if ch.cls ~= 0 then
        break
      end
    end
    return at(r, ni)
  elseif base == "$" then
    local nr = r + n - 1
    if nr > nrows then
      if r >= nrows then
        return nil
      end
      nr = nrows
    end
    return { nr, math.max(1, #m.chars[nr]), INF, cs }
  elseif base == "{" or base == "}" then
    local nr, ni = findpar(m, r, base == "}" and 1 or -1, n)
    if not nr then
      return nil
    end
    return at(nr, ni)
  elseif base == "f" or base == "F" or base == "t" or base == "T" or base == ";" or base == "," then
    local char, dir, till, is_repeat
    if arg then
      char, dir, till = arg, (base == "f" or base == "t") and 1 or -1, base == "t" or base == "T"
      cs = char .. (dir > 0 and "1" or "0") .. (till and "1" or "0")
    else
      if not cs or cs == "" then
        return nil
      end
      char = vim.fn.strcharpart(cs, 0, 1)
      local rest = cs:sub(#char + 1)
      dir = rest:sub(1, 1) == "1" and 1 or -1
      till = rest:sub(2, 2) == "1"
      if base == "," then
        dir = -dir
      end
      is_repeat = true
    end
    local ni = searchc(m, r, i, char, dir, till, n, is_repeat)
    if not ni then
      -- A failed f still remembers its character for ; and ,.
      return arg and { r, i, want, cs } or nil
    end
    return at(r, ni)
  end

  local big = base == "W" or base == "B" or base == "E" or base == "gE"
  local c = cursor(m, r, i, big)
  local fn = ({ w = fwd_word, W = fwd_word, b = bck_word, B = bck_word, e = end_word, E = end_word })[base]
    or ((base == "ge" or base == "gE") and bckend_word)
  if not fn then
    error("model: unknown motion " .. motion)
  end
  local ok = fn(c, n)
  -- Normal mode never rests on the NUL past the end of a line.
  local ni = math.min(c.i, math.max(1, #m.chars[c.r]))
  if not ok and c.r == r and ni == i then
    return nil
  end
  return at(c.r, ni)
end

local LINE_ONLY = { f = true, F = true, t = true, T = true, [";"] = true, [","] = true }

--- Shortest key sequence from `from` to `to` using `motions` (Dijkstra,
--- bucketed by key count). f, t and their repeats are only tried on the
--- target's line, where they matter: that keeps the search small, and the
--- result is still a real, reachable par.
---@param m wov.Model
---@param from integer[] { row, byte col }
---@param to { [1]: integer, [2]?: integer, cols?: integer[] } a row and byte column; or any of
---  `cols` on the row; or, with neither, anywhere on the row
---@param motions string[]
---@param max_cost? integer
---@return integer? cost, string? keys, table? reached state
function M.path(m, from, to, motions, max_cost, start_state)
  local count_keys = require("wov.util").count_keys
  local costs, line_only = {}, {}
  for k, mo in ipairs(motions) do
    costs[k] = count_keys(mo)
    local _, base = split_motion(mo)
    line_only[k] = LINE_ONLY[base] or false
  end
  local fi = M.index(m, from[1], from[2])
  local s0 = start_state or { from[1], fi, vcol(m, from[1], fi), "" }
  -- Which character indexes on the target row count as arrived.
  local goal = nil ---@type table<integer, boolean>?
  if to.cols or to[2] then
    goal = {}
    for _, c in ipairs(to.cols or { to[2] }) do
      goal[M.index(m, to[1], c)] = true
    end
  end
  local function key(s)
    return s[1] .. ":" .. s[2] .. ":" .. s[3] .. ":" .. (s[4] or "")
  end
  local dist, prev = { [key(s0)] = 0 }, {}
  local buckets = { [0] = { s0 } }
  for d = 0, max_cost or 40 do
    for _, s in ipairs(buckets[d] or {}) do
      local sk = key(s)
      if dist[sk] == d then
        if s[1] == to[1] and (not goal or goal[s[2]]) then
          local seq, k = {}, sk
          while prev[k] do
            table.insert(seq, 1, prev[k][2])
            k = prev[k][1]
          end
          return d, table.concat(seq), s
        end
        local on_line = s[1] == to[1]
        for k, mo in ipairs(motions) do
          local q = (on_line or not line_only[k]) and M.apply(m, s, mo) or nil
          if q then
            local qk = key(q)
            local nd = d + costs[k]
            if not dist[qk] or dist[qk] > nd then
              dist[qk] = nd
              prev[qk] = { sk, mo }
              buckets[nd] = buckets[nd] or {}
              table.insert(buckets[nd], q)
            end
          end
        end
      end
    end
  end
end

return M
