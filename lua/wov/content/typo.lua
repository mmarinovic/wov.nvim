-- Zone 5: Typo Marshes. x r, dw dd D, cw cc C, u and <C-r>.
-- Every challenge is an edit on prose or Markdown. Solutions are written as
-- segments (motion, edit, motion, edit...) so the authoring check in the
-- scratch verifier can confirm each motion is the shortest one.

local D = require("wov.dsl")
local gen = require("wov.gen")
local util = require("wov.util")
local prose = require("wov.content.prose")

local function e(id, ft, text, want, solution, hint)
  return D.edit({
    id = id,
    ft = ft,
    text = text,
    want = want,
    solution = solution,
    par = util.count_keys(solution),
    hint = hint,
  })
end

local BOSS = { "9e", "x", "9w", "dw", "2w", "cwbad<Esc>", "9eh", "x", "j", "dd", "jw", "dw", "jtM", "D" }

local zone_forbid = {
  "<Left>", "<Right>", "<Up>", "<Down>", "<Home>", "<End>", "<PageUp>", "<PageDown>", "<Del>",
}

---------------------------------------------------------------------------
-- Side quests: one fresh typo per challenge, motion from the solver.
---------------------------------------------------------------------------

local BASE = { "h", "l", "j", "k", "w", "b", "e", "0", "^", "$" }
local COUNTED = { "h", "l", "j", "k", "w", "b", "e" }

--- Motions worth trying to land on `col` of `line`.
local function motions_to(line, col)
  local out = vim.deepcopy(BASE)
  for _, m in ipairs(COUNTED) do
    for n = 2, 9 do
      out[#out + 1] = n .. m
    end
  end
  local function add(op, ch)
    if ch and ch ~= "" and ch ~= "<" and ch ~= " " then
      out[#out + 1] = op .. ch
      out[#out + 1] = "2" .. op .. ch
      out[#out + 1] = "3" .. op .. ch
    end
  end
  add("f", line:sub(col + 1, col + 1))
  add("F", line:sub(col + 1, col + 1))
  add("t", line:sub(col + 2, col + 2))
  add("T", line:sub(col, col))
  return out
end

--- Shortest motion from `cursor` to `pos` in `lines` ("" when already there).
local function motion(lines, cursor, pos)
  if cursor[1] == pos[1] and cursor[2] == pos[2] then
    return ""
  end
  local ch = gen.move({
    id = "typo.side.tmp",
    lines = lines,
    cursor = cursor,
    targets = { pos },
    motions = motions_to(lines[pos[1]], pos[2]),
  })
  return ch and util.join(ch.solution)
end

local WRONG_WORDS = { "turnip", "kettle", "pebble", "walrus", "mitten", "pickle", "teapot", "noodle" }

local function words_of(line)
  local out = {}
  for s, w in line:gmatch("()(%a+)") do
    out[#out + 1] = { col = s - 1, word = w }
  end
  return out
end

local function side_one(rand, id, kind)
  local pair = gen.sample(rand, prose.sentences, 2)
  local row = rand(1, 2)
  local good = pair[row]
  local words = words_of(good)
  local bad, pos, edit
  if kind == "x" then
    local cands = vim.tbl_filter(function(w) return #w.word >= 4 end, words)
    if #cands == 0 then
      return nil
    end
    local w = gen.pick(rand, cands)
    local k = rand(2, #w.word - 1)
    local at = w.col + k - 1 -- 0-based col of the doubled letter
    bad = good:sub(1, at + 1) .. good:sub(at + 1, at + 1) .. good:sub(at + 2)
    pos, edit = at, "x"
  elseif kind == "r" then
    local cands = vim.tbl_filter(function(w) return #w.word >= 4 end, words)
    if #cands == 0 then
      return nil
    end
    local w = gen.pick(rand, cands)
    local at = w.col + rand(1, #w.word - 1)
    local orig = good:sub(at + 1, at + 1)
    local letters = "qzxjvkwy"
    local wrong
    repeat
      local i = rand(1, #letters)
      wrong = letters:sub(i, i)
    until wrong ~= orig
    bad = good:sub(1, at) .. wrong .. good:sub(at + 2)
    pos, edit = at, "r" .. orig
  elseif kind == "dw" then
    local cands = vim.tbl_filter(function(w)
      return good:sub(w.col + #w.word + 1, w.col + #w.word + 1) == " "
    end, words)
    if #cands == 0 then
      return nil
    end
    local w = gen.pick(rand, cands)
    bad = good:sub(1, w.col) .. w.word .. " " .. good:sub(w.col + 1)
    pos, edit = w.col, "dw"
  elseif kind == "D" then
    local tails = { " Or so they say.", " Allegedly.", " Probably.", " Ask anyone.", " Who knows." }
    bad = good .. gen.pick(rand, tails)
    pos, edit = #good, "D"
  elseif kind == "cw" then
    -- A word in the middle (never the last one), swapped for nonsense.
    local cands = {}
    for i = 2, #words - 1 do
      if #words[i].word >= 3 then
        cands[#cands + 1] = words[i]
      end
    end
    if #cands == 0 then
      return nil
    end
    local w = gen.pick(rand, cands)
    local wrong
    repeat
      wrong = gen.pick(rand, WRONG_WORDS)
    until wrong:sub(1, 1) ~= w.word:sub(1, 1) and wrong:sub(-1) ~= w.word:sub(-1)
    bad = good:sub(1, w.col) .. wrong .. good:sub(w.col + #w.word + 1)
    pos, edit = w.col, "cw" .. w.word .. "<Esc>"
  end
  local start = { pair[1], pair[2] }
  start[row] = bad
  local cursor = { row == 1 and 2 or 1, 0 }
  local mv = motion(start, cursor, { row, pos })
  if not mv then
    return nil
  end
  return gen.edit({
    id = id,
    lines = start,
    cursor = cursor,
    want = { pair[1], pair[2] },
    solution = mv == "" and edit or { mv, edit },
  })
end

local function side_dd(rand, id)
  local p = gen.pick(rand, prose.paragraphs)
  local dup = rand(1, #p)
  local start = vim.deepcopy(p)
  table.insert(start, dup + 1, p[dup])
  local cursor = { dup == 1 and #start or 1, 0 }
  local target_row = dup + 1
  local d = target_row - cursor[1]
  local mv = d == 0 and "" or (math.abs(d) == 1 and "" or tostring(math.abs(d))) .. (d > 0 and "j" or "k")
  return gen.edit({
    id = id,
    lines = start,
    cursor = cursor,
    want = vim.deepcopy(p),
    solution = mv == "" and "dd" or { mv, "dd" },
  })
end

local function side(rand)
  local kinds = util.shuffle({ "x", "r", "dw", "D", "cw" }, rand)
  local out = {}
  for i, kind in ipairs(kinds) do
    out[#out + 1] = gen.retry(10, function()
      return side_one(rand, "typo.side." .. i, kind)
    end)
  end
  out[#out + 1] = side_dd(rand, "typo.side.6")
  return out
end

---------------------------------------------------------------------------
-- Quests
---------------------------------------------------------------------------

return {
  id = "typo",
  name = "Typo Marshes",
  tagline = "Soggy notes, smudged signs, a README nobody proofread. Fix them.",
  story = "The marsh folk write everything down and spell nothing right. Their notes, signs and changelogs are sinking under the mistakes.",
  learn = "Fix text without retyping it: x and r for letters, dw dd D to delete, cw cc C to change, u to undo.",
  skills = "x r  dw dd D  cw cc C  u <C-r>",
  goal = "Make your text match the target",
  forbid = zone_forbid,
  giver = {
    name = "Marsha Redpen",
    portrait = {
      "  .-\"\"-.  ",
      " ( o  o ) ",
      "  \\ -- /  ",
      " /|    |\\/",
      "  |____|/ ",
    },
  },
  quests = {
    {
      name = "The Reedbeds",
      talk = {
        "Oh good, a reader. I'm Marsha. I proofread the marsh, and the marsh does not proofread itself.",
        "Two tools to start. x deletes the letter under the cursor. r swaps it for the next key you press, and you never leave Normal mode.",
        "The reed signs are full of extra and wrong letters. Off you go.",
      },
      teach = {
        keys = { { "x", "delete char" }, { "r", "replace char" }, { "ru", "char becomes u" } },
        hands = "x is your left ring finger, r your left index. Find the letter with f, then fix it.",
        job = "Make each sign match the target on the right.",
      },
      challenges = {
        e("typo.q1.01", "text", "The frogs sing at du▮usk.", "The frogs sing at dusk.", { "x" },
          "The cursor is already on the extra u. One key."),
        e("typo.q1.02", "text", "▮The heron stands in the reeds, jqdging everyone.",
          "The heron stands in the reeds, judging everyone.", { "fq", "ru" },
          "fq finds the wrong letter, ru replaces it."),
        e("typo.q1.03", "text", "▮Thhe mist rolls in and the marsh gows quiet.",
          "The mist rolls in and the marsh goes quiet.", { "l", "x", "fw", "re" },
          "One extra letter, one wrong letter."),
        e("typo.q1.04", "markdown", "▮## [1.2.0] - 2O24-03-14\n- Fixed the fog horn.",
          "## [1.2.0] - 2024-03-14\n- Fixed the fog horn.", { "fO", "r0" },
          "That's a capital O pretending to be a zero."),
        e("typo.q1.05", "markdown", "# Marsh Guide\n▮Stay on the boardwallk at all times.\nNever feed the eals.",
          "# Marsh Guide\nStay on the boardwalk at all times.\nNever feed the eels.", { "tk", "x", "jFa", "re" },
          "t stops just before a letter: handy when the extra letter sits before it."),
        e("typo.q1.06", "markdown",
          "▮Packing list for the bog trip:\n- rope, lanterns, and dry sockss\n- a map thet is not soggy\n- bread for the herron",
          "Packing list for the bog trip:\n- rope, lanterns, and dry socks\n- a map that is not soggy\n- bread for the heron",
          { "j$", "x", "jFe", "ra", "jfr", "x" },
          "After $ the cursor wants the end of every line, so j stays at the end."),
      },
    },
    {
      name = "Mudflat Margins",
      talk = {
        "The mudflats grow words. Doubled words, repeated lines, sentences that won't stop.",
        "d is delete, and it waits for a motion: dw deletes to the next word, so the word and its space go together. dd deletes the whole line. D deletes to the end of the line.",
      },
      teach = {
        keys = { { "dw", "delete word" }, { "dd", "delete line" }, { "D", "delete to end" } },
        hands = "d is the left middle finger. dd is a double tap. D is Shift with your right pinky.",
        job = "Delete what doesn't belong.",
      },
      challenges = {
        e("typo.q2.01", "text", "▮Feed the the frogs, but never the newts.",
          "Feed the frogs, but never the newts.", { "w", "dw" },
          "dw on a word takes the word and the space after it."),
        e("typo.q2.02", "markdown",
          "▮- [x] Patch the boat\n- [ ] Count the lily pads\n- [x] Patch the boat\n- [ ] Find the lost oar",
          "- [x] Patch the boat\n- [ ] Count the lily pads\n- [ ] Find the lost oar", { "2j", "dd" },
          "Keep the order: the third line is the extra one."),
        e("typo.q2.03", "text", "▮Return the lantern to the inn. Or else.", "Return the lantern to the inn.",
          { "tO", "D" }, "Land on the space before Or, then D."),
        e("typo.q2.04", "text", "▮The very very old ferry leaves at noon. Probably.",
          "The very old ferry leaves at noon.", { "w", "dw", "tP", "D" },
          "A dw for the doubled word, a D for the doubt."),
        e("typo.q2.05", "markdown",
          "## 0.3.1\n▮- Fixed frogs croaking at noon (they now croak at dusk) lol\n- Fixed frogs croaking at noon (they now croak at dusk) lol\n- Removed the mosquito easter egg",
          "## 0.3.1\n- Fixed frogs croaking at noon (they now croak at dusk)\n- Removed the mosquito easter egg",
          { "dd", "tl", "D" }, "Delete one copy, then trim the other."),
        e("typo.q2.06", "text",
          "▮Notes from the ferryman:\nThe tide comes in at six. At six. Write that down.\nDo not stand at the front of the boat.\nDo not stand at the front of the boat.\nThe big frog on the bench is not for sale.",
          "Notes from the ferryman:\nThe tide comes in at six.\nDo not stand at the front of the boat.\nThe frog on the bench is not for sale.",
          { "jtA", "D", "jj", "dd", "0w", "dw" }, "Top to bottom: D, dd, dw."),
      },
    },
    {
      name = "The Errata Pools",
      talk = {
        "In the pools the words are wrong, not just messy. c is change: it deletes like d, then drops you into Insert mode.",
        "cw changes a word, cc changes the whole line, C changes to the end of the line. Type the fix, then <Esc>.",
        "And if you slip, u undoes and <C-r> redoes. Bonus trick: whatever you delete stays in your pocket, even after u. In Insert mode, <C-r>\" pastes it.",
      },
      teach = {
        keys = {
          { "cw", "change word" }, { "cc", "change line" }, { "C", "change to end" },
          { "u", "undo" }, { "<C-r>", "redo" }, { "i<C-r>\"", "paste deleted" },
        },
        hands = "c is the left middle finger again, one row down from d. <Esc> with the left pinky, or Ctrl-[.",
        job = "Change the wrong words. Use dw u to copy a word, dd u to copy a line.",
      },
      challenges = {
        e("typo.q3.01", "text", "▮The ferry leaves at midnight, unless the ferryman is fishing.",
          "The ferry leaves at noon, unless the ferryman is fishing.", { "fm", "cwnoon<Esc>" },
          "cw stops at the end of the word, so the comma stays."),
        e("typo.q3.02", "markdown", "# Bog Rules\nribbit ribbit ri▮bbit ribbit\n2. Never wake the bog troll.",
          "# Bog Rules\n1. Stay on the boardwalk.\n2. Never wake the bog troll.",
          { "cc1. Stay on the boardwalk.<Esc>" }, "A frog wrote this line. cc replaces all of it, wherever the cursor is."),
        e("typo.q3.03", "text", "▮The tower has a hundred steps, and the last one is a lie.",
          "The tower has a hundred steps, and the last one is optional.", { "$2B", "Coptional.<Esc>" },
          "Get to the a, then C rewrites the rest."),
        e("typo.q3.04", "markdown", "## Weather\n▮Tomorrow: sunny with a chance of frogs.",
          "## Weather\nTomorrow: foggy with a chance of toads.",
          { "W", "cwfoggy<Esc>", "$b", "cwtoads<Esc>" }, "Two words to change. W skips the colon."),
        e("typo.q3.05", "text",
          "▮Thanks go to the cartographer for the new maps.\nTomorrow ask the about the missing island.",
          "Thanks go to the cartographer for the new maps.\nTomorrow ask the cartographer about the missing island.",
          { "fc", "dw", "u", "j", "i<C-r>\"<Esc>" },
          "Long word, no wish to type it. dw u copies it (with its space), then i<C-r>\" pastes it."),
        e("typo.q3.06", "markdown",
          "## Before you update\nBack up your ▮save file, or the frogs will eat it.\n\n## Before you uninstall\nThank you for playing.",
          "## Before you update\nBack up your save file, or the frogs will eat it.\n\n## Before you uninstall\nBack up your save file, or the frogs will eat it.\nThank you for playing.",
          { "dd", "u", "3j", "I<C-r>\"<Esc>" },
          "dd u copies the whole line. Pasting a line in Insert mode adds the line break too."),
      },
    },
    {
      name = "Sticky Shallows",
      kind = "practice",
      optional = true,
      talk = {
        "The shallows are sticky with old notes. Same tools, new mess.",
        "No new keys. Just pick the cheapest fix each time.",
      },
      teach = {
        keys = { { "x", "" }, { "r", "" }, { "dw", "" }, { "dd", "" }, { "D", "" }, { "cw", "" }, { "cc", "" }, { "C", "" } },
        hands = "Look at the target first, then decide: one letter, one word, or the rest of the line?",
        job = "Match the target in as few keys as you can.",
      },
      challenges = {
        e("typo.q4.01", "text", "▮The baker counts her loaves twicce, just to bee sure.",
          "The baker counts her loaves twice, just to be sure.", { "2fc", "x", "2fe", "x" },
          "Two extra letters."),
        e("typo.q4.02", "markdown", "- [x] Feed the frogs\n▮- [x] Fix the leaky boat\n- [ ] Learn to swim",
          "- [x] Feed the frogs\n- [ ] Fix the leaky boat\n- [ ] Learn to swim", { "fx", "r " },
          "The boat still leaks. Untick it: r followed by a space."),
        e("typo.q4.03", "text", "▮A sign at the crossroads said north, then then changed its mind.",
          "A sign at the crossroads said north, then changed its mind.", { "8w", "dw" }, "One then is plenty."),
        e("typo.q4.04", "text", "▮The wizzard misplaced his spectacles while juggling them.",
          "The wizard misplaced his spectacles while wearing them.", { "fz", "x", "5w", "cwwearing<Esc>" },
          "An extra letter, then a wrong word."),
        e("typo.q4.05", "markdown",
          "# Lost and Found\n▮- One umbrella, very optimistic, slightly bent, smells of fish\n- One umbrella, very optimistic, slightly bent, smells of fish\n- A goat (not ours)",
          "# Lost and Found\n- One umbrella, very optimistic\n- A goat (not ours)", { "dd", "6w", "D" },
          "dd one copy, then D the other from the second comma."),
        e("typo.q4.06", "markdown",
          "# Ferry Times\nMondy: the ferry leaves at noon\n▮gibberish from the frog again\nWednesday: ask the ferryman",
          "# Ferry Times\nMonday: the ferry leaves at noon\nTuesday: closed for frog choir practice\nWednesday: ask the ferryman",
          { "ccTuesday: closed for frog choir practice<Esc>", "kFd", "aa<Esc>" },
          "cc the frog's line, then fix the spelling above it."),
      },
    },
    {
      name = "Old Ferry Landing",
      kind = "mixed",
      optional = true,
      talk = {
        "The old landing needs everything. Missing letters, missing lines, extra junk.",
        "Mix in what you already know: i a A I o O to add, f and t to get there.",
      },
      teach = {
        keys = { { "x r", "" }, { "dw D", "" }, { "cw C", "" }, { "i a", "" }, { "A I", "" }, { "o O", "" }, { "f t", "" } },
        hands = "Adding? Insert keys. Removing? x d D. Replacing? r or c.",
        job = "Mix old and new keys to match the target.",
      },
      challenges = {
        e("typo.q5.01", "text", "▮The minstrl knew six songs and played them in many orders",
          "The minstrel knew six songs and played them in many orders.", { "fl", "ie<Esc>", "A.<Esc>" },
          "One letter is missing, and so is the full stop."),
        e("typo.q5.02", "markdown", "## Packing\n▮- rope\n- lantren",
          "## Packing\n- rope\n- lantern\n- bread", { "jfr", "re", "l", "rr", "o- bread<Esc>" },
          "Swap two letters with two r's, then o adds a line."),
        e("typo.q5.03", "text", "▮The goat ate the notice about not feeding the cat",
          "The goat ate the notice about not feeding the goat.", { "A<C-w>goat.<Esc>" },
          "In Insert mode, <C-w> deletes the word before the cursor."),
        e("typo.q5.04", "markdown", "# Todo\n▮Fix the bridge before the cart crosses. Or after. Whatever.",
          "# Todo\n- Fix the bridge before the cart crosses.", { "I- <Esc>", "tO", "D" },
          "I adds the list marker, then D cuts the shrug."),
        e("typo.q5.05", "text", "▮Fog rolled over the the marsh like a slow grey blnket.",
          "Fog rolled over the marsh like a slow grey blanket.", { "3w", "dw", "fn", "ia<Esc>" },
          "Delete the doubled word, then add the missing letter."),
        e("typo.q5.06", "markdown", "▮It hums when the iron is ready.\nNobody knows the tune.",
          "# The Blacksmith\nShe hums when the iron is ready.\nNobody knows the tune.", { "cwShe<Esc>", "O# The Blacksmith<Esc>" },
          "O opens a line above for the heading."),
      },
    },
  },
  boss = {
    name = "Misprint, the Mire Wyrm",
    talk = {
      "Misprint lives under the ferry dock and chews on the README. The ferry README. The only one.",
      "Fix every mistake in two minutes, top to bottom. Letters with x and r, words with dw and cw, lines with dd and D.",
    },
    teach = {
      keys = { { "x", "" }, { "r", "" }, { "dw", "" }, { "dd", "" }, { "D", "" }, { "cw", "" } },
      hands = "Work top to bottom so you never walk back.",
      job = "Fix the whole README in 120 seconds.",
    },
    counts = true,
    challenge = D.edit({
      id = "typo.boss",
      ft = "markdown",
      time_limit = 120,
      text = [=[
▮# Bog Ferry

The ferry crosses the marsh every hourr, weather permitting.
Tickets cost two copper coins coins and one good joke.

## Rules
- Keep your hands insidde the boat.
- Do not feed the eels. They are on a diet.
- Do not feed the eels. They are on a diet.
- The ferryman is always wrong right.
- Lifejackets are under the bench. Probably. Maybe.]=],
      want = [=[
# Bog Ferry

The ferry crosses the marsh every hour, weather permitting.
Tickets cost two copper coins and one bad joke.

## Rules
- Keep your hands inside the boat.
- Do not feed the eels. They are on a diet.
- The ferryman is always right.
- Lifejackets are under the bench. Probably.]=],
      solution = BOSS,
      par = util.count_keys(BOSS),
      hint = "Top to bottom. x, dw, cw, x, dd, dw, D.",
    }),
  },
  side = side,
  side_talk = "The marsh never stops misspelling. Fresh typos every visit.",
  side_teach = {
    keys = { { "x", "" }, { "r", "" }, { "dw", "" }, { "dd", "" }, { "D", "" }, { "cw", "" } },
    hands = "Read the target first, then pick the smallest fix.",
    job = "Fix one fresh mistake per challenge.",
  },
}
