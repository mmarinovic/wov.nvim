-- Zone 4: Insertia. i a I A o O, <Esc>, and <C-w> / <C-u> in insert mode.
--
-- Pars are the shortest key sequences using this zone's keys plus every
-- motion from earlier zones (h j k l, word hops, 0 ^ $, f F t T ; ,). Typed
-- text is counted one key per character. Deleting in normal mode (x, d, c,
-- s, r) belongs to the Typo Marshes and is forbidden here, as are the
-- insert-mode shortcuts that would type text for you (completion, <C-a>,
-- <C-r>, <C-y>, <C-e>) and repeats (. and counted inserts of copied text).

local D = require("wov.dsl")
local gen = require("wov.gen")
local prose = require("wov.content.prose")

local function e(id, ft, text, want, solution, par, hint)
  return D.edit({ id = id, ft = ft, text = text, want = want, solution = solution, par = par, hint = hint })
end

local Q1 = {
  e("insertia.q1.01", "text", [[
The ▮fox crossed the bridge at dawn.]], [[
The old fox crossed the bridge at dawn.]], "iold <Esc>", 6, "i inserts before the cursor. Type, then <Esc> to stop."),
  e("insertia.q1.02", "text", [[
Knock thre▮e times before you enter.]], [[
Knock three loud times before you enter.]], "a loud<Esc>", 7, "a inserts after the cursor, so the space comes first."),
  e("insertia.q1.03", "typescript", [[
console.log(▮);]], [[
console.log(message);]], "imessage<Esc>", 9, "The cursor sits on the bracket: i slips in before it."),
  e("insertia.q1.04", "text", [[
▮We left at dawn.]], [[
We left the inn at dawn.]], "2withe inn <Esc>", 12, "Hop to the spot first, then insert."),
  e("insertia.q1.05", "typescript", [[
▮function add(a: number, b: number) {]], [[
function add(a: number, b: number): number {]], "f)a: number<Esc>", 12, "f) puts you on the bracket, a appends after it."),
  -- par 18 by hand: each word needs 2 keys of travel (2w, fb, $b), i, the
  -- text and <Esc>; doing the far one first costs the same.
  e("insertia.q1.06", "text", [[
▮Wipe your boots and close door.]], [[
Wipe your muddy boots and close the door.]], "2wimuddy <Esc>$bithe <Esc>", 18,
    "Two inserts, two <Esc>s. Hop between them with word motions."),
}

local Q2 = {
  e("insertia.q2.01", "text", [[
The soup ▮is hot]], [[
The soup is hot, mind your tongue.]], "A, mind your tongue.<Esc>", 21, "A appends at the end of the line, wherever you are."),
  e("insertia.q2.02", "text", [[
the bridge is closed▮.]], [[
Warning: the bridge is closed.]], "IWarning: <Esc>", 11, "I inserts at the start of the line."),
  e("insertia.q2.03", "typescript", [[
interface User {
  ▮name: string;
}]], [[
interface User {
  name: string;
  email: string;
}]], "oemail: string;<Esc>", 16, "o opens a line below and keeps the indent for you."),
  e("insertia.q2.04", "lua", [[
local config = {
  ▮height = 24,
}]], [[
local config = {
  width = 80,
  height = 24,
}]], "Owidth = 80,<Esc>", 13, "O opens a line above, with the same indent."),
  e("insertia.q2.05", "typescript", [[
const ▮a = 1
const b = 2]], [[
const a = 1;
const b = 2;]], "A;<Esc>jA;<Esc>", 7, "A; <Esc>, down, and again."),
  -- par 30 by hand: O and o cost the same from the name line, and going
  -- between the new lines costs one j or k either way.
  e("insertia.q2.06", "typescript", [[
interface Climber {
  ▮name: string;
}]], [[
interface Climber {
  id: number;
  name: string;
  rope: boolean;
}]], "Oid: number;<Esc>jorope: boolean;<Esc>", 30, "One line above, one below: O, then o."),
}

local Q3 = {
  e("insertia.q3.01", "text", [[
Bring a la▮ntern and a spoon]], [[
Bring a lantern and a candle]], "A<C-w>candle<Esc>", 9, "In insert mode <C-w> deletes the word before the cursor."),
  e("insertia.q3.02", "text", [[
Rules of the house:
    ▮lorem ipsum dolor sit amet
    No dragons in the dining room.]], [[
Rules of the house:
    Wipe your boots at the door.
    No dragons in the dining room.]], "A<C-u>Wipe your boots at the door.<Esc>", 31,
    "<C-u> deletes everything before the cursor on the line. The indent stays."),
  e("insertia.q3.03", "text", [[
▮The ferry leaves at noon sharp.]], [[
The ferry leaves at dusk sharp.]], "5ea<C-w>dusk<Esc>", 9, "Get to the end of the word, append, <C-w> it away, type the new one."),
  e("insertia.q3.04", "typescript", [[
▮function getUser(id: number): string {]], [[
function getUser(id: number): User {]], "$hi<C-w>User<Esc>", 9, "Stand just after the wrong word, then <C-w>."),
  e("insertia.q3.05", "lua", [[
local M = {}
▮-- TODO
return M]], [[
local M = {}
M.version = 1
return M]], "A<C-u>M.version = 1<Esc>", 16, "One <C-u> clears the whole placeholder."),
  -- par 28 by hand: j$i<C-w>boolean<Esc> then o for the new field, or
  -- jA<C-w><C-w>boolean;<CR>... for the same count.
  e("insertia.q3.06", "typescript", [[
interface Knot {
  ▮name: string;
  tight: string;
}]], [[
interface Knot {
  name: string;
  tight: boolean;
  slips: number;
}]], "j$i<C-w>boolean<Esc>oslips: number;<Esc>", 28, "<C-w> before the semicolon, then o for the new line."),
}

local Q4 = {
  e("insertia.q4.01", "text", [[
▮The taproom opens at six.]], [[
The taproom opens at six, closes at ten.]], "$i, closes at ten<Esc>", 18,
    "The period is already there: insert before it."),
  e("insertia.q4.02", "markdown", [[
## Tonight's menu
- ▮mushroom stew
- bread with honey]], [[
## Tonight's menu
- mushroom stew
- apple pie
- bread with honey]], "o- apple pie<Esc>", 13, "o, and type the dash yourself."),
  e("insertia.q4.03", "text", [[
▮Mabel pours a cider for every guest.]], [[
Mabel pours a cold cider for every tired guest.]], "fcicold <Esc>fgitired <Esc>", 19, "f to each spot, i, type, <Esc>."),
  -- par 17 by hand: $i<C-w>8<Esc> then o, or A<C-w><C-w>8,<CR>...
  e("insertia.q4.04", "lua", [[
local inn = {
  name = "The Dozing Goose",
  ▮rooms = 6,
}]], [[
local inn = {
  name = "The Dozing Goose",
  rooms = 8,
  beds = 12,
}]], "$i<C-w>8<Esc>obeds = 12,<Esc>", 17, "Fix the number with <C-w>, then o."),
  e("insertia.q4.05", "typescript", [[
function close() {
  ▮lockDoors();
  countCoins();
}]], [[
function close() {
  lockDoors();
  // countCoins();
}]], "jI// <Esc>", 6, "I lands after the indent."),
  e("insertia.q4.06", "text", [[
▮Last orders at eleven
Leave the cat alone, she runs the place.]], [[
House rules
Last orders at eleven.
Leave the cat alone, she runs the place.]], "A.<Esc>OHouse rules<Esc>", 16, "Fix this line first, then O opens one above it."),
}

local Q5 = {
  e("insertia.q5.01", "typescript", [[
▮const greeting = "Welcome to the inn";]], [[
const greeting = "Welcome to the Dozing Goose inn";]], "6WiDozing Goose <Esc>", 17, "W hops whole WORDs: count them."),
  e("insertia.q5.02", "text", [[
▮Down here the air smells of apples and old barrels.
Mind the third step, it squeaks.
Do not wake the cellar cat.]], [[
Down here the air smells of apples and old barrels.
Mind the third step, it squeaks.
The cider is on the left.
Do not wake the cellar cat.]], "joThe cider is on the left.<Esc>", 28, "Down a line, then o."),
  e("insertia.q5.03", "typescript", [[
▮fetch(url, { method: "GET" });]], [[
fetch(url, { method: "GET", cache: "no-store" });]], "t}i, cache: \"no-store\"<Esc>", 23,
    "t} stops on the space before the brace."),
  e("insertia.q5.04", "lua", [[
local function ▮brew(kind)
  return kind .. " ale"
end]], [[
local function brew(kind)
  return kind .. " cider"
end]], "2$i<C-w>cider<Esc>", 10, "2$ is the end of the next line: the closing quote."),
  e("insertia.q5.05", "text", [[
▮The cellar holds forty barrels and one very old cheese.]], [[
The cellar holds forty-two barrels and one very old cheese.]], "4ea-two<Esc>", 8, "4e lands on the end of forty."),
  e("insertia.q5.06", "lua", [[
▮local function serve(guest)
  return "Here is your " .. order
end]], [[
local function serve(guest)
  return "Here is your " .. guest.order
end]], "9Wiguest.<Esc>", 10, "W crosses lines too: order is nine WORDs away. (2$b works, one key more.)"),
}

local zone_forbid = {
  "<Left>", "<Right>", "<Up>", "<Down>", "<Home>", "<End>", "<PageUp>", "<PageDown>", "<Insert>", "<Del>",
  "<S-Left>", "<S-Right>", "<C-Left>", "<C-Right>",
  -- insert-mode helpers that type or copy text
  "<C-a>", "<C-r>", "<C-o>", "<C-y>", "<C-e>", "<C-t>", "<C-d>", "<C-n>", "<C-p>", "<C-x>", "<C-k>", "<C-v>",
  -- normal-mode editing taught later
  "x", "X", "d", "D", "c", "C", "s", "S", "r", "R", "y", "Y", "p", "P", "J", ".", "~", "&",
  "gi", "gI", "gJ", "gu", "gU", "g~", "v", "V", ">", "=", "q", "@",
  -- motions taught later
  "+", "-", "_", "|", "(", ")", "{", "}", "%", "/", "?", "n", "N", "*", "#", "G", "gg", "H", "M", "L",
}

local boss = D.edit({
  id = "insertia.boss",
  ft = "typescript",
  time_limit = 150,
  text = [[
interface Guest {
  ▮name: string;
  room: string;
}

function welcome(guest: Guest) {
  return "Hello, " + guest.name;
}]],
  want = [[
interface Guest {
  id: number;
  name: string;
  room: number;
  paid: boolean;
}

function welcome(guest: Guest): string {
  if (!guest.paid) return "Pay first, please.";
  return "Hello, " + guest.name + "!";
}]],
  solution = 'Oid: number;<Esc>3$i<C-w>number<Esc>opaid: boolean;<Esc>4Ea: string<Esc>jOif (!guest.paid) return "Pay first, please.";<Esc>ji + "!"<Esc>',
  par = 109,
  hint = "3$ jumps down and to the end at once; E hops WORDs across lines. j keeps the column you want.",
})

-- Side quests: built so the solution is the shortest by construction. Every
-- edit starts with the cursor already on the right line, so the only
-- choice is the entry key, and each one uses the single key that fits.
local NEW_WORDS = { "lantern", "kettle", "compass", "biscuit", "violin", "pumpkin", "saddle", "teapot" }
local PREFIXES = { "Note: ", "Rumour: ", "Fact: ", "Warning: ", "Today: " }
local PLACEHOLDER = "XXX XXX XXX"
local TS_FIELDS = {
  "id: number;", "name: string;", "email: string;", "level: number;", "guild: string;",
  "online: boolean;", "gold: number;", "title: string;",
}
local LUA_FIELDS = {
  "width = 80,", "height = 24,", "border = true,", "title = \"Inn\",", "speed = 3,",
  "volume = 7,", "theme = \"dusk\",", "wrap = false,",
}

local function words_of(s)
  local out = {}
  for w in s:gmatch("%S+") do
    out[#out + 1] = w
  end
  return out
end

local function rand_col(rand, line)
  return rand(0, math.max(#line - 1, 0))
end

local function side(rand)
  local s = gen.sample(rand, prose.sentences, 6)
  local out = {}

  -- 1. A: finish the sentence (drop its last two words).
  do
    local w = words_of(s[1])
    local head = table.concat(w, " ", 1, #w - 2)
    local tail = " " .. w[#w - 1] .. " " .. w[#w]
    out[#out + 1] = gen.edit({
      id = "insertia.side.1",
      lines = { head },
      cursor = { 1, rand_col(rand, head) },
      want = { head .. tail },
      solution = "A" .. tail .. "<Esc>",
      hint = "A appends at the end of the line.",
    })
  end

  -- 2. I: add a prefix at the start of the line.
  do
    local pre = gen.pick(rand, PREFIXES)
    out[#out + 1] = gen.edit({
      id = "insertia.side.2",
      lines = { s[2] },
      cursor = { 1, rand(1, #s[2] - 1) },
      want = { pre .. s[2] },
      solution = "I" .. pre .. "<Esc>",
      hint = "I inserts at the start of the line.",
    })
  end

  -- 3. o or O: a missing interface field (TypeScript).
  do
    local f = gen.sample(rand, TS_FIELDS, 3)
    local before = { "interface Hero {", "  " .. f[1], "  " .. f[2], "}" }
    local below = rand(0, 1) == 1
    local want = vim.deepcopy(before)
    local ln, key
    if below then
      table.insert(want, 3, "  " .. f[3]) -- after the first field
      ln, key = 2, "o"
    else
      table.insert(want, 3, "  " .. f[3]) -- before the second field
      ln, key = 3, "O"
    end
    out[#out + 1] = gen.edit({
      id = "insertia.side.3",
      ft = "typescript",
      lines = before,
      cursor = { ln, rand(2, #before[ln] - 1) },
      want = want,
      solution = key .. f[3] .. "<Esc>",
      hint = key == "o" and "o opens a line below, with the indent." or "O opens a line above, with the indent.",
    })
  end

  -- 4. o or O: a missing Lua table entry.
  do
    local f = gen.sample(rand, LUA_FIELDS, 3)
    local before = { "local opts = {", "  " .. f[1], "  " .. f[2], "}" }
    local want = vim.deepcopy(before)
    local ln, key
    if rand(0, 1) == 1 then
      table.insert(want, 4, "  " .. f[3]) -- after the last entry
      ln, key = 3, "o"
    else
      table.insert(want, 2, "  " .. f[3]) -- before the first entry
      ln, key = 2, "O"
    end
    out[#out + 1] = gen.edit({
      id = "insertia.side.4",
      ft = "lua",
      lines = before,
      cursor = { ln, rand(2, #before[ln] - 1) },
      want = want,
      solution = key .. f[3] .. "<Esc>",
      hint = "Open the line on the right side of the cursor line.",
    })
  end

  -- 5. <C-w>: the last word is wrong. New and old share no first or last
  -- letter, so nothing can be kept and one <C-w> is the cheapest delete.
  out[#out + 1] = gen.retry(20, function()
    local sentence = s[rand(3, 4)]:gsub("%.$", "")
    local head, old = sentence:match("^(.* )(%a+)$")
    if not old or #old < 2 then
      return nil
    end
    local new = gen.pick(rand, NEW_WORDS)
    if new:sub(1, 1) == old:sub(1, 1):lower() or new:sub(-1) == old:sub(-1) then
      return nil
    end
    return gen.edit({
      id = "insertia.side.5",
      lines = { sentence },
      cursor = { 1, rand_col(rand, sentence) },
      want = { head .. new },
      solution = "A<C-w>" .. new .. "<Esc>",
      hint = "A, then <C-w> deletes the word before the cursor.",
    })
  end) or gen.edit({
    id = "insertia.side.5",
    lines = { "Pack the rope and the spoon" },
    cursor = { 1, 0 },
    want = { "Pack the rope and the lantern" },
    solution = "A<C-w>lantern<Esc>",
    hint = "A, then <C-w> deletes the word before the cursor.",
  })

  -- 6. <C-u>: replace a placeholder line, keeping its indent.
  do
    local lines = { s[5], "    " .. PLACEHOLDER, s[6] }
    local want = { s[5], "    " .. s[1], s[6] }
    out[#out + 1] = gen.edit({
      id = "insertia.side.6",
      lines = lines,
      cursor = { 2, rand(4, #lines[2] - 1) },
      want = want,
      solution = "A<C-u>" .. s[1] .. "<Esc>",
      hint = "A, then <C-u> clears the line back to the indent.",
    })
  end

  return out
end

return {
  id = "insertia",
  name = "Insertia",
  tagline = "A town of unfinished sentences. Bring your own words.",
  story = "Insertia's scribes all left for the same holiday, mid-sentence. Signs, menus and ledgers are missing words, lines and whole fields.",
  learn = "Enter insert mode in the right spot with i a I A o O, leave with <Esc>, and fix typing slips with <C-w> and <C-u>.",
  skills = "i a I A o O  <Esc>  <C-w> <C-u>",
  goal = "Make your text match the target",
  motions = {}, -- edit zone: nothing for scripts/solve.lua to search
  forbid = zone_forbid,
  giver = {
    name = "Mabel Inkwell",
    portrait = {
      "    ___    ",
      "   (o o)   ",
      "  /( - )\\~ ",
      "   |___|=| ",
      "   /   \\   ",
    },
  },
  quests = {
    {
      name = "The Front Door",
      talk = {
        "Welcome to Insertia! I'm Mabel; I run the inn, and lately the dictionary too.",
        "i starts typing before the cursor, a after it. <Esc> gets you out again. Nothing else, yet.",
        "The front door signs are missing words. Pop them back in.",
      },
      teach = {
        keys = { { "i", "insert before" }, { "a", "append after" }, { "<Esc>", "back to normal" } },
        hands = "Many people map Caps Lock to Esc or Ctrl. Your left pinky will thank you.",
        job = "Insert the missing words so your text matches the target.",
      },
      challenges = Q1,
    },
    {
      name = "The Long Table",
      talk = {
        "Capitals go to the edges: I starts at the first word of the line, A at the very end.",
        "o opens a fresh line below and O one above. They keep the indent, like a good waiter keeps the table.",
      },
      teach = {
        keys = { { "I", "insert at start" }, { "A", "append at end" }, { "o", "line below" }, { "O", "line above" } },
        hands = "No need to walk to the end of a line first. A takes you there and starts typing.",
        job = "Add the missing endings, beginnings and lines.",
      },
      challenges = Q2,
    },
    {
      name = "The Scribe's Desk",
      talk = {
        "Typed the wrong word? Don't leave insert mode. <C-w> eats the word before the cursor.",
        "Whole line wrong? <C-u> clears back to the indent. Then type it properly. Scribes do it all day.",
      },
      teach = {
        keys = { { "<C-w>", "delete word back" }, { "<C-u>", "delete to line start" }, { "A", "" }, { "i", "" } },
        hands = "Ctrl with your left pinky (or Caps Lock, if you remapped it). Delete and retype in one breath.",
        job = "Replace wrong words and placeholder lines.",
      },
      challenges = Q3,
    },
    {
      name = "The Taproom",
      kind = "practice",
      optional = true,
      talk = {
        "The taproom's menus and ledgers need the same care. Pick the entry key that saves you the walk.",
      },
      teach = {
        keys = { { "i a", "" }, { "I A", "" }, { "o O", "" }, { "<C-w> <C-u>", "" } },
        hands = "Enter in the right spot and you never have to move inside insert mode.",
        job = "Practice: match the target text.",
      },
      challenges = Q4,
    },
    {
      name = "The Cellar Stairs",
      kind = "mixed",
      optional = true,
      talk = {
        "Down in the cellar you'll need your feet as well as your quill.",
        "Get there with words, finds and line ends, then insert. Two skills, one breath.",
      },
      teach = {
        keys = { { "w e W", "words" }, { "f t", "finds" }, { "$", "end" }, { "i a o", "insert" }, { "<C-w>", "" } },
        hands = "Move in normal mode, type in insert mode. Never walk with arrows.",
        job = "Mixed: travel, then insert. Fewest keys wins.",
      },
      challenges = Q5,
    },
  },
  boss = {
    name = "Quillrot, the Blank Wraith",
    talk = {
      "Quillrot ate half the guest ledger. Fields gone, types wrong, manners missing.",
      "Fix it all before the ink dries: two and a half minutes. Plan the order, then go.",
    },
    teach = {
      keys = { { "o O", "" }, { "i a", "" }, { "A I", "" }, { "<C-w>", "" }, { "3$", "" }, { "4E", "" } },
      hands = "Plan the route top to bottom. Every <Esc> is a key: don't leave insert mode without a reason.",
      job = "Make the ledger match the target in 150 seconds.",
    },
    challenge = boss,
  },
  side = side,
  side_talk = "More guests, more blanks. The scribes are still on holiday.",
  side_teach = {
    keys = { { "i a", "" }, { "I A", "" }, { "o O", "" }, { "<C-w> <C-u>", "" } },
    hands = "The cursor is already on the right line. Pick the one key that starts typing in the right place.",
    job = "Fill the blanks, beat par.",
  },
}
