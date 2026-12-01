-- Zone 1: Homerow Forest. h j k l only, on pages of real code (TypeScript and
-- Lua, under 50 lines). The forest keeps its records as code, so you learn to
-- move through the text you will read every day. Every visit picks three
-- pages and lays a random number of lanterns on them, so a quest never plays
-- the same way twice. The fixed-seed `challenges` are what the tests replay.
-- Par comes from wov.hjkl, an exact solver that models how j and k clamp to
-- short lines and remember the wanted column.

local hjkl = require("wov.hjkl")
local pages = require("wov.content.meadows_pages")
local util = require("wov.util")

local DIGITS = { "1", "2", "3", "4", "5", "6", "7", "8", "9" }

local page_lines = {}
local function lines_of(name)
  if not page_lines[name] then
    page_lines[name] = vim.split(pages[name].text:gsub("\n$", ""), "\n", { plain = true })
  end
  return page_lines[name]
end

--- Build a field: lanterns on characters of a page of code.
--- opts: targets, rows = { min, max } rows between lanterns, cols = max column
--- jump, counts, gentle (par must equal the plain walking distance, so no
--- trick with short lines is needed), time_limit, hint.
local function field(id, page, opts, rand)
  rand = rand or util.rng(util.seed_of(id))
  local want = type(opts.targets) == "table" and rand(opts.targets[1], opts.targets[2]) or opts.targets
  local lines = lines_of(page)
  local cells = {}
  for r, line in ipairs(lines) do
    for c = 0, #line - 1 do
      if line:sub(c + 1, c + 1):match("%S") then
        cells[#cells + 1] = { r, c }
      end
    end
  end
  for _ = 1, 200 do
    local cur = cells[rand(1, #cells)]
    local at = { cur[1], cur[2], cur[2] }
    local seen = { [cur[1] .. ":" .. cur[2]] = true }
    local targets, segments, par = {}, {}, 0
    for _ = 1, want do
      local found
      for _ = 1, 400 do
        local t = cells[rand(1, #cells)]
        local dr, dc = math.abs(t[1] - at[1]), math.abs(t[2] - at[2])
        if not seen[t[1] .. ":" .. t[2]] and dr >= opts.rows[1] and dr <= opts.rows[2] and dc <= opts.cols
          and dr + dc >= (opts.min_dist or 3) then
          local cost, keys, reached = hjkl.route(lines, at, t, opts.counts)
          if not opts.gentle then
            found = { t, cost, keys, reached }
            break
          elseif cost == dr + dc then
            -- Show the plainest route: rows then columns, or the other way.
            local v = string.rep(t[1] > at[1] and "j" or "k", dr)
            local h = string.rep(t[2] > at[2] and "l" or "h", dc)
            for _, k in ipairs({ v .. h, h .. v }) do
              local s = hjkl.walk(lines, at, k)
              if s[1] == t[1] and s[2] == t[2] then
                keys, reached = k, s
                break
              end
            end
            found = { t, cost, keys, reached }
            break
          end
        end
      end
      if not found then
        break
      end
      local t = found[1]
      seen[t[1] .. ":" .. t[2]] = true
      targets[#targets + 1] = { t[1], t[2] }
      segments[#segments + 1] = found[3]
      par = par + found[2]
      at = found[4]
    end
    if #targets == want then
      return {
        id = id,
        kind = "move",
        ft = pages[page].ft,
        start = vim.deepcopy(lines),
        cursor = { cur[1], cur[2] },
        target = targets,
        solution = segments,
        par = par,
        mark = "highlight",
        scrolloff = 6,
        forbid = not opts.counts and DIGITS or nil,
        hint = opts.hint,
        time_limit = opts.time_limit,
      }
    end
  end
  error(id .. ": could not place lanterns")
end

local ALL = { "lantern", "trail", "ranger", "camp", "weather", "hollow" }
local PAGES_PER_QUEST = 3
local BOSS = { targets = 8, rows = { 4, 25 }, cols = 40, min_dist = 6, counts = true, time_limit = 60,
  hint = "Read the relative number, type it, then j or k." }

--- A quest generator: three different pages from `pool`, lanterns placed by
--- `rand`. Ids stay the same (meadows.q1.01 ...) so stars stick to the slot.
local function quest(prefix, pool, opts)
  local function make(rand)
    local left = vim.deepcopy(pool)
    local out = {}
    for i = 1, PAGES_PER_QUEST do
      local page = table.remove(left, rand(1, #left))
      out[i] = field(string.format("%s.%02d", prefix, i), page, opts, rand)
    end
    return out
  end
  return make(util.rng(util.seed_of(prefix))), make
end
return {
  id = "meadows",
  name = "Homerow Forest",
  tagline = "A quiet starter forest. Every journey begins with a single j.",
  story = "You wake at the forest edge with four keys and no arrows. The foresters keep their records as code; follow the glowing lanterns through the pages to the Old Hollow.",
  learn = "Move the cursor with h j k l through real pages of code, fingers on the home row. Then multiply moves with counts like 7j.",
  motions = { "h", "j", "k", "l" },
  scenery = "forest",
  giver = {
    name = "Forester Hollis",
    portrait = {
      "    /\\    ",
      "   /__\\   ",
      "  ( ●‿● )  ",
      "  /|♣ |\\  ",
      "   /  \\   ",
    },
  },
  skills = "h j k l",
  goal = "Walk onto the glowing letter. The ◇ marks show where to go next.",
  glyph = "◆",
  glyph_next = "◇",
  forbid = {
    "<Left>", "<Right>", "<Up>", "<Down>", "<Home>", "<End>", "<PageUp>", "<PageDown>",
    "w", "b", "e", "W", "B", "E", "0", "^", "$", "G", "gg", "H", "M", "L",
    "f", "F", "t", "T", "{", "}", "+", "-", "_", "|", "<CR>", "<BS>", "/", "?", "n", "N",
    "i", "a", "I", "A", "o", "O",
  },
  -- Friendlier words than "not allowed" for keys a beginner presses by habit.
  forbid_notes = {
    i = "i starts typing (insert mode). Here you walk: stay in normal mode and use h j k l.",
    a = "a starts typing (insert mode). Here you walk: stay in normal mode and use h j k l.",
    I = "I starts typing (insert mode). Here you walk with h j k l.",
    A = "A starts typing (insert mode). Here you walk with h j k l.",
    o = "o opens a new line to type on. Here you walk with h j k l.",
    O = "O opens a new line to type on. Here you walk with h j k l.",
  },
  quests = {
    (function()
      local challenges, fresh = quest("meadows.q1", ALL, {
        targets = { 3, 5 }, rows = { 1, 5 }, cols = 8, min_dist = 3, gentle = true,
        hint = "j has a tail hanging down: down. k reaches up: up." })
      return {
        name = "The Forest Edge",
        talk = {
          "Arrow keys won't help you in this forest. Rest your right hand on j k l ; (feel the bump on j) and walk with four keys: h left, j down, k up, l right.",
          "We foresters keep our records as code, and lanterns hang all over the pages. Walk onto each glowing letter. If letters start appearing instead, you're typing: press Esc and you're walking again.",
        },
        teach = {
          keys = { { "h", "←" }, { "j", "↓" }, { "k", "↑" }, { "l", "→" } },
          hands = "Index finger on j, middle on k, ring on l. Index reaches left for h. j has a tail hanging down; k reaches up.",
          job = "Light every lantern on 3 pages of code, in order. 3 to 5 lanterns per page, new spots every visit.",
        },
        challenges = challenges,
        fresh = fresh,
      }
    end)(),
    (function()
      local challenges, fresh = quest("meadows.q2", ALL, {
        targets = { 3, 5 }, rows = { 6, 24 }, cols = 20, min_dist = 8, counts = true,
        hint = "Read the relative number on the left, type it, then j or k." })
      return {
        name = "The Counting Stones",
        counts = true,
        talk = {
          "The Counting Stones are far apart. Pressing j nine times? Your fingers will file a complaint.",
          "Type a number first: 9j walks nine rows in two keys. The numbers down the left side tell you how far each line is.",
        },
        teach = {
          keys = { { "7j", "7 ↓" }, { "4k", "4 ↑" }, { "12l", "12 →" } },
          hands = "Reach up to the number row with the nearest finger, then straight back home.",
          job = "Light the lanterns on 3 pages. They're far apart, so use counts for the long walks.",
        },
        challenges = challenges,
        fresh = fresh,
      }
    end)(),
    (function()
      local challenges, fresh = quest("meadows.q3", ALL, {
        targets = { 4, 7 }, rows = { 1, 25 }, cols = 40, min_dist = 6, counts = true,
        time_limit = 45, hint = "Plan the whole route first, then go." })
      return {
        name = "Lantern Night",
        kind = "practice",
        optional = true,
        counts = true,
        talk = {
          "Night falls and every lantern in the forest needs lighting before the clock runs out. Short hops with single keys, long walks with counts, and no wasted steps.",
        },
        teach = {
          keys = { { "h", "←" }, { "j", "↓" }, { "k", "↑" }, { "l", "→" }, { "12j", "count" } },
          hands = "Count with your eyes before your fingers move.",
          job = "4 to 7 lanterns per page, 3 pages, 45 seconds each. Different every night: come back any time.",
        },
        challenges = challenges,
        fresh = fresh,
      }
    end)(),
  },
  side_talk = "Back for more walking? The forest grew new clearings overnight. It does that.",
  side_teach = {
    keys = { { "h", "←" }, { "j", "↓" }, { "k", "↑" }, { "l", "→" }, { "7j", "count" } },
    hands = "Home row. Always home row.",
    job = "Five random pages of lanterns. Beat par for the bonus.",
  },
  side = function(rand)
    local list = {}
    for i = 1, 5 do
      list[i] = field("meadows.side." .. i, ALL[rand(1, #ALL)], {
        targets = rand(3, 6),
        rows = { 1, rand(10, 25) },
        cols = 30,
        min_dist = 4,
        counts = true,
        hint = "Counts for long walks, single keys for short hops.",
      }, rand)
    end
    return list
  end,
  boss = {
    name = "The Hollow Stag",
    talk = {
        "Once a day the Hollow Stag runs through the Old Hollow and leaves eight glowing tracks, all over its page.",
        "Follow every track before they fade. You have sixty seconds. Use counts, not hammering.",
    },
    teach = {
      keys = { { "h", "←" }, { "j", "↓" }, { "k", "↑" }, { "l", "→" }, { "9j", "count" } },
      hands = "Home row, eyes on the screen. Read the relative numbers.",
      job = "Collect all 8 tracks in 60 seconds.",
    },
    challenge = field("meadows.boss", "hollow", BOSS),
    fresh = function(rand)
      return field("meadows.boss", "hollow", BOSS, rand)
    end,
  },
}
