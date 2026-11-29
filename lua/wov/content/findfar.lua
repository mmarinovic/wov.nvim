-- Zone 3: Findfar Cliffs. 0 ^ $, f F t T, ; and ,.
--
-- The solver keeps no memory of the last f/t search, so `;` and `,` are given
-- to it only inside self-contained motions ("fa;", "Ta,"), and counted finds
-- ("3fa") cover longer repeats. Hand-written solutions may use `;` across
-- targets; those pars are worked out by hand and noted next to them.

local D = require("wov.dsl")
local gen = require("wov.gen")
local prose = require("wov.content.prose")

local WORD_KEYS = { "w", "b", "e", "W", "B", "E", "ge", "gE" }
local FIND_KEYS = { "f", "F", "t", "T", ";", "," }

--- Counted variants n..key for n in 2..max.
local function counted(keys, max)
  local out = {}
  for _, k in ipairs(keys) do
    out[#out + 1] = k
    for n = 2, max do
      out[#out + 1] = n .. k
    end
  end
  return out
end

-- Line motions: 0 ^ $ and j k, with counts (3$ ends two lines down).
local LINE = vim.list_extend({ "0", "^" }, counted({ "$", "j", "k" }, 9))

--- Distinct characters of `texts` (strings or lists of lines), markers removed.
local function chars_of(texts)
  local seen, out = {}, {}
  local function add(s)
    s = s:gsub(D.CURSOR, ""):gsub(D.TARGET, "")
    for c in s:gmatch(".") do
      if not seen[c] and c ~= "\n" then
        seen[c] = true
        out[#out + 1] = c
      end
    end
  end
  for _, t in ipairs(texts) do
    if type(t) == "table" then
      for _, l in ipairs(t) do
        add(l)
      end
    else
      add(t)
    end
  end
  return out
end

--- Find motions over `chars` for the given ops, with ; , repeats and counts.
local function finds(ops, chars, max_count)
  local out = {}
  for _, op in ipairs(ops) do
    for _, c in ipairs(chars) do
      local m = op .. c
      vim.list_extend(out, { m, m .. ";", m .. ";;", m .. "," })
      for n = 3, max_count do
        out[#out + 1] = n .. m
      end
    end
  end
  -- Bare repeats: the solver tracks the last find, so "fa j ;" is searched too.
  vim.list_extend(out, { ";", ",", "2;", "2," })
  return out
end

local function concat(...)
  local out = {}
  for _, l in ipairs({ ... }) do
    vim.list_extend(out, l)
  end
  return out
end

-- Per-quest forbidden keys, on top of the zone list: word hops stay home in
-- Wordwood, and keys are unlocked as they are taught.
local NO_FIND = concat(WORD_KEYS, FIND_KEYS)
local NO_TILL = concat(WORD_KEYS, { "t", "T" })

local function maker(ft_default, forbid)
  return function(id, text, solution, par, hint, ft)
    return D.move({
      id = id,
      ft = ft or ft_default,
      text = text,
      solution = solution,
      par = par,
      hint = hint,
      forbid = forbid,
    })
  end
end

local m1 = maker("text", NO_FIND)
local m2 = maker("text", NO_TILL)
local m3 = maker("text", WORD_KEYS)
local m5 = maker("text", nil)

local Q1 = {
  m1("findfar.q1.01", [[
▮The path to the cliffs starts behind the inn◎.]], "$", 1, "$ jumps to the last character of the line."),
  m1("findfar.q1.02", [[
    ◎Keep one hand on the ro▮pe at all times.]], "^", 1, "^ lands on the first character that is not a space."),
  m1("findfar.q1.03", [[
◎    and mind the loose stones near the ▮edge.]], "0", 1, "0 is the very first column, spaces and all."),
  m1("findfar.q1.04", [[
function climb(height: number) {
  ▮const rope = height * 2;
  return rope◎;
}]], "2$", 2, "A count before $ goes down lines first: 2$ is the end of the next line.", "typescript"),
  m1("findfar.q1.05", [[
Gulls nest on the upper ledges▮.
    ◎They steal sandwiches from careless climbers◎.
◎    and laugh about it all afternoon.]], { "j^", "$", "j0" }, 5, "j keeps its column, then 0 ^ $ finish the job."),
  m1("findfar.q1.06", [[
▮export const routes = {
  home: "/",
  map: "/map",
  quests: "/quests",
  ◎settings: "/settings",
◎};]], { "4j^", "j0" }, 5, "4j drops four lines, ^ skips the indent.", "typescript"),
}

local Q2 = {
  m2("findfar.q2.01", [[
▮Bring water, a hat, and a ◎kite for the windy part.]], "fk", 2, "f then a letter: the cursor flies to the next k."),
  m2("findfar.q2.02", [[
The lookout has ninety stai◎rs and one wobbly ba▮nister.]], "Fr", 2, "F looks backwards. The closest r behind you is in stairs."),
  m2("findfar.q2.03", [[
▮const peak = map.regions.north◎.peaks[0];]], "3f.", 3, "Three dots ahead: f. then ; ; works, and so does 3f.", "typescript"),
  m2("findfar.q2.04", [[
Gulls take bread◎, cheese◎, olives, and anything shiny▮.]], { "3F,", "," }, 4,
    "After F, the , key repeats the search the other way: forward."),
  -- par 4 by hand: the first comma costs 3 keys (3F, or 0f,), the second
  -- then costs 1 (, or ;), and no single key reaches either.
  m2("findfar.q2.05", [[
Gull's Lookout is windy.
▮Hold your hat and your map,
and never lean over the ◎rail.]], "3$Fr", 4, "Go to the end of the line below, then look back with F."),
  m2("findfar.q2.06", [[
▮if (wind > 30) { lowerSail◎(0.5); }]], "f(;", 3, "f( stops at the first bracket, ; jumps to the next one.", "typescript"),
}

local Q3 = {
  m3("findfar.q3.01", [[
▮Tie the rope to the pos◎t, then test it twice.]], "t,", 2, "t stops just before the character: one short of the comma."),
  m3("findfar.q3.02", [[
saveRope(◎length)▮;]], "T(", 2, "T looks back and stops just after the bracket.", "typescript"),
  m3("findfar.q3.03", [[
▮The bridge has forty planks, and the fortieth one is lazy◎.]], "$", 1, "Sometimes the old keys win: $ is one key."),
  m3("findfar.q3.04", [[
tie(knots[◎index], ropes[index])▮;]], "T[;", 3, "T[ stops after the nearest bracket behind you, ; repeats it.", "typescript"),
  m3("findfar.q3.05", [[
Halfway across, the wind picks up.
▮Do not look down, look at the far post,
and count the knots you pas◎s.]], "jt.", 3, "j keeps column 0, then t. stops one short of the period."),
  -- par 3 by hand: no single key reaches either mark, and after t: the
  -- second one is a single ; away.
  m3("findfar.q3.06", [[
▮bridge.cross({ spee◎d: "slow", loo◎k: "ahead" });]], { "t:", ";" }, 3,
    "t: stops before the colon. ; finds the next colon, and t stops before it again.", "typescript"),
}

local Q4 = {
  m3("findfar.q4.01", [[
▮The wind up here has opinions about hats.
It took mine on Tuesday and waved it at me f◎rom a gull.]], "jfr", 3, "j keeps column 0, and the first r on that line is the one."),
  m3("findfar.q4.02", [[
## Packing list
▮- rope, two lengths
- a spyglas◎s, polished
- bread for the gulls (a bribe)]], "jt,", 3, "j first, then t, stops before the comma.", "markdown"),
  m3("findfar.q4.03", [[
▮If you hear singing from the rocks, it is only Oswin practising his s◎cales.]], "$Fc", 3,
    "From the end, the c you want is the nearest one behind."),
  m3("findfar.q4.04", [[
The ferry ◎leaves at dawn, the ◎cart at noon, and the patient walker whenever▮.]], { "0fl", "fc" }, 5,
    "0 first, then find forward."),
  m3("findfar.q4.05", [[
    The last signpost points in three directions.
▮One says cliffs, one says sea, one says ◎maybe.]], "fm", 2, "Only one m ahead of you. Look for the rare letters."),
  m3("findfar.q4.06", [[
▮Halfway up, the trail splits around a boulder◎.
    ◎Left is shorter. Right has a bench◎.]], { "$", "j^", "$" }, 4, "Ends and beginnings: $ ^ $."),
}

local Q5 = {
  m5("findfar.q5.01", [[
▮const ledge = cliffs.find((c) => c.height > 200 && c.◎safe);]], "ta", 2,
    "The only a ahead is right after the mark: t stops before it.", "typescript"),
  m5("findfar.q5.02", [[
▮Three ravens live under the eastern ledge.
They trade shiny things for bread crumbs.
Nobody has ever won a trade with them.
The ravens keep a ledger, and it is always in their favour◎.]], "4$", 2, "A count on $ goes down first: 4$ is the end of the fourth line."),
  m5("findfar.q5.03", [[
▮function belay(rope: Rope, anchor: Anchor): ◎Knot {]], "5W", 2, "W hops whole WORDs, punctuation and all: five of them.", "typescript"),
  m5("findfar.q5.04", [[
Never trust a cliff that ▮smiles.
Never trust a gull that waits.
And never, ever trust a map drawn by a ◎goat.]], "3$b", 3, "3$ is the end of the line two below. Then b hops back a word."),
  m5("findfar.q5.05", [[
▮const path = ["ledge", "bridge", "◎lookout", "summit"];]], "fl;", 3, "The second l ahead: f then ;.", "typescript"),
  m5("findfar.q5.06", [[
    ▮The descent takes longer than the climb,
    because the view keeps stopping you.
    ◎Everyone says they will not look back,
    and everyone looks back◎.]], { "2j", "2$" }, 4, "j keeps the column. Then 2$ for the end of the next line."),
}

local zone_forbid = {
  "h", "l", "<Left>", "<Right>", "<Up>", "<Down>", "<Home>", "<End>", "<PageUp>", "<PageDown>",
  "<BS>", "<Space>", "<CR>", "+", "-", "_", "|", "(", ")", "{", "}", "%", "/", "?", "n", "N", "*", "#",
  "G", "gg", "H", "M", "L", "g_",
}

local function texts_of(list)
  local texts = {}
  for _, ch in ipairs(list) do
    texts[#texts + 1] = ch.start
  end
  return texts
end

local ALL_FIND = { "f", "F", "t", "T" }
local WORDS = counted(WORD_KEYS, 9)

local boss = D.move({
  id = "findfar.boss",
  ft = "text",
  time_limit = 90,
  forbid = WORD_KEYS,
  text = [[
▮The wyrm Vertigo sleeps on the highest ledge of Findfar.
    It wakes when climbers dither, ◎sway, or count their steps aloud.
Feed it nothing. Do not look it in the eye◎.
Spot the next hold, jump to it, and keep m◎oving.
    Its tail sweeps the path from left to right, ◎twice;
the ◎second sweep is the dangerous one.
At the top, ring the bell ◎(once is plenty) and wave.]],
  solution = { "j3fs", "2$", "jFo", "jtw", "^j", "jf(" },
  par = 17,
  hint = "Spot a rare character near each mark. j keeps your column, so line up first.",
})

local BOSS_MOTIONS = concat(LINE, finds(ALL_FIND, chars_of({ boss.start }), 9))

--- Side quests: fresh prose and TypeScript every time.
local TS_LINES = {
  'const %s = await fetchCliff("%s", { depth: %d });',
  "if (%s.height > %d) { warn(\"%s is steep\"); }",
  "export function %s(rope: Rope): number { return rope.length * %d; }",
}
local TS_NAMES = { "ledge", "summit", "lookout", "bridge", "crag", "outcrop" }

local function non_space_cols(line)
  local cols = {}
  for i = 1, #line do
    if line:sub(i, i) ~= " " then
      cols[#cols + 1] = i - 1
    end
  end
  return cols
end

-- A small model of this zone's motions on plain ASCII lines (no tabs), so
-- side quests get exact pars instantly instead of driving Neovim through the
-- general solver. It knows 0 ^ $ (with counts), j k (with counts, keeping
-- the wanted column) and f F t T with counts; a count of 2 is written as a
-- ; repeat. The tests replay every generated solution in real Neovim.
local INF = math.huge

local function model_moves(lines, st)
  local r, c, want = st[1], st[2], st[3]
  local line = lines[r]
  local out = {}
  local function add(keys, nr, nc, nw)
    out[#out + 1] = { keys, #keys, { nr, nc, nw } } -- plain ASCII: one byte per key
  end
  add("0", r, 0, 0)
  local fnb = (line:find("%S") or 1) - 1
  add("^", r, fnb, fnb)
  for n = 1, 9 do
    local pre = n == 1 and "" or tostring(n)
    local rr = r + n - 1
    if lines[rr] then
      add(pre .. "$", rr, math.max(#lines[rr] - 1, 0), INF)
    end
    for _, dir in ipairs({ { "j", 1 }, { "k", -1 } }) do
      local jr = r + n * dir[2]
      if lines[jr] then
        add(pre .. dir[1], jr, math.max(math.min(want, #lines[jr] - 1), 0), want)
      end
    end
  end
  -- occurrences of each character right and left of the cursor
  local right, left = {}, {}
  for i = c + 2, #line do
    local ch = line:sub(i, i)
    right[ch] = right[ch] or {}
    table.insert(right[ch], i - 1)
  end
  for i = c, 1, -1 do
    local ch = line:sub(i, i)
    left[ch] = left[ch] or {}
    table.insert(left[ch], i - 1)
  end
  local function keys_for(op, ch, n)
    if n == 1 then
      return op .. ch
    elseif n == 2 then
      return op .. ch .. ";"
    end
    return n .. op .. ch
  end
  for ch, list in pairs(right) do
    for n = 1, math.min(#list, 9) do
      local q = list[n]
      add(keys_for("f", ch, n), r, q, q)
      if q - 1 > c then
        add(keys_for("t", ch, n), r, q - 1, q - 1)
      end
    end
  end
  for ch, list in pairs(left) do
    for n = 1, math.min(#list, 9) do
      local q = list[n]
      add(keys_for("F", ch, n), r, q, q)
      if q + 1 < c then
        add(keys_for("T", ch, n), r, q + 1, q + 1)
      end
    end
  end
  return out
end

--- Cheapest path from state `from` to position `to`: cost, keys, end state.
local function model_path(lines, from, to)
  local function key(p)
    return p[1] .. ":" .. p[2] .. ":" .. tostring(p[3])
  end
  local dist, prev = { [key(from)] = 0 }, {}
  local buckets = { [0] = { from } }
  for d = 0, 40 do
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
        for _, mv in ipairs(model_moves(lines, p)) do
          local q, nd = mv[3], d + mv[2]
          local qk = key(q)
          if not dist[qk] or dist[qk] > nd then
            dist[qk] = nd
            prev[qk] = { pk, mv[1] }
            buckets[nd] = buckets[nd] or {}
            table.insert(buckets[nd], q)
          end
        end
      end
    end
  end
end

local function model_move(spec)
  local at = { spec.cursor[1], spec.cursor[2], spec.cursor[2] }
  local total, segs = 0, {}
  for _, t in ipairs(spec.targets) do
    local d, seq, reached = model_path(spec.lines, at, t)
    if not d or d == 0 then
      return nil
    end
    total, segs[#segs + 1], at = total + d, seq, reached
  end
  return {
    id = spec.id,
    kind = "move",
    ft = spec.ft or "text",
    start = spec.lines,
    cursor = spec.cursor,
    target = #spec.targets == 1 and spec.targets[1] or spec.targets,
    solution = #segs == 1 and segs[1] or segs,
    par = total,
    hint = spec.hint,
    forbid = WORD_KEYS,
  }
end

local function side_move(rand, id, lines, ntargets, ft)
  return gen.retry(8, function()
    local cursor = { rand(1, #lines), 0 }
    local cc = non_space_cols(lines[cursor[1]])
    cursor[2] = cc[rand(1, #cc)]
    local targets, seen = {}, { [cursor[1] .. ":" .. cursor[2]] = true }
    for _ = 1, ntargets do
      local r = rand(1, #lines)
      local cols = non_space_cols(lines[r])
      local c = cols[rand(1, #cols)]
      if seen[r .. ":" .. c] then
        return nil
      end
      seen[r .. ":" .. c] = true
      targets[#targets + 1] = { r, c }
    end
    return model_move({
      id = id,
      ft = ft,
      lines = lines,
      cursor = cursor,
      targets = targets,
      hint = "Spot a rare character next to the mark, then f, t or their capitals.",
    })
  end)
end

local function side(rand)
  local s = gen.sample(rand, prose.sentences, 6)
  local out = {}
  out[#out + 1] = side_move(rand, "findfar.side.1", { s[1] }, 1)
  out[#out + 1] = side_move(rand, "findfar.side.2", { s[2] }, 2)
  out[#out + 1] = side_move(rand, "findfar.side.3", { s[3], "    " .. s[4] }, 2)
  local name = gen.pick(rand, TS_NAMES)
  local tpl = gen.pick(rand, TS_LINES)
  local ts
  if tpl:find("fetchCliff") then
    ts = tpl:format(name, gen.pick(rand, TS_NAMES), rand(2, 90))
  elseif tpl:find("warn") then
    ts = tpl:format(name, rand(10, 900), name)
  else
    ts = tpl:format(name, rand(2, 9))
  end
  out[#out + 1] = side_move(rand, "findfar.side.4", { ts }, 1, "typescript")
  out[#out + 1] = side_move(rand, "findfar.side.5", { s[5], "    " .. s[6] }, 3)
  return out
end

return {
  id = "findfar",
  name = "Findfar Cliffs",
  tagline = "Sheer cliffs, long lines. Spot your landing, then leap.",
  story = "The trail climbs onto cliffs where every ledge is one long line. Shuffling sideways is banned up here: you spot a character and jump straight to it.",
  learn = "Jump along a line with 0 ^ $, find characters with f F t T, and repeat a find with ; and ,.",
  skills = "0 ^ $  f F t T  ; ,",
  goal = "Land on the marked character",
  motions = LINE,
  forbid = zone_forbid,
  giver = {
    name = "Fenna Farsight",
    portrait = {
      "   .---.   ",
      "  ( o_O)=o ",
      "  /|   |\\  ",
      "   |___|   ",
      "   /   \\   ",
    },
  },
  quests = {
    {
      name = "The Ledge Steps",
      talk = {
        "Welcome to Findfar. I'm Fenna; I watch the ledges so nobody else has to fall off them.",
        "Up here h and l are banned. Inching along a cliff is how you meet the ground.",
        "Start with the ends of each ledge: 0 is the very edge, ^ the first real foothold, $ the far end.",
      },
      teach = {
        keys = { { "0", "line start" }, { "^", "first non-blank" }, { "$", "line end" } },
        hands = "0 and $ sit on the number row: ring finger for 0, left index for $ (with Shift). j and k still work for lines.",
        job = "Land on each marked character with 0, ^, $ and j k.",
      },
      motions = LINE,
      challenges = Q1,
    },
    {
      name = "Gull's Lookout",
      talk = {
        "From the lookout you spot a character and fly to it. f is forward, F is backward.",
        "Missed? ; repeats the last find, and , repeats it the other way. The gulls taught me that.",
      },
      teach = {
        keys = { { "fx", "find x →" }, { "Fx", "find x ←" }, { ";", "repeat" }, { ",", "repeat back" } },
        hands = "f is under your left index finger, no reach at all. ; is your right pinky's home key.",
        job = "Spot a rare character at or near each mark and find it.",
      },
      motions = concat(LINE, finds({ "f", "F" }, chars_of(texts_of(Q2)), 9)),
      challenges = Q2,
    },
    {
      name = "The Tether Bridge",
      talk = {
        "On the bridge you stop just short. t goes till a character, T goes back till one.",
        "t, lands on the letter before the comma. Very handy when you want to stop before something.",
        "Mix it all now: line ends, finds, tills and repeats.",
      },
      teach = {
        keys = { { "tx", "till x →" }, { "Tx", "till x ←" }, { ";", "repeat" }, { ",", "repeat back" } },
        hands = "t is your left index finger stretched up. Keep the right hand on ; and , for repeats.",
        job = "Reach each mark, choosing between f, t, 0 ^ $ and repeats.",
      },
      motions = concat(LINE, finds(ALL_FIND, chars_of(texts_of(Q3)), 9)),
      challenges = Q3,
    },
    {
      name = "Windward Path",
      kind = "practice",
      optional = true,
      talk = {
        "The windward path is the same craft, new rocks. Keep your eyes ahead of your cursor.",
      },
      teach = {
        keys = { { "f F", "find" }, { "t T", "till" }, { "; ,", "repeat" }, { "0 ^ $", "ends" } },
        hands = "Look first, then press. The fastest find is the one you picked before your finger moved.",
        job = "Practice: land on every mark.",
      },
      motions = concat(LINE, finds(ALL_FIND, chars_of(texts_of(Q4)), 9)),
      challenges = Q4,
    },
    {
      name = "The Long Descent",
      kind = "mixed",
      optional = true,
      talk = {
        "Going down is where old habits come back. Word hops from Wordwood are allowed again here.",
        "Pick the cheapest tool for each mark: a word hop, a find, or a line end.",
      },
      teach = {
        keys = { { "w b e", "words" }, { "W B E", "WORDs" }, { "3j", "count" }, { "f t", "finds" }, { "$", "end" } },
        hands = "Everything you know, no h or l. Count before you leap.",
        job = "Mixed: reach each mark with whatever is cheapest.",
      },
      motions = concat(LINE, WORDS, finds(ALL_FIND, chars_of(texts_of(Q5)), 9)),
      challenges = Q5,
    },
  },
  boss = {
    name = "Vertigo, the Ledge Wyrm",
    talk = {
      "Vertigo coils around the summit and wakes when climbers dither.",
      "Six holds, ninety seconds. Spot, find, leap. Don't look down, look for a rare letter.",
    },
    teach = {
      keys = { { "f F", "" }, { "t T", "" }, { "; ,", "" }, { "0 ^ $", "" }, { "j k", "" } },
      hands = "Line up with j or k first, then find along the line.",
      job = "Hit all 6 marks in 90 seconds.",
    },
    counts = false,
    motions = BOSS_MOTIONS,
    challenge = boss,
  },
  side = side,
  side_talk = "The wind has rearranged the cliffs again. Same keys, new ledges.",
  side_teach = {
    keys = { { "f F", "find" }, { "t T", "till" }, { "; ,", "repeat" }, { "0 ^ $", "ends" } },
    hands = "Look for the rarest character near the mark.",
    job = "Clear the ledges, beat par.",
  },
}
