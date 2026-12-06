-- Screen tests: what each screen draws, compared with the text snapshots in
-- tests/snapshots/. A layout change shows up as a readable diff; accept an
-- intended one with WOV_UPDATE_SNAPSHOTS=1 make test.

local T = require("helpers")
local content = require("wov.content")
local progress = require("wov.progression.progress")
local world = require("wov.progression.world")

--- A player part-way through: Homerow Forest cleared, Wordwood started.
local function fixture()
  progress.set(progress.empty())
  local d = progress.get()
  d.xp = 180
  local meadows = assert(content.get("meadows"))
  for qi, q in ipairs(meadows.quests) do
    for _, ch in ipairs(q.challenges) do
      progress.record(ch.id, { success = true, keys = ch.par, time = 4, par = ch.par }, 2)
    end
    world.on_quest_complete(meadows, qi)
  end
  d.bosses.meadows = true
  local wordwood = assert(content.get("wordwood"))
  for _, ch in ipairs(wordwood.quests[1].challenges) do
    progress.record(ch.id, { success = true, keys = ch.par, time = 2, par = ch.par }, 3)
  end
  world.on_quest_complete(wordwood, 1)
  -- Last: recording results moves the streak to today.
  d.streak = { last = "2000-01-01", count = 3, best = 5 }
end

--- Mount challenge `id` from `zone_id` quest `qi`, with the context play uses.
local function mounted(zone_id, qi, id)
  local zone = assert(content.get(zone_id))
  local items = require("wov.play").quest_items(zone, qi)
  for _, item in ipairs(items) do
    if item.challenge.id == id then
      T.reset_windows()
      vim.o.columns, vim.o.lines = 120, 40
      local game = require("wov.game.runner").new(item.challenge, item.ctx)
      game.ctx.progress = "2/6" -- the shuffled position would vary
      return game:mount(vim.api.nvim_get_current_win())
    end
  end
  error("no challenge " .. id)
end

T.describe("screens", function()
  T.it("world map, then one zone down", function()
    fixture()
    local play = setmetatable({}, {
      __index = function()
        return function() end
      end,
    })
    -- The map remembers its selection between opens; start from a fresh one.
    package.loaded["wov.ui.map"] = nil
    local shots = T.capture_floats(function()
      require("wov.ui.map").open(play)
    end)
    T.snapshot("map", shots[1].lines)
    shots[1].opts.keys.j(function() end, shots[1].redraw)
    T.snapshot("map_locked_zone", shots[1].lines)
  end)

  T.it("quest giver dialog", function()
    fixture()
    local shots = T.capture_floats(function()
      require("wov.play").talk(assert(content.get("wordwood")), 2)
    end)
    T.snapshot("dialog", shots[1].lines)
  end)

  T.it("quest log", function()
    fixture()
    local shots = T.capture_floats(function()
      require("wov.ui.log").open()
    end)
    T.snapshot("log", shots[1].lines)
  end)

  T.it("result card", function()
    fixture()
    math.randomseed(1)
    local ch = assert(content.get("wordwood")).quests[2].challenges[2]
    local shots = T.capture_floats(function()
      require("wov.ui.card").show({
        ch = ch,
        res = {
          success = true,
          keys = ch.par + 6,
          time = 12.4,
          log = { "l", "l", "l", "l", "l", "l", "w", "W", "W", "w", "w" },
        },
        stars = 1,
        xp = 14,
        title = "Wordwood · The Undergrowth",
      }, {
        next = function() end,
        retry = function() end,
        quit = function() end,
        watch = function() end,
      })
    end)
    T.snapshot("card", shots[1].lines)
  end)

  T.it("move challenge: winbar and quest panel", function()
    fixture()
    local game = mounted("wordwood", 2, "wordwood.q2.02")
    T.snapshot("move_winbar", { require("wov.game.hud").winbar(game) })
    T.snapshot("move_panel", require("wov.ui.panel").lines(game, 40))
    game:destroy()
  end)

  T.it("edit challenge: quest panel, short window", function()
    fixture()
    local game = mounted("insertia", 1, "insertia.q1.04")
    T.snapshot("edit_panel_short", require("wov.ui.panel").lines(game, 12))
    game:destroy()
  end)
end)
