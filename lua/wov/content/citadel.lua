-- Zone 11: Macro Citadel. qa ... q, @a, @@, 5@a, <C-v> block insert and
-- append, V > / <.
--
-- Pars are worked out by hand against every key taught in zones 1-10. The
-- usual rivals are `.` passes and `:%s` from zone 9; where a rival ties the
-- macro, the note says so.

local D = require("wov.dsl")
local gen = require("wov.gen")

local function e(id, ft, text, want, solution, par, hint)
  return D.edit({ id = id, ft = ft, text = text, want = want, solution = solution, par = par, hint = hint })
end

local ARROWS = { "<Left>", "<Right>", "<Up>", "<Down>" }

-- The CSV-to-object macro used in quest 2, the boss and side quests.
local OBJ_MACRO = 'qaI  { name: "<Esc>f,r"a, qty: <Esc>A },<Esc>jq'

-- Side quest material -------------------------------------------------------

local GOODS = { "iron", "gold", "coal", "tin", "lead", "salt", "flux", "oak", "ash", "clay", "wax", "pitch" }
local FUNCS = { "heat", "fold", "quench", "polish", "temper", "anneal", "cast", "grind", "sharpen", "rivet" }
local CALLS = { "heat(blade)", "fold(blade, 3)", "quench(blade)", "polish(blade)", "sign(blade)", "cool(blade)", "grind(edge)" }
local LUA_LINES = {
  "local heat = 900", "local coal = 3", "forge.start()", "bellows:pump(4)", "print(\"ready\")",
  "local blade = cast(ore)", "blade:fold(2)", "return blade",
}

local function side(rand)
  local out = {}
  local function add(ch)
    out[#out + 1] = ch
    ch.id = "citadel.side." .. #out
  end
  local function nums(n)
    local t = {}
    for i = 1, n do
      t[i] = tostring(rand(1, 99))
    end
    return t
  end

  -- 1. CSV to Lua table entries with a macro.
  do
    local n = rand(3, 5)
    local goods, qty = gen.sample(rand, GOODS, n), nums(n)
    local lines, want = {}, {}
    for i = 1, n do
      lines[i] = goods[i] .. "," .. qty[i]
      want[i] = "  " .. goods[i] .. " = " .. qty[i] .. ","
    end
    add(gen.edit({
      ft = "lua", lines = lines, cursor = { 1, 0 }, want = want,
      solution = "qaI  <Esc>f,r a= <Esc>A,<Esc>jq" .. (n - 1) .. "@a",
      hint = "Record one line (ending with j), then " .. (n - 1) .. "@a for the rest.",
    }))
  end

  -- 2. Comment out a Lua block with <C-v> I.
  do
    local n = rand(4, 6)
    local src = gen.sample(rand, LUA_LINES, n)
    local want = {}
    for i, l in ipairs(src) do
      want[i] = "-- " .. l
    end
    add(gen.edit({
      ft = "lua", lines = src, cursor = { 1, 0 }, want = want,
      solution = "<C-v>" .. (n - 1) .. "jI-- <Esc>",
      hint = "<C-v>, down " .. (n - 1) .. ", I-- and Esc.",
    }))
  end

  -- 3. Semicolons on a ragged TS block with <C-v> $A.
  do
    local n = rand(4, 6)
    local calls = gen.sample(rand, CALLS, n)
    local lines, want = { "function forge() {" }, { "function forge() {" }
    for _, c in ipairs(calls) do
      lines[#lines + 1] = "  " .. c
      want[#want + 1] = "  " .. c .. ";"
    end
    lines[#lines + 1], want[#want + 1] = "}", "}"
    add(gen.edit({
      ft = "typescript", lines = lines, cursor = { 2, 2 }, want = want,
      solution = "<C-v>" .. (n - 1) .. "j$A;<Esc>",
      hint = "$ in block mode reaches every line end, however ragged.",
    }))
  end

  -- 4. Indent a Lua function body with > and a motion.
  do
    local n = rand(3, 5)
    local body = gen.sample(rand, LUA_LINES, n)
    local name = gen.pick(rand, FUNCS)
    local lines, want = { "function M." .. name .. "()" }, { "function M." .. name .. "()" }
    for _, l in ipairs(body) do
      lines[#lines + 1] = l
      want[#want + 1] = "  " .. l
    end
    lines[#lines + 1], want[#want + 1] = "end", "end"
    add(gen.edit({
      ft = "lua", lines = lines, cursor = { 2, 0 }, want = want,
      solution = ">" .. (n - 1) .. "j",
      hint = "V" .. (n - 1) .. "j> works; >" .. (n - 1) .. "j is one key shorter.",
    }))
  end

  -- 5. Export TS functions with a return type, by macro.
  do
    local n = rand(3, 5)
    local names = gen.sample(rand, FUNCS, n)
    local lines, want = {}, {}
    for i = 1, n do
      lines[i] = "function " .. names[i] .. "() {}"
      want[i] = "export function " .. names[i] .. "(): void {}"
    end
    add(gen.edit({
      ft = "typescript", lines = lines, cursor = { 1, 0 }, want = want,
      solution = "qaIexport <Esc>f)a: void<Esc>jq" .. (n - 1) .. "@a",
      hint = "Two edits per line: a job for a macro.",
    }))
  end

  -- 6. CSV to TS object literals, the big macro.
  do
    local n = rand(3, 5)
    local goods, qty = gen.sample(rand, GOODS, n), nums(n)
    local lines, want = {}, {}
    for i = 1, n do
      lines[i] = goods[i] .. "," .. qty[i]
      want[i] = '  { name: "' .. goods[i] .. '", qty: ' .. qty[i] .. " },"
    end
    add(gen.edit({
      ft = "typescript", lines = lines, cursor = { 1, 0 }, want = want,
      solution = OBJ_MACRO .. (n - 1) .. "@a",
      hint = "Record the whole line once, end with j, then let the count run it.",
    }))
  end

  return out
end

return {
  id = "citadel",
  name = "Macro Citadel",
  tagline = "Record it once. The Citadel's echoes will do it a hundred times.",
  story = "At the top of the world stands the Macro Citadel, where every word spoken is recorded and played back. Its keepers do a day's work in a single breath.",
  learn = "Record keystrokes with qa ... q and replay them with @a, @@ and 5@a; edit columns with <C-v> and indent with V > and <.",
  skills = "qa q @a @@ 5@a  <C-v>I $A  V > <",
  goal = "Make your text match the target",
  forbid = ARROWS,
  giver = {
    name = "Recordkeeper Olwen",
    portrait = {
      "    .-.    ",
      "   (o o)   ",
      "   |=@=|   ",
      "  /|   |\\  ",
      "   '---'   ",
    },
  },
  quests = {
    {
      name = "The Echo Gate",
      talk = {
        "Welcome to the Citadel. Here we don't repeat ourselves. We record ourselves.",
        "qa starts recording into register a. Do the edit, end on the next line, press q. Then @a plays it back, @@ plays the last one again, and 3@a plays it three times.",
      },
      teach = {
        keys = { { "qa", "record into a" }, { "q", "stop" }, { "@a", "play a" }, { "@@", "play again" }, { "2@a", "play twice" } },
        hands = "Start lines with I or A or 0 inside the recording, so the macro works whatever column it starts in. End with j.",
        job = "Record the edit on the first line, replay it on the rest.",
      },
      challenges = {
        -- Rivals: I  <Esc>j.j. (8) + A,<Esc>k.k. (7) + :%s/,/ = <CR> (10) = 25.
        e("citadel.q1.01", "lua", [[
▮iron,7
gold,2
coal,40]], [[
  iron = 7,
  gold = 2,
  coal = 40,]], "qaI  <Esc>f,r a= <Esc>A,<Esc>jq2@a", 22, "Record: I, two spaces, f, r space, a= , A, then j and q. 2@a for the rest."),
        -- Rivals: Iexport <Esc>j.j. (13) + :%s/)/): void<CR> (14) = 27.
        e("citadel.q1.02", "typescript", [[
▮function heat() {}
function quench() {}
function polish() {}]], [[
export function heat(): void {}
export function quench(): void {}
export function polish(): void {}]], "qaIexport <Esc>f)a: void<Esc>jq2@a", 26, "The names differ in length, so let f) find the paren on each line."),
        -- Rivals: dwj.j.j. (8) + :%s/n /n M.<CR> (12) = 20.
        e("citadel.q1.03", "lua", [[
▮local function heat() end
local function fold() end
local function quench() end
local function polish() end]], [[
function M.heat() end
function M.fold() end
function M.quench() end
function M.polish() end]], "qa0dwwiM.<Esc>jq3@a", 15, "Start the recording with 0 so every replay begins at the line start."),
        -- Rivals: :%s/ - /**: <CR> (13) + I**<Esc>j.j.j. (10) = 23.
        e("citadel.q1.04", "markdown", [[
▮Bram - smith
Rhea - miner
Ott - cook
Wenna - scribe]], [[
**Bram**: smith
**Rhea**: miner
**Ott**: cook
**Wenna**: scribe]], "qaI**<Esc>f cf **: <Esc>jq3@a", 21, "cf  (c, f, space) changes ' - ' in one go."),
        -- Rivals: Ireadonly <Esc>j.j.j. (17) + A;<Esc>k.k.k. (9) = 26.
        e("citadel.q1.05", "typescript", [[
interface Blade {
  ▮name: string
  weight: number
  sharp: boolean
  maker: string
}]], [[
interface Blade {
  readonly name: string;
  readonly weight: number;
  readonly sharp: boolean;
  readonly maker: string;
}]], "qaIreadonly <Esc>A;<Esc>jq3@a", 21, "Both edits in one recording, then 3@a."),
        -- Rivals: I["<Esc>j.j.j. (10) + :%s/ =/"] =<CR> (12) + A,<Esc>k.k.k. (9) = 31.
        e("citadel.q1.06", "lua", [[
▮iron = 7
gold = 2
coal = 40
tin = 5]], [[
["iron"] = 7,
["gold"] = 2,
["coal"] = 40,
["tin"] = 5,]], 'qaI["<Esc>ea"]<Esc>A,<Esc>jq3@a', 19, "e jumps to the end of the name, whatever its length."),
      },
    },
    {
      name = "Hall of Mirrors",
      talk = {
        "In the Hall of Mirrors the lines you want are not neatly stacked. A good macro finds its own way.",
        "Put a search inside the recording, like /var<CR>, and every replay hops to the next target by itself. Or move by hand between replays and press @@.",
      },
      teach = {
        keys = { { "/v<CR>", "search inside a macro" }, { "@@", "replay again" }, { "4@a", "replay 4 times" } },
        hands = "End the recording where the next replay should begin: on the next line, or on the next match.",
        job = "Record once, replay until the hall is clean.",
      },
      challenges = {
        -- Rivals: :%s/var/const<CR> (14) + A;<Esc>3k.kk. (9) = 23.
        e("citadel.q2.01", "typescript", [[
▮var heat = 900
log(heat)
var coal = 3
burn(coal)
wait(coal)
var time = 12]], [[
const heat = 900;
log(heat)
const coal = 3;
burn(coal)
wait(coal)
const time = 12;]], "qacwconst<Esc>A;<Esc>/v<CR>q2@a", 20, "End the recording with a search (/v is enough here): each replay finds its own next line."),
        -- Rivals: :%s/console.log/logger.debug<CR> alone is 29.
        e("citadel.q2.02", "typescript", [[
▮function forge(blade) {
  console.log(blade)
  heat(blade, 900)
  console.log(heat)
  if (ready()) {
    console.log(done)
  }
}]], [[
function forge(blade) {
  logger.debug(blade);
  heat(blade, 900)
  logger.debug(heat);
  if (ready()) {
    logger.debug(done);
  }
}]], "qa/co<CR>ct(logger.debug<Esc>A;<Esc>q2@a", 29, "Search, change up to the paren, append the semicolon. The heat line must stay as it is."),
        -- Rivals: cw <Esc>jj.j.jj. (12) + A,<Esc>kk.k.kk. (11) = 23.
        e("citadel.q2.03", "lua", [[
▮local iron = 7

local gold = 2
local coal = 40

local tin = 5]], [[
  iron = 7,

  gold = 2,
  coal = 40,

  tin = 5,]], "qa0cw <Esc>A,<Esc>jqj@a@@j@@", 20, "Step over the blank lines yourself, then @@ replays the last macro."),
        -- Rivals: :%s with two groups is 45; I-pass, A-pass and :s is 49.
        e("citadel.q2.04", "typescript", [[
▮iron,7
gold,2
coal,40
tin,5
lead,9]], [[
  { name: "iron", qty: 7 },
  { name: "gold", qty: 2 },
  { name: "coal", qty: 40 },
  { name: "tin", qty: 5 },
  { name: "lead", qty: 9 },]], OBJ_MACRO .. "4@a", 38, "One long recording, then 4@a. Use r\" to turn the comma into a quote."),
        -- Rivals: :%s/=/ = <CR> (10) + :%s/^/config.<CR> (14) = 24, a tie.
        e("citadel.q2.05", "lua", [[
▮heat=900
coal=3
time=12
bellows=2
water=1]], [[
config.heat = 900
config.coal = 3
config.time = 12
config.bellows = 2
config.water = 1]], "qaIconfig.<Esc>f=cl = <Esc>jq4@a", 24, "cl changes one character: the = becomes ' = '."),
        -- Rivals: two . passes with jumps, 23.
        e("citadel.q2.06", "typescript", [[
▮async function load() {
  // ore first
  fetchOre()
  // then coal, the good stuff
  fetchCoal()
  fetchSand()
}]], [[
async function load() {
  // ore first
  await fetchOre();
  // then coal, the good stuff
  await fetchCoal();
  await fetchSand();
}]], "qa/fe<CR>Iawait <Esc>A;<Esc>q2@a", 21, "Start the recording with the search this time: /fe finds each fetch."),
      },
    },
    {
      name = "Block Bastion",
      talk = {
        "The Bastion is built in columns. Ctrl-v selects a block: a rectangle, not a run of text.",
        "<C-v>3jI types at the left edge of every line at once. <C-v>3j$A appends at every line end. V selects whole lines, and > or < shifts them.",
      },
      teach = {
        keys = { { "<C-v>3jI", "insert on 4 lines" }, { "<C-v>3j$A", "append on 4 lines" }, { "V2j>", "indent 3 lines" }, { ">2j", "same, as an operator" }, { "<", "outdent" } },
        hands = "Ctrl with your left pinky, v with your index. The text appears on every line when you press Esc.",
        job = "Edit whole columns at once.",
      },
      challenges = {
        e("citadel.q3.01", "typescript", [[
▮heat(blade)
fold(blade)
quench(blade)
polish(blade)]], [[
// heat(blade)
// fold(blade)
// quench(blade)
// polish(blade)]], "<C-v>3jI// <Esc>", 8, "<C-v>3j, then I// and Esc."),
        e("citadel.q3.02", "typescript", [[
function forge() {
  ▮heat(blade)
  fold(blade, 3)
  quench(blade)
  polish(blade)
  sign(blade, "R")
}]], [[
function forge() {
  heat(blade);
  fold(blade, 3);
  quench(blade);
  polish(blade);
  sign(blade, "R");
}]], "<C-v>4j$A;<Esc>", 7, "$ inside a block reaches the end of every line, however ragged."),
        e("citadel.q3.03", "lua", [[
function M.forge()
▮local blade = heat()
blade:fold()
return blade
end]], [[
function M.forge()
  local blade = heat()
  blade:fold()
  return blade
end]], ">2j", 3, "V2j> works. > with a motion, >2j, is one key shorter."),
        e("citadel.q3.04", "typescript", [[
function cool(blade: Blade) {
    ▮blade.temp = 20
    blade.wet = true
    return blade
}]], [[
function cool(blade: Blade) {
  blade.temp = 20
  blade.wet = true
  return blade
}]], "<2j", 3, "< shifts left by one indent: <2j."),
        e("citadel.q3.05", "typescript", [[
interface Order {
  ▮item: string
  qty: number
  paid: boolean
  due: Date
}]], [[
interface Order {
  readonly item: string
  readonly qty: number
  readonly paid: boolean
  readonly due: Date
}]], "<C-v>3jIreadonly <Esc>", 14, "Block insert goes in at the block's column, here column 2."),
        e("citadel.q3.06", "lua", [[
local tools = {
▮"hammer"
"tongs"
"anvil"
"bellows"
}]], [[
local tools = {
  "hammer",
  "tongs",
  "anvil",
  "bellows",
}]], ">3j<C-v>3j$A,<Esc>", 10, "Indent with >3j, then append the commas as a block."),
      },
    },
    {
      name = "The Scriptorium",
      kind = "practice",
      optional = true,
      talk = {
        "The scribes copy the same edit onto page after page. Help them out.",
        "Same tools, new pages: record when each line needs several edits, block when it is one column.",
      },
      teach = {
        keys = { { "qa", "record" }, { "3@a", "replay" }, { "<C-v>I", "block insert" }, { "<C-v>$A", "block append" }, { ">", "indent" } },
        hands = "Before you press anything, ask: one column, or several edits per line?",
        job = "Fix each page at or under par.",
      },
      challenges = {
        -- Rivals: block I (9) + :%s/, /** (<CR> (12) + block $A (7) = 28.
        e("citadel.q4.01", "markdown", [[
▮Bram, smith
Rhea, miner
Ott, cook
Wenna, scribe]], [[
- **Bram** (smith)
- **Rhea** (miner)
- **Ott** (cook)
- **Wenna** (scribe)]], "qaI- **<Esc>f,cf ** (<Esc>A)<Esc>jq3@a", 26, "cf  (c, f, space) swaps the comma and space for '** ('."),
        e("citadel.q4.02", "markdown", [[
▮The road was long and the cart was slow.
We sang to pass the time.
The horses did not join in.
They had heard our singing before.]], [[
> The road was long and the cart was slow.
> We sang to pass the time.
> The horses did not join in.
> They had heard our singing before.]], "<C-v>3jI> <Esc>", 7, "A quote block is one column of '> '."),
        e("citadel.q4.03", "text", [[
Notes from the forge
▮Bring more coal
Fix the bellows
Sweep the floor
Feed the cat
Thank the smith]], [[
Notes from the forge
Bring more coal.
Fix the bellows.
Sweep the floor.
Feed the cat.
Thank the smith.]], "<C-v>4j$A.<Esc>", 7, "Block append with $: every line gets its full stop."),
        e("citadel.q4.04", "text", [[
The road to the forge:
▮left at the oak
past the mill
over the bridge
then follow the smoke]], [[
The road to the forge:
    left at the oak
        past the mill
        over the bridge
    then follow the smoke]], ">3jj>j", 6, "Indent all four, then the middle two once more."),
        -- Rival: block I (8) + :%s/:/`:<CR> (9) = 17, a tie.
        e("citadel.q4.05", "markdown", [[
▮hammer: strikes the iron
tongs: hold the iron
anvil: takes the blows
quench: cools the blade]], [[
- `hammer`: strikes the iron
- `tongs`: hold the iron
- `anvil`: takes the blows
- `quench`: cools the blade]], "qaI- `<Esc>f:i`<Esc>jq3@a", 17, "Two edits per line, so record them."),
        e("citadel.q4.06", "lua", [[
local tools = {
    ▮"hammer"
    "tongs"
    "anvil"
    "bellows"
}]], [[
local tools = {
  "hammer",
  "tongs",
  "anvil",
  "bellows",
}]], "<3j<C-v>3j$A,<Esc>", 10, "Outdent with <3j, then block-append the commas."),
      },
    },
    {
      name = "The Long Library",
      kind = "mixed",
      optional = true,
      talk = {
        "The Long Library holds everything you learned on the road here. Use any of it inside a macro.",
        "Text objects, ^ and $, searches, G, the dot: all of them record and replay.",
      },
      teach = {
        keys = { { "ci\"", "in a macro" }, { "^ $", "line ends" }, { "<C-v>G", "block to the end" }, { ">2j.", "indent twice" }, { "/TO<CR>", "search in a macro" } },
        hands = "Every old trick still works. Now it works on every line.",
        job = "Mix the old keys with macros and blocks.",
      },
      challenges = {
        -- Rivals: block I (11) + :%s/".*"/"steel"<CR> (17) = 28.
        e("citadel.q5.01", "typescript", [[
▮heat("iron")
fold("tin")
quench("gold")
cut("lead")]], [[
await heat("steel")
await fold("steel")
await quench("steel")
await cut("steel")]], 'qaci"steel<Esc>Iawait <Esc>jq3@a', 24, "ci\" finds the string from anywhere before it on the line."),
        e("citadel.q5.02", "lua", [[
▮local heat = 900
local coal = 3
forge.start()
bellows:pump(4)
print("ready")
return forge]], [[
-- local heat = 900
-- local coal = 3
-- forge.start()
-- bellows:pump(4)
-- print("ready")
-- return forge]], "<C-v>GI-- <Esc>", 7, "G stretches the block to the last line without counting."),
        -- Rivals: :%s/print/log.debug<CR> (20) + :%s/")/", 1)<CR> (13) = 33.
        e("citadel.q5.03", "lua", [[
function M.run()
  ▮print("heat")
  print("fold")
  print("quench")
end]], [[
function M.run()
  log.debug("heat", 1)
  log.debug("fold", 1)
  log.debug("quench", 1)
end]], 'qa^cwlog.debug<Esc>$i, 1<Esc>jq2@a', 26, "^ first, so the replay starts at the word, then $ for the paren."),
        -- Rivals: :%s/TODO/- [ ]<CR> (15) + A (urgent)<Esc>3k.kk. (17) = 32.
        e("citadel.q5.04", "markdown", [[
▮Forge notes
TODO fix the bellows
The coal arrived late again.
TODO sweep the floor
Bram says hello.
Rhea says hello back.
TODO order more tongs]], [[
Forge notes
- [ ] fix the bellows (urgent)
The coal arrived late again.
- [ ] sweep the floor (urgent)
Bram says hello.
Rhea says hello back.
- [ ] order more tongs (urgent)]], "qa/TO<CR>cw- [ ]<Esc>A (urgent)<Esc>q2@a", 29, "Begin the recording with the search. /TO is enough."),
        e("citadel.q5.05", "typescript", [[
function forge() {
  if (hot) {
▮fold()
hammer()
quench()
  }
}]], [[
function forge() {
  if (hot) {
    fold()
    hammer()
    quench()
  }
}]], ">2j.", 4, "Indent once, then . indents the same lines again."),
        e("citadel.q5.06", "lua", [[
▮iron   7
gold   2
coal   40
tin    5]], [[
iron   = 7
gold   = 2
coal   = 40
tin    = 5]], "w<C-v>3jI= <Esc>", 8, "w lands on the number column; block insert there."),
      },
    },
  },
  boss = {
    name = "The Loop Warden",
    talk = {
      "The Loop Warden guards the Citadel's stores and speaks only in raw CSV.",
      "Turn its stock list into a proper TypeScript array before the bell tolls. Two and a half minutes. Record well.",
    },
    teach = {
      keys = { { "qa", "record" }, { "4@a", "replay" }, { "O", "line above" }, { "o", "line below" }, { "G gg", "ends" } },
      hands = "Add the array's first and last lines first, then record the row once and replay it.",
      job = "Build the stock array in 150 seconds.",
    },
    challenge = D.edit({
      id = "citadel.boss",
      ft = "typescript",
      time_limit = 150,
      text = [[
▮iron,7
gold,2
coal,40
tin,5
lead,9]],
      want = [[
export const stock = [
  { name: "iron", qty: 7 },
  { name: "gold", qty: 2 },
  { name: "coal", qty: 40 },
  { name: "tin", qty: 5 },
  { name: "lead", qty: 9 },
];]],
      -- Go o];<Esc> first: after the macro, o would autoindent. Rows by
      -- block insert + :s + block append cost 40, the macro 38.
      solution = "Go];<Esc>ggOexport const stock = [<Esc>j" .. OBJ_MACRO .. "4@a",
      par = 70,
      hint = "Add ]; at the bottom and the export line at the top first, then record one row and 4@a.",
    }),
  },
  side = side,
  side_talk = "The archive never sleeps. Fresh scrolls, same spells. Record, replay.",
  side_teach = {
    keys = { { "qa", "record" }, { "@a", "replay" }, { "3@a", "count" }, { "<C-v>", "block" }, { ">", "indent" } },
    hands = "One column: block. Several edits per line: macro.",
    job = "Clear the fresh scrolls at or under par.",
  },
}
