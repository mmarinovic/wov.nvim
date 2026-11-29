-- The most important test: every challenge can be solved with its own
-- solution, in no more keys than par.

local T = require("wov.test")
local content = require("wov.content")
local util = require("wov.util")

local function zone_ctx(zone)
  return { forbid = zone.forbid, glyph = zone.glyph }
end

T.describe("content", function()
  T.it("has unique challenge ids", function()
    local seen = {}
    for _, e in ipairs(content.all()) do
      local id = e.challenge.id
      T.ok(not seen[id], "duplicate id " .. id)
      seen[id] = true
    end
  end)

  T.it("has at least 3 quests of at least 5 challenges and a boss per zone", function()
    for _, z in ipairs(content.zones()) do
      T.ok(#z.quests >= 3, z.id .. " needs at least 3 quests")
      for qi, q in ipairs(z.quests) do
        T.ok(#q.challenges >= 5, string.format("%s quest %d has %d challenges", z.id, qi, #q.challenges))
      end
      T.ok(z.boss and z.boss.challenge, z.id .. " boss")
      T.ok(z.boss.challenge.time_limit, z.id .. " boss needs a time limit")
    end
  end)

  T.it("challenges are well formed", function()
    for _, e in ipairs(content.all()) do
      local ch = e.challenge
      local where = ch.id
      T.ok(ch.kind == "move" or ch.kind == "edit", where .. " kind")
      T.ok(type(ch.par) == "number" and ch.par > 0, where .. " par")
      T.ok(ch.solution, where .. " solution")
      T.ok(#ch.start > 0, where .. " start")
      if ch.kind == "edit" then
        T.ok(not vim.deep_equal(ch.start, ch.target), where .. " start already equals target")
      end
    end
  end)
end)

T.describe("solvable", function()
  for _, e in ipairs(content.all()) do
    local ch = e.challenge
    T.it(ch.id, function()
      local res = T.play_solution(ch, zone_ctx(e.zone))
      T.ok(res.ok, res.err)
      local n = util.count_keys(ch.solution)
      T.ok(n <= ch.par, string.format("solution %q takes %d keys, par is %d", util.join(ch.solution), n, ch.par))
    end)
  end
end)
