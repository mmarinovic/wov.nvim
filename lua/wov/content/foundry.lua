-- Zone 9: Dot Foundry. `.` repeats the last change; counts multiply operators.
--
-- Pars are worked out by hand against every key taught in zones 1-9 (and the
-- obvious `:s` alternatives from zone 8); notes sit next to the tricky ones.

local D = require("wov.dsl")
local gen = require("wov.gen")
local prose = require("wov.content.prose")

local function e(id, ft, text, want, solution, par, hint)
  return D.edit({ id = id, ft = ft, text = text, want = want, solution = solution, par = par, hint = hint })
end

local ARROWS = { "<Left>", "<Right>", "<Up>", "<Down>" }

-- Side quest material -------------------------------------------------------

local NAMES = { "heat", "coal", "ore", "flux", "slag", "spark", "ember", "anvil", "tongs", "quench" }
local VALUES = { "900", "3", "true", "false", '"iron"', '"tin"', "12", "0.5", "null", '"oak"' }
local FUNCS = { "forge", "smelt", "temper", "anneal", "cast", "polish" }
local ITEMS = {
  "rope", "lantern", "bread", "cheese", "spare boots", "a map", "candles", "a whetstone",
  "the good hammer", "dry socks", "flint", "apples",
}
local TITLES = { "Packing list", "Before the trip", "Bring these", "Shopping", "Forge supplies" }
local OLD = { "ore", "ingot", "blade", "alloy", "slag", "ember", "rivet", "spark" }
local NEW = { "metal", "bar", "steel", "lump", "rod", "glow", "pin", "flare" }
local SEPS = { { ",", ";" }, { "_", " " }, { "-", "_" }, { ";", "," }, { "|", "," } }
local WORDS = { "iron", "coal", "wood", "sand", "lime", "tin", "salt", "clay", "pitch", "wax" }
local CODE = { "heat(blade)", "fold(blade)", "hammer(blade, 3)", "quench(blade)", "polish(blade)", "sign(blade)" }

local function side(rand)
  local out = {}
  local function add(ch)
    out[#out + 1] = ch
    ch.id = "foundry.side." .. #out
  end

  -- 1. A; on every statement of a function body: A;<Esc> then j. per line.
  do
    local n = rand(3, 4)
    local names = gen.sample(rand, NAMES, n)
    local lines, want = { "function " .. gen.pick(rand, FUNCS) .. "() {" }, {}
    want[1] = lines[1]
    for i = 1, n do
      local l = "  const " .. names[i] .. " = " .. gen.pick(rand, VALUES)
      lines[#lines + 1] = l
      want[#want + 1] = l .. ";"
    end
    lines[#lines + 1], want[#want + 1] = "}", "}"
    add(gen.edit({
      ft = "typescript", lines = lines, cursor = { 2, 2 }, want = want,
      solution = "A;<Esc>" .. string.rep("j.", n - 1),
      hint = "Add the first semicolon, then j . on every other line.",
    }))
  end

  -- 2. A word stuttered several times: {count}dw.
  do
    local s = gen.pick(rand, prose.sentences)
    local toks = vim.split(s, " ", { plain = true })
    local cands = {}
    for k = 1, #toks - 1 do
      if toks[k]:match("^%a+$") then
        cands[#cands + 1] = k
      end
    end
    local k = cands[rand(1, #cands)]
    local r = rand(2, 4)
    local before = table.concat(toks, " ", 1, k - 1)
    if k > 1 then
      before = before .. " "
    end
    local line = before .. string.rep(toks[k] .. " ", r) .. table.concat(toks, " ", k)
    add(gen.edit({
      ft = "text", lines = { line }, cursor = { 1, #before }, want = { s },
      solution = r .. "dw",
      hint = "Count the extra copies and put the count in front: " .. r .. "dw.",
    }))
  end

  -- 3. Plain lines to checkboxes: I- [ ] <Esc> then j. per line.
  do
    local n = rand(3, 4)
    local items = gen.sample(rand, ITEMS, n)
    local lines, want = { "## " .. gen.pick(rand, TITLES) }, {}
    want[1] = lines[1]
    for i = 1, n do
      lines[#lines + 1] = items[i]
      want[#want + 1] = "- [ ] " .. items[i]
    end
    add(gen.edit({
      ft = "markdown", lines = lines, cursor = { 2, 0 }, want = want,
      solution = "I- [ ] <Esc>" .. string.rep("j.", n - 1),
      hint = "I inserts at the start whatever the column, so j . works on every line.",
    }))
  end

  -- 4. Rename with * then cw and n. for every other occurrence.
  do
    local old, new = gen.pick(rand, OLD), gen.pick(rand, NEW)
    local ts = rand(1, 2) == 1
    local tpl = ts and { "const %s = load()", "check(%s)", "save(%s)" } or { "local %s = load()", "check(%s)", "return %s" }
    local lines, want = {}, {}
    for j, t in ipairs(tpl) do
      lines[j] = t:format(old)
      want[j] = t:format(new)
    end
    add(gen.edit({
      ft = ts and "typescript" or "lua", lines = lines, cursor = { 1, 6 }, want = want,
      solution = "*cw" .. new .. "<Esc>n.n.",
      hint = "* jumps to the next " .. old .. " and remembers it. Change it, then n . n .",
    }))
  end

  -- 5. Swap three separators: f{sep} r{new} then ; . twice.
  do
    local pair = gen.pick(rand, SEPS)
    local words = gen.sample(rand, WORDS, 4)
    add(gen.edit({
      ft = "text", lines = { table.concat(words, pair[1]) }, cursor = { 1, 0 }, want = { table.concat(words, pair[2]) },
      solution = "f" .. pair[1] .. "r" .. pair[2] .. ";.;.",
      hint = "; repeats the find, . repeats the replace.",
    }))
  end

  -- 6. Delete every debugger line: dd then j. per line.
  do
    local code = gen.sample(rand, CODE, 4)
    local lines, want = {}, {}
    for j = 1, 4 do
      lines[#lines + 1] = code[j]
      want[#want + 1] = code[j]
      if j < 4 then
        lines[#lines + 1] = "debugger"
      end
    end
    add(gen.edit({
      ft = "typescript", lines = lines, cursor = { 2, 0 }, want = want,
      solution = "ddj.j.",
      hint = "dd, then j . for each one left.",
    }))
  end

  return out
end

return {
  id = "foundry",
  name = "Dot Foundry",
  tagline = "Hammer once. Then let the dot do the rest.",
  story = "Down in the valley the Dot Foundry rings day and night. Its smiths never strike the same blow twice by hand: they strike once and press the dot.",
  learn = "Repeat your last change with . and multiply operators with counts like 3dw and 2cc.",
  skills = ".  3dw d3w 2cc  n.",
  goal = "Make your text match the target",
  forbid = ARROWS,
  giver = {
    name = "Forgemother Brask",
    portrait = {
      "   _____   ",
      "  ( o.o )  ",
      "  /|___|\\  ",
      " [=======] ",
      "    | |    ",
    },
  },
  quests = {
    {
      name = "The Bellows",
      talk = {
        "New hands! Good. Rule one of the Foundry: a blow you have already struck, you never strike again.",
        "Press . and Vim repeats your last change, whole: the delete, the insert, the lot. One key.",
      },
      teach = {
        keys = { { ".", "repeat last change" }, { "x.", "delete, repeat" }, { "A;<Esc>j.", "append, next line, repeat" } },
        hands = ". sits under your right ring finger. Make the change once, move, tap the dot.",
        job = "Make the first change by hand, then repeat it with . wherever it is needed again.",
      },
      challenges = {
        e("foundry.q1.01", "text", "Spar▮rrks fly from the anvil.", "Sparks fly from the anvil.",
          "x.", 2, "x deletes one, . deletes the next."),
        e("foundry.q1.02", "text", "The ▮really hot forge needs really dry coal.", "The hot forge needs dry coal.",
          "dw3w.", 5, "dw the first one, hop to the second, then ."),
        e("foundry.q1.03", "typescript", [[
▮const heat = 900
const ore = "iron"
const anvil = true]], [[
const heat = 900;
const ore = "iron";
const anvil = true;]], "A;<Esc>j.j.", 7, "A works from any column, so j . is all each line needs."),
        e("foundry.q1.04", "text", [[
Bring the hammer.
▮DELETE ME
Bring the tongs.
DELETE ME
Bring the apron.]], [[
Bring the hammer.
Bring the tongs.
Bring the apron.]], "ddj.", 4, "dd, step down one line, ."),
        e("foundry.q1.05", "lua", [[
local forge = {
  bellows = "▮cold",
  furnace = "cold",
  chimney = "cold",
}]], [[
local forge = {
  bellows = "hot",
  furnace = "hot",
  chimney = "hot",
}]], "ciwhot<Esc>j.j.", 11, "ciw changes the whole word wherever you stand in it, so j . lands safely."),
        e("foundry.q1.06", "typescript", [[
▮console.log("heating")
console.log("hammering")
console.log("quenching")]], [[
// console.log("heating")
// console.log("hammering")
// console.log("quenching")]], "I// <Esc>j.j.", 9, "I always inserts at the start of the line, whatever the column."),
      },
    },
    {
      name = "Count Hammer Row",
      talk = {
        "On Count Hammer Row nobody hits a nail three times. They say 3 first, then hit it once.",
        "A count multiplies an operator: 3dw deletes three words, 2cc changes two lines. d3w does the same as 3dw.",
      },
      teach = {
        keys = { { "3dw", "delete 3 words" }, { "d3w", "same thing" }, { "3dd", "delete 3 lines" }, { "c2w", "change 2 words" }, { "3cc", "change 3 lines" } },
        hands = "Count first, then the operator. Your left hand finds the number while your right waits on d or c.",
        job = "Do each fix in one counted blow.",
      },
      challenges = {
        e("foundry.q2.01", "text", "It is ▮very very very very hot.", "It is very hot.",
          "3dw", 3, "Three extra copies: 3dw."),
        e("foundry.q2.02", "text", [[
Shopping list for the forge:
▮old bent nail
rusty spoon
broken buckle
charcoal
iron bars]], [[
Shopping list for the forge:
charcoal
iron bars]], "3dd", 3, "3dd removes three lines at once."),
        e("foundry.q2.03", "text", "Hand me the ▮rusty old tongs, please.", "Hand me the shiny tongs, please.",
          "c2wshiny<Esc>", 9, "c2w changes two words in one go."),
        e("foundry.q2.04", "markdown", [[
# Forge rules
▮1. No running.
2. No juggling.
3. No napping.
Have fun.]], [[
# Forge rules
Be careful.
Have fun.]], "3ccBe careful.<Esc>", 15, "3cc replaces three lines with whatever you type."),
        e("foundry.q2.05", "text", "Paint the ▮big red cart and the big red door.", "Paint the cart and the door.",
          "2dwfb.", 6, ". remembers the count too: 2dw, find the next b, ."),
        e("foundry.q2.06", "typescript", "if (temp > 900 ▮&& temp < 1200 && !wet) {", "if (temp > 900 && !wet) {",
          "d4w", 3, "&& temp < 1200 is four words: d4w."),
      },
    },
    {
      name = "The Repeating Forge",
      talk = {
        "The great forge never moves. The work moves past it, and the smith repeats.",
        "Mix your tools: * or / to find the next spot, ; to find the next character, then . to strike again.",
      },
      teach = {
        keys = { { "*", "next same word" }, { "n.", "next match, repeat" }, { ";.", "next find, repeat" }, { "j0.", "next line start, repeat" } },
        hands = "n . n . is a two-finger drum: right index on n, ring finger on the dot.",
        job = "Strike once, then let a motion and the dot carry the change.",
      },
      challenges = {
        e("foundry.q3.01", "typescript", [[
const ▮temp = readTemp()
if (temp > 900) {
  log(temp)
}]], [[
const heat = readTemp()
if (heat > 900) {
  log(heat)
}]], "*cwheat<Esc>n.n.", 12, "* finds the next temp (whole word only), cw changes it, n . n . does the rest."),
        e("foundry.q3.02", "markdown", [[
## Orders
- [x] sweep the floor
▮- forge a blade
- [x] oil the bellows
- sharpen the edge
- polish the hilt]], [[
## Orders
- [x] sweep the floor
- [ ] forge a blade
- [x] oil the bellows
- [ ] sharpen the edge
- [ ] polish the hilt]], "a [ ]<Esc>jj0.j0.", 13, "a after the dash, then hop to the next dash at column 0 and press ."),
        e("foundry.q3.03", "text", "▮blade,hilt,guard,pommel", "blade;hilt;guard;pommel",
          "f,r;;.;.", 8, "f, then r; — after that, ; finds the next comma and . replaces it."),
        e("foundry.q3.04", "typescript", "▮function forge(metal: any, heat: any, time: any) {", "function forge(metal, heat, time) {",
          "f:d2w;.;.", 9, "f: then d2w; now ; finds the next colon and . deletes again."),
        e("foundry.q3.05", "typescript", [[
const ▮ore = mine()
smelt(ore)
log("ore ready")
cast(ore)]], [[
const metal = mine()
smelt(metal)
log("ore ready")
cast(metal)]], "*cwmetal<Esc>nn.n.", 14, "n skips a match you want to keep: just don't press . there."),
        e("foundry.q3.06", "typescript", [[
start()
▮debug("a")
debug("b")
debug("c")
work()
debug("d")
debug("e")
debug("f")
finish()]], [[
start()
work()
finish()]], "3ddj.", 5, ". repeats 3dd with its count."),
      },
    },
    {
      name = "Slag Heap",
      kind = "practice",
      optional = true,
      talk = {
        "The slag heap is where the scrap goes. Plenty of it, and all of it repetitive.",
        "Same tricks, new mess. Strike once, repeat.",
      },
      teach = {
        keys = { { ".", "repeat" }, { "j.", "next line, repeat" }, { "3dw", "count" }, { "n.", "next match, repeat" } },
        hands = "Look for the change that happens more than once before you touch a key.",
        job = "Tidy each note with as few blows as you can.",
      },
      challenges = {
        e("foundry.q4.01", "markdown", [[
## Packing list
▮rope
lantern
bread]], [[
## Packing list
- [ ] rope
- [ ] lantern
- [ ] bread]], "I- [ ] <Esc>j.j.", 12, "I- [ ] once, then j . j ."),
        e("foundry.q4.02", "text", "The forge was ▮really hot and the smith was really tired.", "The forge was hot and the smith was tired.",
          "dwfr.", 5, "After dw, the next r on the line starts the second really."),
        e("foundry.q4.03", "text", "Bring a ▮big heavy iron pot and a big heavy iron pan.", "Bring a pot and a pan.",
          "3dwfb.", 6, "3dw, then fb and . — the count comes along."),
        e("foundry.q4.04", "markdown", "▮# Rules_of_the_Forge", "# Rules of the Forge",
          "f_r ;.;.", 8, "f_ then r and a space; ; . for the other two."),
        e("foundry.q4.05", "lua", [[
local metals = {
  ▮"iron"
  "copper"
  "tin"
  "gold"
}]], [[
local metals = {
  "iron",
  "copper",
  "tin",
  "gold",
}]], "A,<Esc>j.j.j.", 9, "A, then j . all the way down."),
        e("foundry.q4.06", "markdown", [[
▮Bram lit the furnace.
Then Bram fetched water.
Ask Bram about the bellows.]], [[
Rhea lit the furnace.
Then Rhea fetched water.
Ask Rhea about the bellows.]], "*cwRhea<Esc>n.n.", 12, "* to find the next Bram, cw, then n . n . (n wraps around)."),
      },
    },
    {
      name = "The Old Smelter",
      kind = "mixed",
      optional = true,
      talk = {
        "The old smelter takes everything you learned on the way here and melts it together.",
        "Text objects, finds, searches: any of them can make the change. The dot repeats it all the same.",
      },
      teach = {
        keys = { { "ci\"", "change in quotes" }, { "di(", "delete in parens" }, { "/p<CR>", "search" }, { "o", "open line" }, { ".", "repeat" } },
        hands = "Pick the change that works from anywhere on the line. Then j . never misses.",
        job = "Combine your older keys with . and beat par.",
      },
      challenges = {
        e("foundry.q5.01", "typescript", [[
▮mark("todo", "forge the blade")
mark("todo", "sharpen the edge")
mark("todo", "polish the hilt")]], [[
mark("done", "forge the blade")
mark("done", "sharpen the edge")
mark("done", "polish the hilt")]], 'ci"done<Esc>j.j.', 12, "ci\" finds the first string on the line by itself."),
        e("foundry.q5.02", "typescript", [[
▮reset(heat, 900)
reset(coal)
reset(water, cold, true)]], [[
reset()
reset()
reset()]], "wdi(j.j.", 8, "w lands on the paren, di( empties it, and j keeps you inside the next pair."),
        e("foundry.q5.03", "lua", [[
▮local function smelt(ore)
  print("smelting", ore)
  local bar = heat(ore)
  print("done", bar)
  return bar
end]], [[
local function smelt(ore)
  log("smelting", ore)
  local bar = heat(ore)
  log("done", bar)
  return bar
end]], "/p<CR>cwlog<Esc>n.", 11, "The only p's in this file start the word print."),
        e("foundry.q5.04", "lua", [[
▮heat(blade)
heat(axe)
heat(hoe)]], [[
heat(blade)
cool()
heat(axe)
cool()
heat(hoe)
cool()]], "ocool()<Esc>j.j.", 12, "o opens a line below; . opens another one and types it again."),
        e("foundry.q5.05", "markdown", "▮Keep the *bellows* moving and the *fire* hot.", "Keep the bellows moving and the fire hot.",
          "f*x;.;.;.", 9, "f* x, then ; . for every star left."),
        e("foundry.q5.06", "text", "I ▮just need to just heat it and just hit it.", "I need to heat it and hit it.",
          "*dwn.n.", 7, "* first, so n knows what to look for."),
      },
    },
  },
  boss = {
    name = "Clanghorn, the Echo Engine",
    talk = {
      "Clanghorn is the foundry's old steam engine. It repeats everything, badly, and it has eaten the order ledger.",
      "Rename the smith, tick the open orders, and cut the stutter. Ninety seconds before the boiler blows.",
    },
    teach = {
      keys = { { ".", "repeat" }, { "j0.", "next line start" }, { "2dw", "count" }, { "*", "same word" }, { "n.", "next, repeat" } },
      hands = "Plan each part as 'change once, then repeat'. Don't type anything twice.",
      job = "Fix the whole ledger in 90 seconds.",
    },
    challenge = D.edit({
      id = "foundry.boss",
      ft = "markdown",
      time_limit = 90,
      text = [[
▮# Foundry ledger
Smith: Bram
- forge a blade
- [x] sweep the floor
- forge an axe
- forge a hoe

Bram says the bellows are very very very loud.
Ask Bram for more coal.]],
      want = [[
# Foundry ledger
Smith: Rhea
- [ ] forge a blade
- [x] sweep the floor
- [ ] forge an axe
- [ ] forge a hoe

Rhea says the bellows are very loud.
Ask Rhea for more coal.]],
      -- Checkboxes 15 (jj, a [ ]<Esc>, jj0., j0.), stutter 7 (jj fv 2dw),
      -- rename 13 (0* cwRhea<Esc> n. n.). :%s/Bram/Rhea<CR> alone is 14.
      solution = "jja [ ]<Esc>jj0.j0.jjfv2dw0*cwRhea<Esc>n.n.",
      par = 35,
      hint = "Checkboxes with a [ ] and j0., then 2dw on the stutter, then * cw n. n. for the name.",
    }),
  },
  side = side,
  side_talk = "More orders came in overnight. They all want the same thing done many times. You know the trick.",
  side_teach = {
    keys = { { ".", "repeat" }, { "j.", "" }, { "n.", "" }, { ";.", "" }, { "3dw", "count" } },
    hands = "Change once, repeat.",
    job = "Clear the fresh orders at or under par.",
  },
}
