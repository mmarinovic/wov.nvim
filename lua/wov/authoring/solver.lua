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
  -- p[4] is the last f/t search (char, direction, until) so ; and , are exact.
  local function key(p)
    return p[1] .. ":" .. p[2] .. ":" .. p[3] .. ":" .. (p[4] or "")
  end
  local function cs_get()
    local c = vim.fn.getcharsearch()
    if c.char == "" then
      return ""
    end
    return c.char .. c.forward .. c["until"]
  end
  local function cs_set(enc)
    if not enc or enc == "" then
      vim.fn.setcharsearch({ char = "", forward = 1, ["until"] = 0 })
    else
      local ch = vim.fn.strcharpart(enc, 0, 1)
      local rest = enc:sub(#ch + 1)
      vim.fn.setcharsearch({ char = ch, forward = tonumber(rest:sub(1, 1)), ["until"] = tonumber(rest:sub(2, 2)) })
    end
  end
  from = { from[1], from[2], from[3], from[4] or "" }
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
            cs_set(p[4])
            pcall(feed, m)
            local v = vim.fn.winsaveview()
            q = { v.lnum, v.col, v.curswant, cs_get() }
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

--- Run `fn(game, win)` with `ch` mounted in a hidden window, exactly as in
--- play, and clean up after. Returns what `fn` returns (up to two values).
---@param ch wov.Challenge
---@param fn fun(game: wov.Game, win: integer): any, any
---@return any, any
local function with_mounted(ch, fn)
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
  local ok, a, b = pcall(function()
    game:mount(win)
    vim.api.nvim_set_current_win(win)
    return fn(game, win)
  end)
  game:destroy()
  pcall(vim.api.nvim_win_close, win, true)
  pcall(vim.api.nvim_buf_delete, scratch, { force = true })
  if vim.api.nvim_win_is_valid(cur_win) then
    vim.api.nvim_set_current_win(cur_win)
  end
  if not ok then
    error(a)
  end
  return a, b
end

--- Does `ch`'s solution really hit every target, in order, in Neovim?
--- Solutions found with the pure-Lua model (wov.authoring.model) go through
--- this before anyone plays them.
---@param ch wov.Challenge
---@return boolean
function M.verify(ch)
  local ok = with_mounted(ch, function(game, win)
    local sol = ch.solution
    local segs = type(sol) == "table" and sol or { sol }
    if #segs ~= #game.targets then
      return false
    end
    for k, seg in ipairs(segs) do
      pcall(feed, seg)
      local pos, t = vim.api.nvim_win_get_cursor(win), game.targets[k]
      if pos[1] ~= t[1] or pos[2] ~= t[2] then
        return false
      end
    end
    return true
  end)
  return ok == true
end

--- Does an edit challenge's solution turn `start` into `target` and end in
--- normal mode, in a buffer set up exactly like a game's?
---@param ch wov.Challenge
---@return boolean
function M.verify_edit(ch)
  local buffer = require("wov.game.buffer")
  local cur_win = vim.api.nvim_get_current_win()
  local buf = buffer.create(ch.start, ch.ft, { modifiable = true })
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    row = 0,
    col = 0,
    width = math.max(20, vim.o.columns - 2),
    height = math.max(5, vim.o.lines - 4),
    hide = true,
    noautocmd = true,
  })
  buffer.setup_win(win)
  buffer.apply_globals()
  -- Quietly: no "-- INSERT --" flashing while a tour is being built.
  local showmode = vim.o.showmode
  vim.o.showmode = false
  vim.api.nvim_win_set_cursor(win, { ch.cursor[1], ch.cursor[2] })
  local fed = pcall(vim.api.nvim_feedkeys, util.termcodes(util.join(ch.solution)), "ntx", false)
  local ok = fed
    and vim.api.nvim_get_mode().mode == "n"
    and vim.deep_equal(vim.api.nvim_buf_get_lines(buf, 0, -1, false), ch.target)
  if vim.api.nvim_get_mode().mode ~= "n" then
    vim.api.nvim_feedkeys(util.termcodes("<C-\\><C-n>"), "nx", false)
  end
  vim.o.showmode = showmode
  buffer.restore_globals()
  pcall(vim.api.nvim_win_close, win, true)
  pcall(vim.api.nvim_buf_delete, buf, { force = true })
  if vim.api.nvim_win_is_valid(cur_win) then
    vim.api.nvim_set_current_win(cur_win)
  end
  return ok
end

--- Optimal segments for a move challenge (mounted via the runner so the
--- buffer behaves exactly as in play). Returns total cost and segment list.
---@param ch wov.Challenge
---@param motions string[] already expanded
---@return integer? total, string[]? segments
function M.solve(ch, motions)
  return with_mounted(ch, function(game, win)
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
      at = assert(reached)
    end
    return sum, list
  end)
end

return M
