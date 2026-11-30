-- Zone 1: Homerow Forest. h j k l only, on pages of real code (TypeScript and
-- Lua, 60-100 lines). The forest keeps its records as code, so you learn to
-- move through the text you will read every day. Lanterns are placed from
-- fixed seeds, so every challenge is stable (and tested), but each differs.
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
    for _ = 1, opts.targets do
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
    if #targets == opts.targets then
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

local function quest(prefix, list, opts)
  local out = {}
  for i, page in ipairs(list) do
    out[i] = field(string.format("%s.%02d", prefix, i), page, opts)
  end
  return out
end

local ALL = { "lantern", "trail", "ranger", "camp", "weather", "hollow" }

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
    {
      name = "The Forest Edge",
      talk = {
        "Ah, you're awake. Arrow keys? You won't need them. They don't work in this forest anyway.",
        "Rest your right hand on j k l ;. Feel the little bump on j? That's home. Your index finger lives there.",
        "h is on the left, so it goes left. l is on the right, so it goes right. j has a tail hanging down: down. k reaches up: up.",
        "One rule of the forest: these keys walk only in normal mode, where you start. If letters start appearing instead, you're typing (insert mode). Press Esc and you're walking again.",
        "We foresters write everything down as code. Don't read it yet, just walk through it.",
        "Three lanterns hang on every page. Walk onto the glowing one, then the dim ◇ shows the next.",
      },
      teach = {
        keys = { { "h", "←" }, { "j", "↓" }, { "k", "↑" }, { "l", "→" } },
        hands = "Index finger on j (the bump), middle on k, ring on l. Index reaches left for h. Eyes on the screen.",
        job = "Walk onto each glowing letter, in order. Three lanterns per page, six pages. No numbers yet.",
      },
      challenges = quest("meadows.q1", { "lantern", "trail", "ranger", "lantern", "trail", "ranger" }, {
        targets = 3, rows = { 1, 4 }, cols = 6, min_dist = 3, gentle = true,
        hint = "j looks like a hook pointing down. k is up." }),
    },
    {
      name = "Mossy Trail",
      talk = {
        "Further in, the lanterns come in fours and the pages get longer.",
        "Plan before you move. A straight line costs fewer steps than a wiggle. Short lines pull you left, but j and k remember where you wanted to be.",
      },
      teach = {
        keys = { { "h", "←" }, { "j", "↓" }, { "k", "↑" }, { "l", "→" } },
        hands = "Keep your wrist still. Only the fingers move.",
        job = "Light four lanterns per page, in order, by the shortest path.",
      },
      challenges = quest("meadows.q2", { "camp", "weather", "lantern", "trail", "ranger", "camp" }, {
        targets = 4, rows = { 1, 6 }, cols = 10, min_dist = 4, gentle = true,
        hint = "Go straight: rows first, then columns." }),
    },
    {
      name = "The Counting Stones",
      counts = true,
      talk = {
        "The Counting Stones are far apart. Pressing j nine times? Your fingers will file a complaint.",
        "Type a number first: 9j walks nine rows in two keys. The numbers down the left side count for you.",
      },
      teach = {
        keys = { { "7j", "7 ↓" }, { "4k", "4 ↑" }, { "12l", "12 →" } },
        hands = "Reach up to the number row with the nearest finger, then straight back home.",
        job = "Four lanterns per page, far apart. Use counts for the long walks.",
      },
      challenges = quest("meadows.q3", { "ranger", "hollow", "weather", "trail", "camp", "lantern" }, {
        targets = 4, rows = { 6, 24 }, cols = 20, min_dist = 8, counts = true,
        hint = "Read the relative number on the left, type it, then j or k." }),
    },
    {
      name = "Fern Hollow",
      kind = "practice",
      optional = true,
      counts = true,
      talk = {
        "Fern Hollow is where foresters practise. Same keys, longer pages, five lanterns at a time.",
        "Nobody's watching, so take your time. Then take less of it.",
      },
      teach = {
        keys = { { "h", "←" }, { "j", "↓" }, { "k", "↑" }, { "l", "→" }, { "5j", "count" } },
        hands = "If your hand drifts, find the bump on j again.",
        job = "Light five lanterns per page. Use counts where they save keys.",
      },
      challenges = quest("meadows.q4", { "camp", "weather", "camp", "weather", "camp", "weather" }, {
        targets = 5, rows = { 2, 20 }, cols = 24, min_dist = 4, counts = true,
        hint = "Short hops: repeat the key. Long walks: type a count." }),
    },
    {
      name = "Lantern Night",
      kind = "mixed",
      optional = true,
      counts = true,
      talk = {
        "Night falls on the forest. The lanterns still need lighting, and now there are six per page.",
        "Mix everything you've learned: short hops, long counted walks, and no wasted steps.",
      },
      teach = {
        keys = { { "h", "←" }, { "j", "↓" }, { "k", "↑" }, { "l", "→" }, { "12l", "count" } },
        hands = "Count with your eyes before your fingers move.",
        job = "Six lanterns per page, 45 seconds each.",
      },
      challenges = quest("meadows.q5", ALL, {
        targets = 6, rows = { 1, 25 }, cols = 40, min_dist = 6, counts = true,
        time_limit = 45, hint = "Plan the whole route first, then go." }),
    },
  },
  side_talk = "Back for more walking? The forest grew new clearings overnight. It does that.",
  side_teach = {
    keys = { { "h", "←" }, { "j", "↓" }, { "k", "↑" }, { "l", "→" }, { "7j", "count" } },
    hands = "Home row. Always home row.",
    job = "Five fresh pages of lanterns. Beat par for the bonus.",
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
    challenge = field("meadows.boss", "hollow", { targets = 8, rows = { 4, 25 }, cols = 40, min_dist = 6,
      counts = true, time_limit = 60, hint = "Read the relative number, type it, then j or k." }),
  },
}
