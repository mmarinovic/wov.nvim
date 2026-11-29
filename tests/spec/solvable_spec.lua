-- The most important test: every challenge can be solved with its own
-- solution, in no more keys than par.

local T = require("wov.test")
local content = require("wov.content")
local util = require("wov.util")

local function zone_ctx(zone)
  return { forbid = zone.forbid, glyph = zone.glyph }
end

T.it("every zone in the order has a quest giver and quest dialogue", function()
  for _, z in ipairs(content.zones()) do
    T.ok(z.giver and z.giver.name and z.giver.portrait, z.id .. " giver")
    T.ok(z.story and z.learn, z.id .. " story/learn")
    for qi, q in ipairs(z.quests) do
      T.ok(q.talk and #q.talk > 0, string.format("%s quest %d talk", z.id, qi))
      T.ok(q.teach and q.teach.job and q.teach.hands, string.format("%s quest %d teach", z.id, qi))
    end
    T.ok(z.boss.talk and z.boss.teach, z.id .. " boss talk/teach")
  end
end)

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

T.describe("side quests", function()
  for _, z in ipairs(content.zones()) do
    if z.side then
      for seed = 1, tonumber(vim.env.WOV_SIDE_SEEDS or "4") do
        T.it(z.id .. " seed " .. seed, function()
          local list = z.side(util.rng(seed * 7919))
          T.ok(#list >= 5, "side quest should have at least 5 challenges")
          for _, ch in ipairs(list) do
            local res = T.play_solution(ch, zone_ctx(z))
            T.ok(res.ok, ch.id .. ": " .. tostring(res.err))
            T.ok(util.count_keys(ch.solution) <= ch.par, ch.id .. " over par")
          end
        end)
      end
    end
  end
end)

T.describe("arena", function()
  local arena = require("wov.arena")
  T.it("has at least 20 holes", function()
    T.ok(#arena.holes >= 20)
  end)
  for _, ch in ipairs(arena.holes) do
    T.it(ch.id, function()
      local res = T.play_solution(ch, {})
      T.ok(res.ok, res.err)
    end)
  end
end)
