-- Zone 6: Bracket Caverns. Text objects: ciw ci" ci( ci{ ci[ dap da( yi" vi{,
-- plus p to put what you yanked. Edits on TypeScript, Lua and prose.
--
-- Cursors start inside the object they change, so solutions work the same on
-- Neovim builds where ci( searches forward on the line and on older ones
-- where it does not.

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

local zone_forbid = {
  "<Left>", "<Right>", "<Up>", "<Down>", "<Home>", "<End>", "<PageUp>", "<PageDown>", "<Del>",
}

local BOSS = {
  "ci(depth: number<Esc>", "FT", "cwLantern<Esc>", "j", "ci[\"east\", \"west\"<Esc>", "j",
  "ci\"Mind the drop<Esc>", "j", "di{", "j", "yi\"", "j", "vi\"p", "3j", "dap",
}

---------------------------------------------------------------------------
-- Side quests: the cursor starts inside the object, the new text shares
-- nothing with the old, so the text object is the shortest fix.
---------------------------------------------------------------------------

local NAMES = { "torch", "rope", "lamp", "pick", "map", "chalk", "flint", "rations" }
local FNS = { "spawnBat", "lightLamp", "dropRope", "markWall", "pingEcho" }
local PHRASES = {
  "Mind the gap", "Bats overhead", "Turn back now", "Here be moles",
  "Low ceiling", "Echo zone", "Watch your step", "No shouting",
}
local NUMS = { "12", "7", "42", "3", "99" }

--- Two different picks whose first and last characters differ (so no
--- single r or x fixes the difference).
local function differing(rand, list)
  while true do
    local a, b = gen.pick(rand, list), gen.pick(rand, list)
    if a:sub(1, 1) ~= b:sub(1, 1) and a:sub(-1) ~= b:sub(-1) then
      return a, b
    end
  end
end

--- Line with an object; cursor at a random byte inside its contents.
local function object_challenge(id, ft, before, inner, after, new_inner, op, rand)
  local line = before .. inner .. after
  local want = before .. new_inner .. after
  local col = #before + rand(0, #inner - 1)
  return gen.edit({
    id = id,
    ft = ft,
    lines = { line },
    cursor = { 1, col },
    want = { want },
    solution = op .. new_inner .. "<Esc>",
  })
end

local side_makers = {
  -- ci" on a TypeScript string with several words
  function(rand, id)
    local old, new = differing(rand, PHRASES)
    local name = gen.pick(rand, { "sign", "warning", "note", "label" })
    return object_challenge(id, "typescript", "const " .. name .. ' = "', old, '";', new, 'ci"', rand)
  end,
  -- ci( on call arguments
  function(rand, id)
    local fn = gen.pick(rand, FNS)
    local old = gen.pick(rand, NAMES) .. ", " .. gen.pick(rand, NUMS)
    local new = gen.pick(rand, { "null", "undefined" })
    return object_challenge(id, "typescript", fn .. "(", old, ");", new, "ci(", rand)
  end,
  -- ci{ on a Lua table
  function(rand, id)
    local a, b = differing(rand, NAMES)
    local old = ' "' .. a .. '", "' .. b .. '" '
    local new = " gold = " .. gen.pick(rand, NUMS) .. " "
    return object_challenge(id, "lua", "local bag = {", old, "}", new, "ci{", rand)
  end,
  -- ci[ on a TypeScript array
  function(rand, id)
    local a, b = differing(rand, NAMES)
    local old = '"' .. a .. '", "' .. b .. '"'
    local new = gen.pick(rand, NUMS) .. ", " .. gen.pick(rand, NUMS)
    return object_challenge(id, "typescript", "const loot = [", old, "];", new, "ci[", rand)
  end,
  -- ciw on prose, cursor in the middle of a long word
  function(rand, id)
    local s = gen.pick(rand, prose.sentences)
    local cands = {}
    for st, w in s:gmatch("()(%a+)") do
      if #w >= 5 then
        cands[#cands + 1] = { col = st - 1, word = w }
      end
    end
    local w = gen.pick(rand, cands)
    local new
    repeat
      new = gen.pick(rand, { "bats", "gloom", "rubble", "echo", "drip", "silence", "moles" })
    until new:sub(1, 1) ~= w.word:sub(1, 1) and new:sub(-1) ~= w.word:sub(-1)
    local want = s:sub(1, w.col) .. new .. s:sub(w.col + #w.word + 1)
    return gen.edit({
      id = id,
      lines = { s },
      cursor = { 1, w.col + rand(1, #w.word - 1) },
      want = { want },
      solution = "ciw" .. new .. "<Esc>",
    })
  end,
  -- dap: delete one of three paragraphs
  function(rand, id)
    local ps = gen.sample(rand, prose.sentences, 5)
    local lines = { ps[1], ps[2], "", ps[3], ps[4], "", ps[5] }
    local which = rand(1, 2) -- first or middle paragraph
    local want, cursor
    if which == 1 then
      want = { ps[3], ps[4], "", ps[5] }
      cursor = { rand(1, 2), rand(0, 10) }
    else
      want = { ps[1], ps[2], "", ps[5] }
      cursor = { rand(4, 5), rand(0, 10) }
    end
    return gen.edit({ id = id, lines = lines, cursor = cursor, want = want, solution = "dap" })
  end,
}

local function side(rand)
  local out = {}
  for i, make in ipairs(util.shuffle(side_makers, rand)) do
    out[#out + 1] = make(rand, "brackets.side." .. i)
  end
  return out
end

---------------------------------------------------------------------------
-- Quests
---------------------------------------------------------------------------

return {
  id = "brackets",
  name = "Bracket Caverns",
  tagline = "Under the marsh, caves of nested brackets. Change what's inside.",
  story = "Below the marsh the code grows in caves: strings in quotes, arguments in parens, tables in braces. Miners here never walk letter by letter to the edge of a bracket.",
  learn = "Text objects: ciw ci\" ci( ci{ ci[ change what's inside, dap and da( delete whole things, yi\" and vi{ grab them, p puts.",
  skills = "ciw ci\" ci( ci{ ci[  dap da(  yi\" vi{ p",
  goal = "Make your text match the target",
  forbid = zone_forbid,
  giver = {
    name = "Quilla Bracewell",
    portrait = {
      "    _*_    ",
      "  ( o.o )  ",
      "  /(   )\\  ",
      "   d   b   ",
    },
  },
  quests = {
    {
      name = "Echo Tunnel",
      talk = {
        "Mind your head. I'm Quilla, I map these caves. Every cave is something in brackets.",
        "c takes a motion, but also a text object: i means inside. ciw changes the word you're in, from anywhere in it. ci\" changes inside the quotes, and it even looks ahead along the line to find them.",
        "Echo Tunnel is full of wrong words and wrong strings. Hello? Hello? Hello?",
      },
      teach = {
        keys = { { "ciw", "change inner word" }, { "ci\"", "change inside quotes" } },
        hands = "Read it as a sentence: change inside word. No need to go to the start first.",
        job = "Change the words and strings to match the target.",
      },
      challenges = {
        e("brackets.q1.01", "text", "The cave smells of wet stone and old ba▮nanas.",
          "The cave smells of wet stone and old secrets.", { "ciwsecrets<Esc>" },
          "The cursor is in the middle of the word. ciw doesn't care."),
        e("brackets.q1.02", "typescript", "const greeting = \"Hello, wo▮rld\";",
          "const greeting = \"Mind your head\";", { "ci\"Mind your head<Esc>" },
          "ci\" changes everything between the quotes."),
        e("brackets.q1.03", "typescript", "▮log(\"cave entered\");", "log(\"lamp lit\");",
          { "ci\"lamp lit<Esc>" }, "You don't have to be in the string. ci\" searches ahead on the line."),
        e("brackets.q1.04", "lua", "local dep▮th = 0\nprint(\"depth: \" .. depth)",
          "local level = 0\nprint(\"depth: \" .. level)", { "ciwlevel<Esc>", "9w", "cwlevel<Esc>" },
          "Rename the variable, not the text in the string. At the start of a word, plain cw is shorter."),
        e("brackets.q1.05", "typescript", "▮setTitle(\"Old Mine\", \"closed for repairs\");",
          "setTitle(\"Old Mine\", \"open\");", { "fc", "ci\"open<Esc>" },
          "ci\" takes the first string ahead. Step into the second one first."),
        e("brackets.q1.06", "typescript", "const sign = { text: \"Turn ba▮ck now\", color: \"dark red\" };",
          "const sign = { text: \"Dragons ahead\", color: \"pale green\" };",
          { "ci\"Dragons ahead<Esc>", "fk", "ci\"pale green<Esc>" }, "Two strings, two ci\"."),
      },
    },
    {
      name = "Paren Pass",
      talk = {
        "Same trick, other brackets. ci( changes the arguments, ci{ the body, ci[ the list.",
        "Inside any pair, from anywhere between them. Even across lines for braces: ci{ empties the whole function body.",
      },
      teach = {
        keys = { { "ci(", "inside parens" }, { "ci{", "inside braces" }, { "ci[", "inside brackets" } },
        hands = "Shift is the right pinky, ( is on 9, { and [ are right next to p.",
        job = "Swap out arguments, bodies and lists.",
      },
      challenges = {
        e("brackets.q2.01", "typescript", "spawnBat(12, \"north\", tr▮ue);", "spawnBat(1);", { "ci(1<Esc>" },
          "ci( keeps the parens and replaces everything between."),
        e("brackets.q2.02", "typescript", "function light() {\n  lamp.fuel -= 1;\n  lamp.▮on = true;\n}",
          "function light() {\n  return 0;\n}", { "ci{return 0;<Esc>" },
          "ci{ on a multi-line body clears the lines and keeps the indent."),
        e("brackets.q2.03", "typescript", "const exits = [\"north\", \"ea▮st\", \"down\"];",
          "const exits = [\"up\"];", { "ci[\"up\"<Esc>" }, "ci[ for arrays."),
        e("brackets.q2.04", "lua", "local bag = { \"torch\", \"ro▮pe\" }", "local bag = { gold = 3 }",
          { "ci{ gold = 3 <Esc>" }, "Lua tables live in braces. ci{ takes the spaces inside too."),
        e("brackets.q2.05", "typescript", "fetchMap(region, { cached: tr▮ue }, onDone);",
          "fetchMap(region, { retries: 3 }, onDone);", { "ci{ retries: 3 <Esc>" },
          "Brackets nest. ci{ picks the braces around the cursor, not the parens."),
        e("brackets.q2.06", "typescript", "move(player, [1, ▮0]);\nsetTimeout(done, 500);",
          "move(player, [0, -1]);\nsetTimeout(retry, 250);", { "ci[0, -1<Esc>", "j", "ci(retry, 250<Esc>" },
          "j keeps the column, so you land between the parens below."),
      },
    },
    {
      name = "The Deep Hollow",
      talk = {
        "Down in the Hollow we take whole things. a means around: dap deletes a paragraph and its blank line, da( the parens too. d, c, y and v all take text objects.",
        "y yanks (copies) and p puts it after the cursor. yi\" copies a string's insides. And v starts Visual mode: vi{ selects inside braces, then p swaps the selection for what you yanked.",
      },
      teach = {
        keys = {
          { "dap", "delete paragraph" }, { "da(", "delete (with parens)" }, { "yi\"", "yank inside quotes" },
          { "p", "put after" }, { "vi{", "select inside braces" }, { "vi{p", "replace with yank" },
        },
        hands = "i for inside, a for around. y is the right index finger, p the right pinky.",
        job = "Delete whole things, copy and replace.",
      },
      challenges = {
        e("brackets.q3.01", "text",
          "The tunnel splits in two. The left path is dry.\n\nThe right path is wet, and something in it hums.\nIt hums ▮off-key.\n\nMost travelers pick the left path.",
          "The tunnel splits in two. The left path is dry.\n\nMost travelers pick the left path.", { "dap" },
          "dap takes the paragraph and the blank line after it."),
        e("brackets.q3.02", "text", "Bring a rope (a lo▮ng one) and a lamp.", "Bring a rope and a lamp.",
          { "da(", "x" }, "da( takes the parens and what's inside. One space too many is left over."),
        e("brackets.q3.03", "markdown", "## Install (Windows ▮only)\nCopy the map into your cave folder.",
          "## Install\nCopy the map into your cave folder.", { "da(", "x" },
          "Same again, at the end of a line."),
        e("brackets.q3.04", "typescript", "const caveName = \"Glimmer▮deep Grotto\";\nconst title = \"\";",
          "const caveName = \"Glimmerdeep Grotto\";\nconst title = \"Glimmerdeep Grotto\";",
          { "yi\"", "6w", "p" }, "Yank the name, then put it after the first quote of the empty string."),
        e("brackets.q3.05", "lua",
          "local defaults = { speed = 2, li▮ght = true }\nlocal player = { speed = 9, light = false, cheat = true }",
          "local defaults = { speed = 2, light = true }\nlocal player = { speed = 2, light = true }",
          { "yi{", "j", "vi{p" }, "yi{ copies, vi{ selects the other table's insides, p replaces them."),
        e("brackets.q3.06", "typescript", "const greeting = \"Welcome to the ▮caverns\";\nbanner.show(\"Hello\");",
          "const greeting = \"Welcome to the caverns\";\nbanner.show(\"Welcome to the caverns\");",
          { "yi\"", "j", "vi\"p" }, "Visual works with any text object: vi\" selects inside quotes."),
      },
    },
    {
      name = "Glowworm Galleries",
      kind = "practice",
      optional = true,
      talk = {
        "The galleries glow, which helps. Same objects, new code.",
        "Before you type, ask: what's the smallest pair of brackets around the mess?",
      },
      teach = {
        keys = { { "ciw", "" }, { "ci\"", "" }, { "ci(", "" }, { "ci{", "" }, { "ci[", "" }, { "dap", "" }, { "da(", "" }, { "yi\" p", "" } },
        hands = "i inside, a around. Then the bracket you see.",
        job = "Match the target with text objects.",
      },
      challenges = {
        e("brackets.q4.01", "text", "A heron stood in the shallows, perfectly still, ju▮dging everyone.",
          "A heron stood in the shallows, perfectly still, ignoring everyone.", { "ciwignoring<Esc>" },
          "The word under the cursor, from the middle."),
        e("brackets.q4.02", "lua", "print(\"hello ▮world\")", "print(\"the floor is lava\")",
          { "ci\"the floor is lava<Esc>" }, "Strings in Lua use quotes too."),
        e("brackets.q4.03", "typescript", "rope.tie(knot, \"loo▮se\", 3);", "rope.tie(anchor);",
          { "ci(anchor<Esc>" }, "Inside the quotes is inside the parens too."),
        e("brackets.q4.04", "lua", "local first = items[i▮dx + 1]\nlocal last = items[#items]",
          "local first = items[1]\nlocal last = items[#items]", { "ci[1<Esc>" }, "ci[ works on indexes as well."),
        e("brackets.q4.05", "markdown",
          "# Gallery Rules\n\nDo not lick the glowworms.\nThey do not like it.\n\nThis rule was added for a ▮reason.\nWe do not talk about the reason.\n\nTake only pictures.",
          "# Gallery Rules\n\nDo not lick the glowworms.\nThey do not like it.\n\nTake only pictures.", { "dap" },
          "Some rules are better forgotten."),
        e("brackets.q4.06", "lua", "local spawn = { x = 4, ▮y = 7 }\nlocal exit = { x = 0, y = 0 }",
          "local spawn = { x = 4, y = 7 }\nlocal exit = { x = 4, y = 7 }", { "yi{", "j", "vi{p" },
          "The exit is where you started. Copy the insides over."),
      },
    },
    {
      name = "The Old Mine Cart",
      kind = "mixed",
      optional = true,
      talk = {
        "The old mine cart still runs, mostly. Everything you know comes along for the ride.",
        "Text objects for the insides, x r dw cw for small fixes, A and o to add, f and t to get there.",
      },
      teach = {
        keys = { { "ci( ci{", "" }, { "ciw ci\"", "" }, { "x r", "" }, { "dw cw", "" }, { "A o", "" }, { "f t", "" } },
        hands = "Pick the biggest tool that does exactly the job.",
        job = "Mix old and new keys to match the target.",
      },
      challenges = {
        e("brackets.q5.01", "typescript", "const msg = \"Torch l▮it\"", "const msg = \"Torch out\";",
          { "ciwout<Esc>", "A;<Esc>" }, "Fix the word, then the missing semicolon."),
        e("brackets.q5.02", "lua", "local loot = { 1, 2, ▮3 }", "local loot = { \"gem\" }\nprint(#loot)",
          { "ci{ \"gem\" <Esc>", "oprint(#loot)<Esc>" }, "ci{, then o for a new line."),
        e("brackets.q5.03", "typescript", "function diggTunnel(de▮pth: number, width: number) {",
          "function digTunnel(size: number) {", { "ci(size: number<Esc>", "Fg", "x" },
          "New parameters, then one letter too many."),
        e("brackets.q5.04", "text",
          "The mine was closed in the spring. Nobody knows why.\n\nThe cart still runs at ▮night.\nIt hums an old song.\n\nMinners say it is lucky.",
          "The mine was closed in the spring. Nobody knows why.\n\nMiners say it is lucky.", { "dap", "Fn", "x" },
          "dap, then an extra letter."),
        e("brackets.q5.05", "typescript", "if (lamp.fuel < 0) {\n  re▮fill(lamp);\n}",
          "if (lamp.fuel <= 0) {\n  return;\n}", { "ci{return;<Esc>", "5b", "a=<Esc>" },
          "Fix the body first, then add the missing =."),
        e("brackets.q5.06", "markdown", "See the [old ma▮p](maps/deep.png) before you go.\nSee the old map before you go.",
          "See the [cave guide](maps/deep.png) before you go.", { "ci[cave guide<Esc>", "j", "dd" },
          "Change the link text inside the brackets, then drop the leftover line."),
      },
    },
  },
  boss = {
    name = "The Unclosed Brace",
    talk = {
      "Deep down lives the Unclosed Brace. It never finishes what it starts, and it ruins every file it touches.",
      "Two minutes. Fix the cave script top to bottom: words, arguments, lists, strings, bodies, and one paragraph that must go.",
    },
    teach = {
      keys = { { "ciw", "" }, { "ci(", "" }, { "ci[", "" }, { "ci\"", "" }, { "ci{", "" }, { "yi\"", "" }, { "vi\"p", "" }, { "dap", "" } },
      hands = "Read the target line, find the bracket, change inside.",
      job = "Fix the cave script in 120 seconds.",
    },
    counts = true,
    challenge = D.edit({
      id = "brackets.boss",
      ft = "typescript",
      time_limit = 120,
      text = [=[
function lightTorch(fuel: number, ▮wick: string) {
  const exits = ["north", "south", "down"];
  log("You hear a drip. Then another drip.");
  if (fuel < 1) { panic(); }
  const name = "Glimmerdeep";
  const title = "untitled";
}

// TODO: remove this before release.
// The brace below this comment is not closed.]=],
      want = [=[
function lightLantern(depth: number) {
  const exits = ["east", "west"];
  log("Mind the drop");
  if (fuel < 1) {}
  const name = "Glimmerdeep";
  const title = "Glimmerdeep";
}
]=],
      solution = BOSS,
      par = util.count_keys(BOSS),
      hint = "One line at a time: ciw, ci(, ci[, ci\", ci{, yi\" then vi\"p, and dap for the TODO.",
    }),
  },
  side = side,
  side_talk = "The caves keep growing new brackets. Here's today's batch.",
  side_teach = {
    keys = { { "ciw", "" }, { "ci\"", "" }, { "ci(", "" }, { "ci{", "" }, { "ci[", "" }, { "dap", "" } },
    hands = "The cursor is already inside. Change it from there.",
    job = "One text object per challenge.",
  },
}
