-- Authoring helper: shortest keystroke solutions for move challenges.
--
--   nvim --headless -u tests/minimal_init.lua -l scripts/solve.lua <zone>
--
-- For each move challenge, searches over the quest's `motions` (with counts
-- when `counts = true`) and prints the optimal key count next to the
-- authored solution and par. Use it to keep par honest.

local content = require("wov.content")
local runner = require("wov.game.runner")
local util = require("wov.util")

local zone = content.find(arg[1] or "")
assert(zone, "usage: solve.lua <zone>")

local function feed(keys)
  vim.api.nvim_feedkeys(util.termcodes(keys), "x", false)
end

local function solve(win, from, to, motions)
  -- State is { row, col, curswant }: j/k remember the column they want.
  local key = function(p)
    return p[1] .. ":" .. p[2] .. ":" .. p[3]
  end
  local dist, prev = { [key(from)] = 0 }, {}
  local buckets = { [0] = { from } }

  for d = 0, 60 do
    for _, p in ipairs(buckets[d] or {}) do
      local pk = key(p)
      if dist[pk] == d then
        if p[1] == to[1] and p[2] == to[2] then
          local seq, k = {}, pk
          while prev[k] do
            table.insert(seq, 1, prev[k][2])
            k = prev[k][1]
          end
          return d, table.concat(seq), p
        end
        for _, m in ipairs(motions) do
          vim.fn.winrestview({ lnum = p[1], col = p[2], curswant = p[3] })
          pcall(feed, m)
          local v = vim.fn.winsaveview()
          local q = { v.lnum, v.col, v.curswant }
          local qk = key(q)
          local nd = d + util.count_keys(m)
          if not dist[qk] or dist[qk] > nd then
            dist[qk] = nd
            prev[qk] = { pk, m }
            buckets[nd] = buckets[nd] or {}
            table.insert(buckets[nd], q)
          end
        end
      end
    end
  end
end

local function expand(motions, counts)
  local out = vim.deepcopy(motions)
  if counts then
    for _, m in ipairs(motions) do
      for n = 2, 9 do
        out[#out + 1] = n .. m
      end
    end
  end
  return out
end

local function check(ch, motions)
  if ch.kind ~= "move" then
    return
  end
  local win = vim.api.nvim_get_current_win()
  local game = runner.new(ch, {})
  game:mount(win)
  local total, seqs = 0, {}
  local v0 = vim.fn.winsaveview()
  local at = { v0.lnum, v0.col, v0.curswant }
  for _, t in ipairs(game.targets) do
    local d, seq, reached = solve(win, at, t, motions)
    if not d then
      total, seqs = nil, { "UNREACHABLE" }
      break
    end
    total = total + d
    seqs[#seqs + 1] = seq
    at = reached
  end
  game:destroy()
  local authored = ch.solution and util.count_keys(ch.solution) or -1
  local flag = (total and total < ch.par) and "  <-- par beatable" or ""
  io.stdout:write(
    string.format(
      "%-22s par %-3s authored %-3d optimal %-4s %s%s\n",
      ch.id,
      tostring(ch.par),
      authored,
      tostring(total),
      vim.inspect(#seqs == 1 and seqs[1] or seqs),
      flag
    )
  )
end

for _, q in ipairs(zone.quests) do
  local motions = expand(q.motions or zone.motions, q.counts)
  for _, ch in ipairs(q.challenges) do
    check(ch, motions)
  end
end
check(zone.boss.challenge, expand(zone.boss.motions or zone.motions, zone.boss.counts ~= false))
vim.cmd("qall!")
