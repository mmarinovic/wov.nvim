-- A tiny headless test runner. Spec files live in tests/spec/*.lua and call
-- T.describe / T.it. Run with `make test`.

local T = {}

local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h")
T.root = root

local cases = {}
local prefix = {}

function T.describe(name, fn)
  prefix[#prefix + 1] = name
  fn()
  prefix[#prefix] = nil
end

function T.it(name, fn)
  local full = table.concat(prefix, " › ")
  cases[#cases + 1] = { name = (full ~= "" and full .. " › " or "") .. name, fn = fn }
end

local function fmt(v)
  return type(v) == "string" and string.format("%q", v) or vim.inspect(v)
end

function T.eq(a, b, msg)
  if not vim.deep_equal(a, b) then
    error((msg and msg .. ": " or "") .. "expected " .. fmt(b) .. ", got " .. fmt(a), 2)
  end
end

function T.ok(v, msg)
  if not v then
    error(msg or "expected truthy value", 2)
  end
end

local function feed(keys)
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), "xt", false)
end

--- Fresh window for a challenge: close everything else.
function T.reset_windows()
  pcall(vim.api.nvim_command, "silent! only!")
  pcall(vim.api.nvim_command, "silent! tabonly!")
  vim.cmd("enew!")
end

--- Mount a challenge, feed its solution, report what happened.
---@return { ok: boolean, err?: string, keys: integer, log: string[] }
function T.play_solution(ch, ctx)
  local runner = require("wov.game.runner")
  local keys = require("wov.game.keys")
  local util = require("wov.util")
  T.reset_windows()
  local game = runner.new(ch, ctx or {})
  game:mount(vim.api.nvim_get_current_win())
  local segments = type(ch.solution) == "table" and ch.solution or { ch.solution }
  local err
  for i, seg in ipairs(segments) do
    T._mode = nil
    local ok, e = pcall(feed, seg .. "<Cmd>lua require('helpers')._mode = vim.api.nvim_get_mode().mode<CR>")
    if not ok then
      err = "error while feeding: " .. tostring(e)
      break
    end
    if T._mode ~= "n" then
      err = string.format("segment %d ends in mode %q, not normal (missing <Esc>?)", i, tostring(T._mode))
      feed("<Esc>")
      break
    end
    local done = game:check()
    if ch.kind == "move" then
      if game.ti ~= i + 1 then
        local pos = vim.api.nvim_win_get_cursor(0)
        local t = game.targets[game.ti]
        err = string.format("segment %d %q lands on {%d,%d}, target is {%d,%d}", i, seg, pos[1], pos[2], t[1], t[2])
        break
      end
    elseif i == #segments and not done then
      local got = vim.api.nvim_buf_get_lines(game.buf, 0, -1, false)
      err = "buffer differs from target:\n  got:  " .. vim.inspect(got) .. "\n  want: " .. vim.inspect(ch.target)
    end
  end
  game:destroy()
  -- on_key reports the sentinel's text late; flush it before counting.
  feed("<Ignore>")

  -- Second pass, no sentinel: does the live counter agree with the tokenizer?
  T.reset_windows()
  game = runner.new(ch, ctx or {})
  game:mount(vim.api.nvim_get_current_win())
  local counter = keys.start(game.buf)
  pcall(feed, util.join(ch.solution))
  keys.stop()
  local result = { ok = err == nil, err = err, keys = counter.count, log = vim.deepcopy(counter.log) }
  if not err and counter.count ~= util.count_keys(ch.solution) then
    result.ok = false
    result.err = string.format(
      "counter saw %d keys (%s), tokenizer says %d",
      counter.count,
      table.concat(counter.log, " "),
      util.count_keys(ch.solution)
    )
  end
  game:destroy()
  return result
end

function T.run()
  for _, f in ipairs(vim.fn.globpath(root .. "/tests/spec", "*.lua", false, true)) do
    dofile(f)
  end
  local filter = vim.env.WOV_TEST_FILTER
  local failed, passed = 0, 0
  for _, c in ipairs(cases) do
    if not filter or c.name:find(filter, 1, true) then
      local ok, err = xpcall(c.fn, debug.traceback)
      if ok then
        passed = passed + 1
      else
        failed = failed + 1
        io.stdout:write("✗ " .. c.name .. "\n    " .. tostring(err):gsub("\n", "\n    ") .. "\n")
      end
    end
  end
  io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
  if failed > 0 then
    vim.cmd("cquit 1")
  else
    vim.cmd("qall!")
  end
end

return T
