-- Zone 7: Mirror Market. Copy and paste (yy yiw p P, dd then p to move),
-- Visual mode (v V, then d c y > U), and putting over a selection (viwP keeps
-- your yank, viwp swaps it out).
--
-- The Visual quest blocks d, c, y and friends in normal mode only
-- (`forbid_normal`), so selecting first is the shortest way and par stays
-- honest. Everywhere else par is the fewest keys with anything allowed
-- except : (so :t and :m don't do the copying for you).

local D = require("wov.dsl")
local gen = require("wov.gen")
local util = require("wov.util")
local prose = require("wov.content.prose")

local function e(id, ft, text, want, solution, hint, extra)
  local spec = {
    id = id,
    ft = ft,
    text = text,
    want = want,
    solution = solution,
    par = util.count_keys(solution),
    hint = hint,
  }
  for k, v in pairs(extra or {}) do
    spec[k] = v
  end
  return D.edit(spec)
end

local zone_forbid = {
  "<Left>", "<Right>", "<Up>", "<Down>", "<Home>", "<End>", "<PageUp>", "<PageDown>", "<Del>", ":",
}

-- Visual quest: operators and typing are blocked in normal mode, so you
-- select with v or V first. In Visual mode they all work.
local SELECT_FIRST = {
  "d", "c", "y", "x", "X", "D", "C", "s", "S", "Y", ">", "<", "~", "gU", "gu", "g~", "J", "r", "R", ".",
  "i", "a", "I", "A", "o", "O",
}

-- Put-over quest: no changing or typing, so the word has to come from a register.
local FROM_REGISTER = { "c", "s", "S", "C", "R", ".", "i", "a", "I", "A", "o", "O" }

local BOSS = { "yyjp", "focwclerk<Esc>", "3j>>", "yap}p", "fscwbuy<Esc>", "4jdap" }

---------------------------------------------------------------------------
-- Side quests
---------------------------------------------------------------------------

local NAMES = { "best", "rent", "sale", "cost", "gift", "loan" }
local GOODS = { "mirror", "ribbon", "lantern", "candle", "basket", "teapot", "compass", "blanket" }

local side_makers = {
  -- yyp: duplicate a line
  function(rand, id)
    local s = gen.pick(rand, prose.sentences)
    return gen.edit({ id = id, lines = { s }, cursor = { 1, rand(0, #s - 1) }, want = { s, s }, solution = "yyp",
      hint = "yy copies the line, p puts it below." })
  end,
  -- ddp: swap two lines
  function(rand, id)
    local ps = gen.sample(rand, prose.sentences, 2)
    return gen.edit({ id = id, lines = { ps[1], ps[2] }, cursor = { 1, rand(0, 20) }, want = { ps[2], ps[1] },
      solution = "ddp", hint = "dd cuts the line, p puts it below the next one." })
  end,
  -- xp: two swapped letters
  function(rand, id)
    while true do
      local s = gen.pick(rand, prose.sentences)
      local spots = {}
      for st, w in s:gmatch("()(%a+)") do
        for i = 0, #w - 2 do
          if #w >= 5 and w:sub(i + 1, i + 1) ~= w:sub(i + 2, i + 2) then
            spots[#spots + 1] = st - 1 + i
          end
        end
      end
      if #spots > 0 then
        local c = gen.pick(rand, spots)
        local bad = s:sub(1, c) .. s:sub(c + 2, c + 2) .. s:sub(c + 1, c + 1) .. s:sub(c + 3)
        return gen.edit({ id = id, lines = { bad }, cursor = { 1, c }, want = { s }, solution = "xp",
          hint = "x cuts the letter, p puts it back one place later." })
      end
    end
  end,
  -- yiw j viwP: copy a word over another
  function(rand, id)
    local n1, n2 = unpack(gen.sample(rand, NAMES, 2))
    local w1, w2 = unpack(gen.sample(rand, GOODS, 2))
    local l1 = "const " .. n1 .. " = " .. w1 .. ";"
    return gen.edit({
      id = id,
      ft = "typescript",
      lines = { l1, "const " .. n2 .. " = " .. w2 .. ";" },
      cursor = { 1, 13 + rand(1, #w1 - 1) },
      want = { l1, "const " .. n2 .. " = " .. w1 .. ";" },
      solution = "yiwjviwP",
      hint = "yiw copies the word, viw selects the one below, P puts over it.",
    })
  end,
  -- ddGp: move the first line to the end
  function(rand, id)
    local ps = gen.sample(rand, prose.sentences, rand(4, 5))
    local want = vim.list_slice(ps, 2)
    want[#want + 1] = ps[1]
    return gen.edit({ id = id, lines = ps, cursor = { 1, rand(0, 15) }, want = want, solution = "ddGp",
      hint = "dd, G to the last line, p." })
  end,
  -- yy3p: several copies
  function(rand, id)
    local n = rand(3, 5)
    local line = "-- " .. gen.pick(rand, GOODS) .. " -- " .. gen.pick(rand, GOODS) .. " --"
    local want = {}
    for i = 1, n do
      want[i] = line
    end
    return gen.edit({ id = id, lines = { line }, cursor = { 1, rand(0, #line - 1) }, want = want,
      solution = "yy" .. (n - 1) .. "p", hint = "A count on p puts that many copies." })
  end,
}

local function side(rand)
  local out = {}
  for i, make in ipairs(util.shuffle(side_makers, rand)) do
    out[#out + 1] = make(rand, "market.side." .. i)
  end
  return out
end

---------------------------------------------------------------------------
-- Quests
---------------------------------------------------------------------------

return {
  id = "market",
  name = "Mirror Market",
  tagline = "A bazaar where every stall sells copies. Copy, cut, paste, select.",
  story = "Past the caverns lies a market of mirrors, where nothing is typed twice. Merchants copy whole lines, cut and move them, and select exactly what they want before they touch it.",
  learn = "Copy and paste with yy yiw p P, move lines with dd and p, select with v and V and then act, and paste over a selection with viwP.",
  skills = "yy yiw p P  dd p  v V  viwP",
  goal = "Make your text match the target",
  forbid = zone_forbid,
  forbid_notes = {
    [":"] = "No : commands here. Copy and paste with y and p.",
  },
  giver = {
    name = "Tessaly Copperhand",
    portrait = {
      "   .---.   ",
      "  ( ^_^ )  ",
      "  /|[]|\\   ",
      "   |__|    ",
      "   /  \\    ",
    },
  },
  quests = {
    {
      name = "The Copy Stall",
      talk = {
        "Welcome to the Mirror Market, where nobody types anything twice. y copies (we say yank) and p puts it back: below the line with p, above with P. yy yanks a whole line, yiw the word you're in.",
        "And dd doesn't just delete, it cuts. Press p afterwards and the line lands somewhere new. That's how you move code around.",
      },
      teach = {
        keys = { { "yy", "copy line" }, { "yiw", "copy word" }, { "p", "put after" }, { "P", "put before" }, { "dd p", "move line" } },
        hands = "y is the right index finger, p the right pinky. Copy, move, put, without looking down.",
        job = "Copy, move and swap lines and words until your text matches the target.",
      },
      challenges = {
        e("market.q1.01", "text", "▮Fresh bread, two coins a loaf.", "Fresh bread, two coins a loaf.\nFresh bread, two coins a loaf.",
          { "yyp" }, "yy copies the line, p puts the copy below."),
        e("market.q1.02", "text", "▮Second: pay the merchant.\nFirst: pick your goods.\nThird: walk away happy.",
          "First: pick your goods.\nSecond: pay the merchant.\nThird: walk away happy.", { "ddp" },
          "dd cuts the line, p puts it below the next one. Two lines swapped."),
        e("market.q1.03", "text", "Apples, a bag for one coin.\nPears, a bag for two coins.\n▮Today only: everything half price!",
          "Today only: everything half price!\nApples, a bag for one coin.\nPears, a bag for two coins.\nToday only: everything half price!",
          { "yy", "gg", "P" }, "Copy the line, go to the top, and P puts it above."),
        e("market.q1.04", "text", "Ask the black▮smith for nails.\nAsk the  for hinges.",
          "Ask the blacksmith for nails.\nAsk the blacksmith for hinges.", { "yiw", "j", "P" },
          "yiw copies the word and jumps to its start. j lands in the gap, P puts the word before the cursor."),
        e("market.q1.05", "text", "Fresh fish, caught this m▮roning.", "Fresh fish, caught this morning.", { "xp" },
          "x cuts one letter and p puts it after the next. The classic fix for swapped letters."),
        e("market.q1.06", "text", "▮P.S. Bring your own basket.\nDear shoppers,\nThe market opens at dawn.\nFish on the left, fruit on the right.",
          "Dear shoppers,\nThe market opens at dawn.\nFish on the left, fruit on the right.\nP.S. Bring your own basket.",
          { "dd", "G", "p" }, "Cut it, jump to the last line with G, put it below."),
      },
    },
    {
      name = "The Glass Gallery",
      talk = {
        "In the Glass Gallery you look before you touch. v starts selecting letters, V whole lines. Move to grow the selection, and you can see exactly what you'll get. Then press what to do with it: d deletes, c changes, y yanks, > indents, U shouts in capitals.",
        "Here d, c and y only work on a selection, so press v or V first.",
      },
      teach = {
        keys = { { "v", "select letters" }, { "V", "select lines" }, { "d c y", "act on it" }, { ">", "indent" }, { "U", "uppercase" } },
        hands = "v and V are the left index finger. Then move with the keys you know: e, j, t, $.",
        job = "Select first, then act. d, c and y are blocked until you've selected something.",
      },
      challenges = {
        e("market.q2.01", "text", "Our mirrors show you exactly as you are▮, only taller.",
          "Our mirrors show you exactly as you are.", { "vt.d" },
          "v, then t. to grow the selection up to the period, then d.", { forbid_normal = SELECT_FIRST }),
        e("market.q2.02", "text",
          "Mirrors, two coins each.\n▮Combs, one coin each.\nBrushes, three coins each.\nRibbons, free with any mirror.",
          "Mirrors, two coins each.\nRibbons, free with any mirror.", { "Vjd" },
          "V selects the line, j adds the next one, d deletes both.", { forbid_normal = SELECT_FIRST }),
        e("market.q2.03", "lua", "if open then\n▮sell(\"mirror\")\nsell(\"comb\")\nend",
          "if open then\n  sell(\"mirror\")\n  sell(\"comb\")\nend", { "Vj>" },
          "V, j, then > indents every selected line.", { forbid_normal = SELECT_FIRST }),
        e("market.q2.04", "text", "The price is ▮forty two coins.", "The price is ten coins.", { "veecten<Esc>" },
          "v, e e to cover both words, c to change them.", { forbid_normal = SELECT_FIRST }),
        e("market.q2.05", "text", "Grand opening: everything on sa▮le today.", "Grand opening: everything on SALE today.",
          { "viwU" }, "viw selects the word you're in, U makes it uppercase.", { forbid_normal = SELECT_FIRST }),
        e("market.q2.06", "text", "▮[apples]\n[pears]\n---", "[apples]\n[pears]\n---\n[apples]\n[pears]",
          { "Vjy", "G", "p" }, "Select two lines, y, jump to the end, put.", { forbid_normal = SELECT_FIRST }),
      },
    },
    {
      name = "The Swap Row",
      talk = {
        "On the Swap Row we trade one thing for another. Select something, press p, and what you yanked takes its place.",
        "But careful: p in Visual mode also yanks what it replaced, so your copy is gone. Use P instead and your copy stays, ready for the next swap. That one trick saves a lot of grief.",
      },
      teach = {
        keys = { { "viwP", "word ← yank" }, { "Vp", "line ← yank" }, { "yap", "copy paragraph" }, { "yy3p", "three copies" }, { "dwwP", "swap words" } },
        hands = "Yank once, put many times. Your fingers stay on y and p.",
        job = "Replace words and lines with what you yanked. Typing the words yourself is blocked here.",
      },
      challenges = {
        e("market.q3.01", "typescript", "const sale = silv▮er;\nconst rent = bronze;", "const sale = silver;\nconst rent = silver;",
          { "yiw", "j", "viwP" }, "yiw copies, j lands on the word below, viw selects it, P puts over it.",
          { forbid_normal = FROM_REGISTER }),
        e("market.q3.02", "text", "▮Open from dawn until dusk, every day but Sunday.\nClosed.",
          "Open from dawn until dusk, every day but Sunday.\nOpen from dawn until dusk, every day but Sunday.",
          { "yy", "j", "Vp" }, "Yank the good line, then V and p replace the bad one.", { forbid_normal = FROM_REGISTER }),
        e("market.q3.03", "text", "price = legen▮dary\ncolor = red\nsize = big",
          "price = legendary\ncolor = legendary\nsize = legendary", { "yiw", "j", "viwP", "j", "viwP" },
          "P in Visual mode keeps your yank, so the second swap still has it. With p you'd paste \"red\".",
          { forbid_normal = FROM_REGISTER }),
        e("market.q3.04", "lua", "function M.b▮uy(item)\n  return price[item]\nend\n\nreturn M",
          "function M.buy(item)\n  return price[item]\nend\n\nfunction M.buy(item)\n  return price[item]\nend\n\nreturn M",
          { "yapP" }, "yap copies the paragraph and its blank line, P puts it above.", { forbid_normal = FROM_REGISTER }),
        e("market.q3.05", "lua", "▮-- -- -- -- -- --", "-- -- -- -- -- --\n-- -- -- -- -- --\n-- -- -- -- -- --\n-- -- -- -- -- --",
          { "yy3p" }, "A count on p puts that many copies.", { forbid_normal = FROM_REGISTER }),
        e("market.q3.06", "text", "Tessaly sells ▮cheap only mirrors.", "Tessaly sells only cheap mirrors.", { "dwwP" },
          "dw cuts the word, w hops over the next one, P puts it back before the cursor.", { forbid_normal = FROM_REGISTER }),
      },
    },
    {
      name = "The Haggling Square",
      kind = "practice",
      optional = true,
      talk = {
        "The Haggling Square: same tricks, real code, and nothing is blocked. If a plain operator beats Visual mode, use it. Par knows.",
      },
      teach = {
        keys = { { "yy p", "" }, { "dd p", "" }, { "xp", "" }, { "yiw", "" }, { "viwP", "" }, { "V >", "" } },
        hands = "Pick the shortest way. Visual is for when you want to see it first.",
        job = "Copy, move and replace in TypeScript and Lua.",
      },
      challenges = {
        e("market.q4.01", "typescript", "▮import { buy } from \"./market\";",
          "import { buy } from \"./market\";\nimport { sell } from \"./market\";", { "yyp", "fb", "cwsell<Esc>" },
          "Copy the line, then change the one word."),
        e("market.q4.02", "lua", "▮local util = require(\"util\")\nlocal fs = require(\"fs\")",
          "local fs = require(\"fs\")\nlocal util = require(\"util\")", { "ddp" }, "Swap the two lines."),
        e("market.q4.03", "text", "We always rec▮ieve our goods on time.", "We always receive our goods on time.", { "xp" },
          "i before e, except here."),
        e("market.q4.04", "typescript", "function open() {\n▮unlock();\nlightLamps();\ngreet();\n}",
          "function open() {\n  unlock();\n  lightLamps();\n  greet();\n}", { ">2j" },
          ">2j indents this line and the two below. V2j> does the same, one key longer."),
        e("market.q4.05", "typescript", "printReceipt(amount, store);\nconst total = sub▮total + tax;",
          "printReceipt(subtotal, store);\nconst total = subtotal + tax;", { "yiw", "k", "viwP" },
          "Copy the word, go up, put it over the old one."),
        e("market.q4.06", "text", "▮Stall 7: mirrors and combs\nAsk for Tessaly\n--\nStall 9: ribbons",
          "Stall 7: mirrors and combs\nAsk for Tessaly\n--\nStall 9: ribbons\nStall 7: mirrors and combs\nAsk for Tessaly",
          { "yj", "G", "p" }, "yj yanks this line and the next. Then the end, then put."),
      },
    },
    {
      name = "Closing Time",
      kind = "mixed",
      optional = true,
      talk = {
        "Closing time, and the stalls are a mess. Copy and paste with everything you've learned before: A and o to add, >> to indent, ~ to fix a capital.",
      },
      teach = {
        keys = { { "dd p", "" }, { "yiw p", "" }, { "yy Vp", "" }, { "3yy", "" }, { "A o", "" }, { ">> ~", "" } },
        hands = "Move first, then type. Never retype what you can copy.",
        job = "Mix copy and paste with earlier keys to match the target.",
      },
      challenges = {
        e("market.q5.01", "typescript", "▮return total;\nconst total = a + b", "const total = a + b;\nreturn total;",
          { "ddp", "kA;<Esc>" }, "Move the line, then add the missing semicolon."),
        e("market.q5.02", "lua", "local inv▮entory = {}\nreturn", "local inventory = {}\nreturn inventory",
          { "yiw", "jA <Esc>p" }, "Copy the word, add a space at the end of the next line, put after it."),
        e("market.q5.03", "typescript", "if (open) {\n▮sell();\n}", "if (open) {\n  sell();\n  count++;\n}",
          { ">>", "ocount++;<Esc>" }, ">> indents the line, and o keeps the indent for the new one."),
        e("market.q5.04", "typescript", "▮const tax = rate * 0.2;\ncosnt tax = rat * 2.0;",
          "const tax = rate * 0.2;\nconst tax = rate * 0.2;", { "yy", "j", "Vp" },
          "The second line is a broken copy. Replace it with the good one."),
        e("market.q5.05", "text", "▮Monday: open\nTuesday: open\nWednesday: closed\n--",
          "Monday: open\nTuesday: open\nWednesday: closed\n--\nMonday: open\nTuesday: open\nWednesday: closed",
          { "3yy", "G", "p" }, "3yy yanks three lines."),
        e("market.q5.06", "text", "tessaly sells ▮cheap only mirrors.", "Tessaly sells only cheap mirrors.",
          { "dwwP", "0~" }, "Swap the words, then ~ fixes the capital at the start."),
      },
    },
  },
  boss = {
    name = "The Counterfeiter",
    talk = {
      "The Counterfeiter has been at my ledger: a clerk missing, a function without its twin, notes that shouldn't be there. Two minutes, and copy everything you can.",
    },
    teach = {
      keys = { { "yy p", "" }, { "cw", "" }, { ">>", "" }, { "yap } p", "" }, { "dap", "" } },
      hands = "Copy what exists. Type only what's new.",
      job = "Add the clerk, indent the body, give sell a twin called buy, drop the TODO. 120 seconds.",
    },
    counts = true,
    challenge = D.edit({
      id = "market.boss",
      ft = "lua",
      time_limit = 120,
      text = [=[
-- market.lua
local M = {}
▮M.owner = "Tessaly Copperhand"
M.open = false

function M.sell(item)
return item.price
end

-- TODO: delete this note
-- and this one

return M]=],
      want = [=[
-- market.lua
local M = {}
M.owner = "Tessaly Copperhand"
M.open = false
M.clerk = "Tessaly Copperhand"

function M.sell(item)
  return item.price
end

function M.buy(item)
  return item.price
end

return M]=],
      solution = BOSS,
      par = util.count_keys(BOSS),
      hint = "yyjp for the clerk, >> the body, yap } p to copy the function, cw to rename, dap the TODO.",
    }),
  },
  side = side,
  side_talk = "New stock arrived. Same tricks, fresh goods.",
  side_teach = {
    keys = { { "yy p", "" }, { "dd p", "" }, { "xp", "" }, { "viwP", "" } },
    hands = "Copy, move, put.",
    job = "Six fresh copy-and-paste jobs. Beat par for the bonus.",
  },
}
