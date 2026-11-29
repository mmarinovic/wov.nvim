-- Authoring helper: shortest keystroke solutions for move challenges.
--
--   nvim --headless -u tests/minimal_init.lua -l scripts/solve.lua <zone>
--
-- Searches each move challenge over its quest's `motions` (with counts when
-- `counts = true`) and prints the optimum next to the authored par.
-- Lines flagged "par beatable" need a lower par.

local content = require("wov.content")
local solver = require("wov.solver")
local util = require("wov.util")

local zone = content.find(arg[1] or "")
assert(zone, "usage: solve.lua <zone>")

local function check(ch, motions)
  if ch.kind ~= "move" or ch.dynamic then
    return
  end
  local total, segs = solver.solve(ch, motions)
  local authored = ch.solution and util.count_keys(ch.solution) or -1
  local flag = ""
  if not total then
    flag = "  <-- UNREACHABLE with these motions"
  elseif total < ch.par then
    flag = "  <-- par beatable"
  end
  io.stdout:write(
    string.format(
      "%-24s par %-3s authored %-3d optimal %-4s %s%s\n",
      ch.id,
      tostring(ch.par),
      authored,
      tostring(total),
      vim.inspect(segs and (#segs == 1 and segs[1] or segs) or nil),
      flag
    )
  )
end

for _, q in ipairs(zone.quests) do
  local motions = solver.expand(q.motions or zone.motions, q.counts)
  for _, ch in ipairs(q.challenges) do
    check(ch, motions)
  end
end
local b = zone.boss
check(b.challenge, solver.expand(b.motions or zone.motions, b.counts ~= false))
vim.cmd("qall!")
