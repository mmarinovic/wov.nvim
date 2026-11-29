-- Zone 1: Homerow Forest. h j k l only. Grids are generated from fixed
-- seeds, so every challenge is stable (and tested), but each one differs.

local util = require("wov.util")

local DOT = "·" -- 2 bytes in UTF-8
local W = #DOT

local function axis(n, pos, neg, counts)
  if n == 0 then
    return ""
  end
  local key = n > 0 and pos or neg
  n = math.abs(n)
  if counts and n > 2 then
    return n .. key
  end
  return string.rep(key, n)
end

--- Build a grid challenge. Positions are { row, char_col } (1-based row, 0-based char).
local function grid(id, opts, rand)
  rand = rand or util.rng(util.seed_of(id))
  local rows, cols = opts.rows, opts.cols
  local line = string.rep(DOT, cols)
  local start = {}
  for i = 1, rows do
    start[i] = line
  end
  local function pick(avoid)
    while true do
      local p = { rand(1, rows), rand(0, cols - 1) }
      local ok = true
      for _, q in ipairs(avoid) do
        local d = math.abs(p[1] - q[1]) + math.abs(p[2] - q[2])
        if d < (opts.min_dist or 2) or d > (opts.max_dist or 1e9) and q == avoid[#avoid] then
          ok = false
        end
      end
      if ok then
        return p
      end
    end
  end
  local cur = pick({})
  local seen = { cur }
  local targets, segments = {}, {}
  local at = cur
  for _ = 1, opts.targets do
    local t = pick(seen)
    seen[#seen + 1] = t
    segments[#segments + 1] = axis(t[1] - at[1], "j", "k", opts.counts) .. axis(t[2] - at[2], "l", "h", opts.counts)
    targets[#targets + 1] = { t[1], t[2] * W }
    at = t
  end
  return {
    id = id,
    kind = "move",
    ft = "text",
    start = start,
    cursor = { cur[1], cur[2] * W },
    target = #targets == 1 and targets[1] or targets,
    solution = #segments == 1 and segments[1] or segments,
    par = util.count_keys(segments),
    hint = opts.hint,
    time_limit = opts.time_limit,
  }
end

local function quest(prefix, n, opts)
  local list = {}
  for i = 1, n do
    list[i] = grid(string.format("%s.%02d", prefix, i), opts)
  end
  return list
end

return {
  id = "meadows",
  name = "Homerow Forest",
  tagline = "A quiet starter forest. Every journey begins with a single j.",
  story = "You wake at the forest edge with four keys and no arrows. Follow the glowing marks through the trees to the Old Hollow.",
  learn = "Move the cursor with h j k l, your fingers never leave the home row. Then multiply moves with counts like 7j.",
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
  goal = "Collect the glowing ◆",
  glyph = "◆",
  glyph_next = "◇",
  forbid = {
    "<Left>", "<Right>", "<Up>", "<Down>", "<Home>", "<End>", "<PageUp>", "<PageDown>",
    "w", "b", "e", "W", "B", "E", "0", "^", "$", "G", "gg", "H", "M", "L",
    "f", "F", "t", "T", "{", "}", "+", "-", "_", "|", "<CR>", "<BS>", "/", "?", "n", "N",
  },
  quests = {
    {
      name = "The Forest Edge",
      talk = {
        "Ah, you're awake. Arrow keys? You won't need them. They don't work in this forest anyway.",
        "Rest your right hand on j k l ;. Feel the little bump on j? That's home. Your index finger lives there.",
        "The lanterns along the forest edge have gone dark. Walk onto each glowing one to light it.",
      },
      teach = {
        keys = { { "h", "←" }, { "j", "↓" }, { "k", "↑" }, { "l", "→" } },
        hands = "Index finger on j (the bump), middle on k, ring on l. Index reaches left for h. Eyes on the screen.",
        job = "Walk onto the glowing ◆. One lantern per clearing, six clearings.",
      },
      challenges = quest("meadows.q1", 6, { rows = 7, cols = 20, targets = 1, min_dist = 2, max_dist = 7,
        hint = "j looks like a hook pointing down. k is up." }),
    },
    {
      name = "Mossy Trail",
      talk = {
        "Further in, the lanterns come in threes. The dim ◇ shows where to go next.",
        "Plan before you move. A straight line costs fewer steps than a wiggle.",
      },
      teach = {
        keys = { { "h", "←" }, { "j", "↓" }, { "k", "↑" }, { "l", "→" } },
        hands = "Keep your wrist still. Only the fingers move.",
        job = "Light three lanterns in order, by the shortest path.",
      },
      challenges = quest("meadows.q2", 6, { rows = 9, cols = 26, targets = 3, min_dist = 3, max_dist = 9,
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
        job = "Light three lanterns per field. Use counts for the long walks.",
      },
      challenges = quest("meadows.q3", 6, { rows = 14, cols = 36, targets = 3, min_dist = 8, counts = true,
        hint = "Count the rows (relative numbers help), then type the count before j or k." }),
    },
    {
      name = "Fern Hollow",
      kind = "practice",
      optional = true,
      counts = true,
      talk = {
        "Fern Hollow is where foresters practise. Same keys, bigger fields, four lanterns at a time.",
        "Nobody's watching, so take your time. Then take less of it.",
      },
      teach = {
        keys = { { "h", "←" }, { "j", "↓" }, { "k", "↑" }, { "l", "→" }, { "5j", "count" } },
        hands = "If your hand drifts, find the bump on j again.",
        job = "Light four lanterns per field. Use counts where they save keys.",
      },
      challenges = quest("meadows.q4", 6, { rows = 12, cols = 32, targets = 4, min_dist = 4, counts = true,
        hint = "Short hops: repeat the key. Long walks: type a count." }),
    },
    {
      name = "Lantern Night",
      kind = "mixed",
      optional = true,
      counts = true,
      talk = {
        "Night falls on the forest. The lanterns still need lighting, and now there are five per field.",
        "Mix everything you've learned: short hops, long counted walks, and no wasted steps.",
      },
      teach = {
        keys = { { "h", "←" }, { "j", "↓" }, { "k", "↑" }, { "l", "→" }, { "12l", "count" } },
        hands = "Count with your eyes before your fingers move.",
        job = "Five lanterns per field, 45 seconds each.",
      },
      challenges = quest("meadows.q5", 6, { rows = 15, cols = 40, targets = 5, min_dist = 6, counts = true,
        time_limit = 45, hint = "Plan the whole route first, then go." }),
    },
  },
  side_talk = "Back for more walking? The forest grew new clearings overnight. It does that.",
  side_teach = {
    keys = { { "h", "←" }, { "j", "↓" }, { "k", "↑" }, { "l", "→" }, { "7j", "count" } },
    hands = "Home row. Always home row.",
    job = "Five fresh fields of lanterns. Beat par for the bonus.",
  },
  side = function(rand)
    local list = {}
    for i = 1, 5 do
      list[i] = grid("meadows.side." .. i, {
        rows = rand(8, 15),
        cols = rand(20, 40),
        targets = rand(2, 5),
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
        "Once a day the Hollow Stag runs through the Old Hollow and leaves eight glowing tracks.",
        "Follow every track before they fade. You have sixty seconds. Use counts, not hammering.",
    },
    teach = {
      keys = { { "h", "←" }, { "j", "↓" }, { "k", "↑" }, { "l", "→" }, { "9j", "count" } },
      hands = "Home row, eyes on the screen. Read the relative numbers.",
      job = "Collect all 8 tracks in 60 seconds.",
    },
    challenge = grid("meadows.boss", { rows = 16, cols = 44, targets = 8, min_dist = 6, counts = true,
      time_limit = 60, hint = "Read the relative number, type it, then j or k." }),
  },
}
