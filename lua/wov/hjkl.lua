-- Exact shortest h/j/k/l routes over a page of text, without a window.
--
-- Simulates Vim's rules for these four motions on ASCII text (one byte is one
-- column): h and l stop at the line ends and set the wanted column; j and k
-- keep the wanted column and clamp to the target line's length. A count
-- ("12j") costs its digits plus the key. Counts that run past the edge are
-- never cheaper than the exact count, so they are left out.
--
-- State is { row, col, want }. Used by Homerow Forest to set honest pars on
-- 50-100 line pages, where the window-based solver would be too slow.

local M = {}

local function digits(n)
  return n < 10 and 1 or n < 100 and 2 or 3
end

local function cost(n, counts)
  if n == 1 then
    return 1
  end
  return counts and math.min(n, digits(n) + 1) or n
end

local function key_for(n, key, counts)
  if n == 1 or not counts or n <= digits(n) + 1 then
    return string.rep(key, n)
  end
  return n .. key
end

--- Shortest route from `from` to `to` ({ row, col } with row 1-based, col
--- 0-based; `from` may carry a third field, the wanted column).
---@param lines string[]
---@param counts boolean allow counted motions
---@return integer cost, string keys, integer[] reached { row, col, want }
function M.route(lines, from, to, counts)
  local nrows = #lines
  local function last_col(r)
    return math.max(0, #lines[r] - 1)
  end
  local function enc(r, c, w)
    return (r * 1024 + c) * 1024 + w
  end
  -- A* with h = keys needed for the vertical distance alone (admissible:
  -- rows can only change through j and k).
  local function h(r)
    local d = math.abs(r - to[1])
    return d == 0 and 0 or cost(d, counts)
  end
  local start = { from[1], from[2], from[3] or from[2] }
  local dist, prev = { [enc(start[1], start[2], start[3])] = 0 }, {}
  local open = {}
  local function push(f, s)
    open[f] = open[f] or {}
    table.insert(open[f], s)
  end
  push(h(start[1]), start)
  local f = h(start[1])
  local limit = f + 400
  while f <= limit do
    local bucket = open[f]
    local s = bucket and table.remove(bucket)
    if not s then
      f = f + 1
    else
      local r, c, w = s[1], s[2], s[3]
      local sk = enc(r, c, w)
      local g = dist[sk]
      if g + h(r) == f then
        if r == to[1] and c == to[2] then
          local seq, k = {}, sk
          while prev[k] do
            table.insert(seq, 1, prev[k][2])
            k = prev[k][1]
          end
          return g, table.concat(seq), { r, c, w }
        end
        local function relax(nr, nc, nw, n, key)
          local nk = enc(nr, nc, nw)
          local ng = g + cost(n, counts)
          if not dist[nk] or dist[nk] > ng then
            dist[nk] = ng
            prev[nk] = { sk, key_for(n, key, counts) }
            push(ng + h(nr), { nr, nc, nw })
          end
        end
        local maxn = counts and math.huge or 1
        for n = 1, math.min(maxn, c) do
          relax(r, c - n, c - n, n, "h")
        end
        for n = 1, math.min(maxn, last_col(r) - c) do
          relax(r, c + n, c + n, n, "l")
        end
        for n = 1, math.min(maxn, nrows - r) do
          relax(r + n, math.min(w, last_col(r + n)), w, n, "j")
        end
        for n = 1, math.min(maxn, r - 1) do
          relax(r - n, math.min(w, last_col(r - n)), w, n, "k")
        end
      end
    end
  end
  error("hjkl.route: no route")
end

--- Apply single h/j/k/l keys (no counts) to a state { row, col, want }.
function M.walk(lines, state, keys)
  local r, c, w = state[1], state[2], state[3] or state[2]
  local function last_col(row)
    return math.max(0, #lines[row] - 1)
  end
  for key in keys:gmatch(".") do
    if key == "h" and c > 0 then
      c = c - 1
      w = c
    elseif key == "l" and c < last_col(r) then
      c = c + 1
      w = c
    elseif key == "j" and r < #lines then
      r = r + 1
      c = math.min(w, last_col(r))
    elseif key == "k" and r > 1 then
      r = r - 1
      c = math.min(w, last_col(r))
    end
  end
  return { r, c, w }
end

return M
