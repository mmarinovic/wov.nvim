-- Shortest keystroke paths for move challenges. Used to set par for generated
-- side quests at runtime, and by scripts/solve.lua when authoring content.
--
-- State is { row, col, curswant }: j/k remember the column they want, so the
-- same cursor position can behave differently depending on how you got there.

local util = require("wov.util")

local M = {}

local function feed(keys)
  vim.api.nvim_feedkeys(util.termcodes(keys), "x", false)
end

--- Motions plus counted variants (2..max_count).
function M.expand(motions, counts, max_count)
  local out = vim.deepcopy(motions)
  if counts then
    for _, m in ipairs(motions) do
      for n = 2, max_count or 9 do
        out[#out + 1] = n .. m
      end
    end
  end
  return out
end

--- Dijkstra over cursor states in window `win` (its buffer already loaded).
---@return integer? cost, string? keys, integer[]? reached_state
function M.path(win, from, to, motions, max_cost)
  local function key(p)
    return p[1] .. ":" .. p[2] .. ":" .. p[3]
  end
  local dist, prev = { [key(from)] = 0 }, {}
  local buckets = { [0] = { from } }
  local cache = {}
  vim.api.nvim_set_current_win(win)
  for d = 0, max_cost or 60 do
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
          local ck = pk .. "|" .. m
          local q = cache[ck]
          if not q then
            vim.fn.winrestview({ lnum = p[1], col = p[2], curswant = p[3] })
            pcall(feed, m)
            local v = vim.fn.winsaveview()
            q = { v.lnum, v.col, v.curswant }
            cache[ck] = q
          end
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

--- Optimal segments for a move challenge (mounted via the runner so the
--- buffer behaves exactly as in play). Returns total cost and segment list.
---@param ch wov.Challenge
---@param motions string[] already expanded
---@return integer? total, string[]? segments
function M.solve(ch, motions)
  local runner = require("wov.game.runner")
  local cur_win = vim.api.nvim_get_current_win()
  local scratch = vim.api.nvim_create_buf(false, true)
  local win = vim.api.nvim_open_win(scratch, false, {
    relative = "editor",
    row = 0,
    col = 0,
    width = math.max(20, vim.o.columns - 2),
    height = math.max(5, vim.o.lines - 4),
    hide = true,
    noautocmd = true,
  })
  local game = runner.new(ch, {})
  local ok, total, segs = pcall(function()
    game:mount(win)
    vim.api.nvim_set_current_win(win)
    local v0 = vim.fn.winsaveview()
    local at = { v0.lnum, v0.col, v0.curswant }
    local sum, list = 0, {}
    for _, t in ipairs(game.targets) do
      local d, seq, reached = M.path(win, at, t, motions)
      if not d then
        return nil
      end
      sum = sum + d
      list[#list + 1] = seq
      at = reached
    end
    return sum, list
  end)
  game:destroy()
  pcall(vim.api.nvim_win_close, win, true)
  pcall(vim.api.nvim_buf_delete, scratch, { force = true })
  if vim.api.nvim_win_is_valid(cur_win) then
    vim.api.nvim_set_current_win(cur_win)
  end
  if not ok then
    error(total)
  end
  return total, segs
end

return M
