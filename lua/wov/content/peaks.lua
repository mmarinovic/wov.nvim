-- Zone 7: Leaping Peaks. gg G 42G, relative counts (5j 12k), { } %, H M L,
-- <C-d> <C-u>. Every challenge runs on a long text (125-228 lines) from
-- peaks_text.lua, so walking line by line is not an option.
--
-- Static pars come from the solver with long counts (up to 228G, 99j) and
-- f/F/t/T on the involved lines. H M L <C-d> <C-u> are left out of static
-- pars on purpose: they depend on the window height, so those keys get their
-- own challenges with `target_motion` and a hand-set par.

local T = require("wov.content.peaks_text")
local gen = require("wov.gen")
local prose = require("wov.content.prose")
local util = require("wov.util")

local C, TS, LUA = T.chronicle(), T.typescript(), T.lua()
local find = T.find

-- Keys that would skip the lesson on move challenges (sentence and bracket
-- jumps, line-start motions). Zone-wide forbids would also block them in
-- insert mode and inside text objects, so they live on each move challenge.
local MOVE_FORBID = { "(", ")", "[", "]", "+", "-", "_", "<CR>", "<BS>", "<Space>", "|" }

local function mv(id, ft, lines, cursor, targets, solution, par, hint, extra)
  local ch = {
    id = id,
    kind = "move",
    ft = ft,
    start = lines,
    cursor = cursor,
    target = #targets == 1 and targets[1] or targets,
    solution = solution,
    par = par,
    hint = hint,
    forbid = MOVE_FORBID,
  }
  for k, v in pairs(extra or {}) do
    ch[k] = v
  end
  return ch
end

--- Window-relative target: found at mount time by running `motion` from the
--- start, with the view scrolled so `topline` is the first visible line.
local function dyn(id, ft, lines, cursor, topline, motion, hint)
  return {
    id = id,
    kind = "move",
    ft = ft,
    start = lines,
    cursor = cursor,
    topline = topline,
    dynamic = true,
    target = motion,
    solution = motion,
    par = util.count_keys(motion),
    hint = hint,
    forbid = MOVE_FORBID,
  }
end

local function ed(id, ft, lines, cursor, want, solution, par, hint)
  return {
    id = id,
    kind = "edit",
    ft = ft,
    start = lines,
    cursor = cursor,
    target = want,
    solution = solution,
    par = par,
    hint = hint,
  }
end

--- Copy of `lines` with `fn(copy)` applied.
local function changed(lines, fn)
  local out = vim.deepcopy(lines)
  fn(out)
  return out
end

local LINES = { "j", "k", "gg", "G" }
local STRUCT = { "j", "k", "gg", "G", "{", "}", "%" }
local OLD = { "h", "l", "w", "b", "e", "W", "B", "E", "ge", "0", "^", "$" }

local function keys(...)
  local out = {}
  for _, l in ipairs({ ... }) do
    vim.list_extend(out, l)
  end
  return out
end

-- Positions used below.
local ts_list = find(TS, "list.reduce", 3) -- the line summit.ts:2 complains about
local ts_lantern = find(TS, "export class LanternStore")
local ts_lantern_end = { ts_lantern[1] + 10, 0 }
local ts_boot_if_end = { find(TS, "export function findBoot")[1] + 4, 4 }
local ts_chart = find(TS, "export function validateChart")
local ts_stove = find(TS, "export class StoveStore")
local lua_bad = find(LUA, "height = 3700")
local lua_frozen = find(LUA, "M.trails.frozen_stair")

-- Mixed quest edits.
local lua_fix = changed(LUA, function(l)
  l[lua_bad[1]] = l[lua_bad[1]]:gsub("3700", "3800")
end)
local chart_msg = find(TS, "\"name is required\"", 2)
local ts_msg = changed(TS, function(l)
  l[chart_msg[1]] = l[chart_msg[1]]:gsub("name is required", "give it a title")
end)
local total_boot = find(TS, "export function totalBootSize")
local ts_noboot = changed(TS, function(l)
  for _ = 1, 4 do
    table.remove(l, total_boot[1])
  end
end)

local zone = {
  id = "peaks",
  name = "Leaping Peaks",
  tagline = "The trail is three hundred lines long. Nobody walks it.",
  story = "The Leaping Peaks rise above the village of Lowmarrow. The trails are long, the air is thin, and the guides only respect climbers who jump.",
  learn = "Jump through long files: to a line number (42G), by relative counts (12k), by paragraph and bracket ({ } %), and by screen (H M L, Ctrl-d, Ctrl-u).",
  skills = "gg G 42G 5j  { } %  H M L ^d ^u",
  goal = "Reach the marked spot fast",
  motions = keys(OLD, STRUCT),
  forbid = {
    "<Left>", "<Right>", "<Up>", "<Down>", "<Home>", "<End>", "<PageUp>", "<PageDown>",
    "<S-Up>", "<S-Down>", "<C-f>", "<C-b>", "<C-e>", "<C-y>",
    "/", "?", "n", "N", "*", "#",
  },
  giver = {
    name = "Brannoc Ropewright",
    portrait = {
      "    /\\     ",
      "   /  \\    ",
      "  ( ò‿ó )  ",
      "  /|≈≈|\\  ",
      "   d  b    ",
    },
  },
  quests = {
    {
      name = "The Switchback Stairs",
      motions = keys(OLD, LINES),
      counts = true,
      talk = {
        "Up here we count lines, not steps. The numbers on the left are your trail markers.",
        "gg takes you to the top, G to the bottom, and 47G straight to line 47.",
        "The relative numbers say how far a line is from you. 9j is nine lines down, two keys.",
      },
      teach = {
        keys = { { "gg", "first line" }, { "G", "last line" }, { "47G", "line 47" }, { "9j", "9 down" }, { "8k", "8 up" } },
        hands = "Type the number first, then G, j or k. Your right hand stays home, only one finger visits the number row.",
        job = "Jump to each marked line. The contents list and error messages tell you the line numbers.",
      },
      challenges = {
        mv("peaks.q1.01", "text", C, { 60, 0 }, { { 1, 0 } }, "gg", 2, "gg: back to the very first line."),
        mv("peaks.q1.02", "text", C, { 3, 0 }, { { #C, 0 } }, "G", 1, "G: all the way down."),
        mv("peaks.q1.03", "text", C, { 6, 0 }, { find(C, "Chapter III") }, "47G", 3,
          "The contents line says chapter III starts on line 47. Type 47G."),
        mv("peaks.q1.04", "text", C, { 17, 0 }, { find(C, "At the edge") }, "9j", 2,
          "Read the relative number next to the mark, then type it before j."),
        mv("peaks.q1.05", "typescript", TS, { 2, 0 }, { ts_list }, "78Gfl", 5,
          "The error names the line. Jump there with G, then f to the word."),
        mv("peaks.q1.06", "text", C, { 9, 0 }, { find(C, "Chapter VI"), find(C, "Long speeches"), { 1, 0 } },
          { "94G", "8k", "gg" }, 7, "Line number from the contents, a relative hop up, then home."),
      },
    },
    {
      name = "Bracket Ridge",
      motions = keys(OLD, STRUCT),
      counts = true,
      talk = {
        "Text has shape. Paragraphs are separated by blank lines, and } and { jump between them.",
        "Code has brackets. Put the cursor on one and % jumps to its partner.",
        "No bracket under the cursor? % looks ahead on the line for the first one.",
      },
      teach = {
        keys = { { "}", "next blank line" }, { "{", "previous blank line" }, { "3}", "3 paragraphs" }, { "%", "matching bracket" } },
        hands = "Shift with the left pinky for { and }. % is Shift+5, a stretch for the left index.",
        job = "Hop by paragraph in the chronicle and by bracket in the code.",
      },
      challenges = {
        mv("peaks.q2.01", "text", C, { 49, 0 }, { { 52, 0 } }, "}", 1, "} lands on the blank line after the paragraph."),
        mv("peaks.q2.02", "text", C, { 65, 0 }, { { 77, 0 } }, "3}", 2, "Three paragraphs down: 3}."),
        mv("peaks.q2.03", "text", C, { 106, 0 }, { { 93, 0 } }, "4{", 2, "{ goes back a paragraph. A chapter title on its own counts as one."),
        mv("peaks.q2.04", "typescript", TS, ts_lantern, { ts_lantern_end }, "%", 1,
          "Not on a bracket? % looks ahead on the line, finds the {, and jumps to the } that closes the class."),
        mv("peaks.q2.05", "typescript", TS, ts_boot_if_end, { { ts_boot_if_end[1] - 2, 24 } }, "%", 1,
          "On a closing } already. % goes back to its opening {."),
        mv("peaks.q2.06", "typescript", TS, ts_chart, { { ts_chart[1] + 9, 0 }, { ts_chart[1], #TS[ts_chart[1]] - 1 } },
          { "$%", "%" }, 3, "Down to the end of the function, then back to where it opens."),
      },
    },
    {
      name = "The Cloud Ledge",
      talk = {
        "Up in the clouds you see only what fits in your window. Use it.",
        "H jumps to the top of the window, M to the middle, L to the bottom.",
        "Ctrl-d scrolls down half a window and takes you along. Ctrl-u comes back up.",
      },
      teach = {
        keys = { { "H", "window top" }, { "M", "window middle" }, { "L", "window bottom" }, { "<C-d>", "half page down" }, { "<C-u>", "half page up" } },
        hands = "Ctrl is the left pinky (or Caps Lock, if you remapped it). d and u are close to home.",
        job = "The marks depend on your window size. Read where they are, then pick the jump.",
      },
      challenges = {
        dyn("peaks.q3.01", "typescript", TS, { 3, 0 }, 1, "L", "The mark is on the last visible line. L."),
        dyn("peaks.q3.02", "text", C, { 46, 0 }, 40, "H", "The mark is on the first visible line. H."),
        dyn("peaks.q3.03", "typescript", TS, { 81, 0 }, 80, "M", "Halfway down the window. M."),
        dyn("peaks.q3.04", "text", C, { 3, 0 }, 1, "<C-d>", "Half a window down: Ctrl-d."),
        dyn("peaks.q3.05", "typescript", TS, { 155, 0 }, 150, "<C-u>", "Half a window up: Ctrl-u."),
        dyn("peaks.q3.06", "typescript", TS, { 12, 0 }, 10, "<C-d><C-d>", "A whole window down, in two half steps."),
      },
    },
    {
      name = "The Scree Field",
      kind = "practice",
      optional = true,
      motions = keys(OLD, STRUCT),
      counts = true,
      talk = {
        "Loose stones and a Lua file. Same jumps, new slope.",
      },
      teach = {
        keys = { { "64G", "line" }, { "gg", "top" }, { "%", "block end" }, { "2}", "paragraphs" }, { "%", "bracket" }, { "L", "window bottom" } },
        hands = "Think in jumps: where is it, and what is the biggest leap that lands there?",
        job = "Six marks in trails.lua.",
      },
      challenges = {
        mv("peaks.q4.01", "lua", LUA, { 2, 0 }, { { lua_bad[1], 2 } }, "64Gw", 4,
          "Line 64 from the warning, then onto the word."),
        mv("peaks.q4.02", "lua", LUA, { 120, 0 }, { { 1, 0 } }, "gg", 2, "Top of the file."),
        mv("peaks.q4.03", "lua", LUA, lua_frozen, { { lua_frozen[1] + 9, 0 } }, "%", 1, "% finds the { on the line and jumps to its }."),
        mv("peaks.q4.04", "lua", LUA, { 97, 0 }, { { 118, 0 } }, "2}", 2, "Two blank lines down."),
        mv("peaks.q4.05", "lua", LUA, { 112, 4 }, { { 112, #LUA[112] - 4 } }, "%", 1,
          "Not on a bracket? % finds the next one on the line and jumps to its partner."),
        dyn("peaks.q4.06", "lua", LUA, { 33, 0 }, 30, "L", "Bottom of the window."),
      },
    },
    {
      name = "Rope and Hammer Camp",
      kind = "mixed",
      optional = true,
      motions = keys(OLD, STRUCT),
      counts = true,
      talk = {
        "At camp we fix gear. Jump to the problem, then use what you learned below: f, r, ci\", dap.",
        "Big leap first, small step second, then the fix.",
      },
      teach = {
        keys = { { "78G", "line" }, { "f", "find" }, { "r", "replace char" }, { "ci\"", "change string" }, { "dap", "delete paragraph" } },
        hands = "Leap, aim, fix. Three moves.",
        job = "Find each spot fast, and fix it when there is a target to match.",
      },
      challenges = {
        mv("peaks.q5.01", "typescript", TS, { 1, 0 }, { find(TS, "sum,", 2) }, "78G6w", 5,
          "Jump to the line, then count the words: brackets are words too."),
        ed("peaks.q5.02", "lua", LUA, { 2, 0 }, lua_fix, "64Gf7r8", 7,
          "The warning names the line. 3700 should be 3800: jump, find the 7, replace it."),
        mv("peaks.q5.03", "lua", LUA, { 109, 0 }, { { 117, 0 }, find(LUA, "stops) do") }, { "8j", "4k3b" }, 6,
          "Down to the end of the function, then up a few lines and back along by words."),
        ed("peaks.q5.04", "typescript", TS, { 2, 0 }, ts_msg, "90Gci\"give it a title<Esc>", 22,
          "Jump to line 90, then ci\" finds the string on that line."),
        mv("peaks.q5.05", "text", C, { 1, 0 }, { find(C, "goat on it") }, "27G4w", 5, "Line first, then words."),
        ed("peaks.q5.06", "typescript", TS, { 2, 0 }, ts_noboot, "78Gdap", 6,
          "The broken function starts near line 78. dap deletes it with its blank line."),
      },
    },
  },
  boss = {
    name = "Old Thunderhorn",
    talk = {
      "Old Thunderhorn guards the summit. It is a ram, it is enormous, and it has read summit.ts.",
      "Six marks across two hundred lines, ninety seconds. Line numbers, brackets, counts. Go.",
    },
    teach = {
      keys = { { "78G", "line" }, { "6k", "relative" }, { "%", "bracket" }, { "gg", "top" }, { "G", "bottom" }, { "}", "paragraph" } },
      hands = "Big leaps, small corrections. Do not walk.",
      job = "Hit all 6 marks in 90 seconds.",
    },
    counts = true,
    motions = keys(OLD, STRUCT),
    challenge = mv("peaks.boss", "typescript", TS, { 2, 0 },
      { ts_list, ts_boot_if_end, ts_stove, { ts_stove[1] + 10, 0 }, { 4, 0 }, { #TS, 0 } },
      { "78Gfl", "6k", "5}w", "%", "4G", "G" }, 14,
      "The error names the first line. From there, count, jump and match.", { time_limit = 90 }),
  },
  side_talk = "The trails change every season. New marks, same jumps.",
  side_teach = {
    keys = { { "42G", "line" }, { "12k", "relative" }, { "}", "paragraph" }, { "%", "bracket" }, { "L", "window" } },
    hands = "Leap first, correct second.",
    job = "Fresh marks on a freshly written trail.",
  },
}

--- Prose: paragraphs of 2-4 sentences separated by blank lines.
local function side_prose(rand, paras)
  local lines = {}
  local pool = util.shuffle(prose.sentences, rand)
  local i = 1
  for p = 1, paras do
    if p > 1 then
      lines[#lines + 1] = ""
    end
    for _ = 1, rand(2, 4) do
      lines[#lines + 1] = pool[(i - 1) % #pool + 1]
      i = i + 1
    end
  end
  return lines
end

local side_names = { "Rope", "Tent", "Torch", "Sled", "Pick", "Pack", "Cloak", "Kettle", "Spade", "Lamp" }

--- TypeScript: a run of small functions, each with nested braces.
local function side_ts(rand, count)
  local lines = {}
  for _, name in ipairs(gen.sample(rand, side_names, count)) do
    local limit = rand(2, 9) * 10
    vim.list_extend(lines, {
      "export function check" .. name .. "(weight: number): boolean {",
      "  if (weight > " .. limit .. ") {",
      "    log(\"" .. name:lower() .. " too heavy\");",
      "    return false;",
      "  }",
      "  return true;",
      "}",
      "",
    })
  end
  table.remove(lines)
  return lines
end

--- Rows whose line starts with a non-blank (targets at col 0 stay simple).

---------------------------------------------------------------------------
-- Side quests: drills on freshly generated text. Each drill switches off
-- every motion except the ones it trains, so the par is known by
-- construction (no solver at runtime).
---------------------------------------------------------------------------

local DIGITS = { "1", "2", "3", "4", "5", "6", "7", "8", "9" }
local ALL_MOTIONS = vim.list_extend({
  "h", "j", "k", "l", "w", "b", "e", "W", "B", "E", "ge", "gE", "go", "0", "^", "$",
  "f", "F", "t", "T", ";", ",", "G", "gg", "{", "}", "%", "H", "M", "L",
  "<C-d>", "<C-u>", "<C-e>", "<C-y>", "<C-f>", "<C-b>", "<C-o>", "<C-i>", "`", "'",
  "+", "-", "_", "(", ")", "[", "]", "|", "<CR>", "<BS>", "<Space>",
}, vim.deepcopy(DIGITS))

--- Forbid every motion except `allowed`.
local function only(allowed)
  local keep = {}
  for _, k in ipairs(allowed) do
    keep[k] = true
  end
  local out = {}
  for _, k in ipairs(ALL_MOTIONS) do
    if not keep[k] then
      out[#out + 1] = k
    end
  end
  return out
end

--- Cost of a counted motion repeated n times: "n" .. key, or key alone.
local function counted_key(n, key)
  if n == 1 then
    return key
  end
  return n .. key
end

local function drill(id, ft, lines, cursor, targets, solution, allowed, hint)
  local segs = type(solution) == "table" and solution or { solution }
  return {
    id = id,
    kind = "move",
    ft = ft,
    start = lines,
    cursor = cursor,
    target = #targets == 1 and targets[1] or targets,
    solution = #segs == 1 and segs[1] or segs,
    par = util.count_keys(segs),
    hint = hint,
    forbid = only(allowed),
  }
end

function zone.side(rand)
  local list = {}

  -- 1. Line numbers only: digits, G, gg.
  do
    local lines = side_prose(rand, rand(14, 18))
    local r = rand(10, #lines - 1)
    local from = rand(1, #lines)
    while from == r do
      from = rand(1, #lines)
    end
    list[#list + 1] = drill("peaks.side.1", "text", lines, { from, 0 }, { { r, 0 } }, r .. "G",
      vim.list_extend({ "G", "gg" }, vim.deepcopy(DIGITS)), "Only line numbers work here. The mark is on line " .. r .. ": " .. r .. "G.")
  end

  -- 2. Relative jumps only: digits, j, k.
  do
    local lines = side_prose(rand, rand(10, 14))
    local from = rand(12, #lines - 12)
    local d = rand(3, 11) * (rand(0, 1) == 0 and 1 or -1)
    local key = d > 0 and "j" or "k"
    list[#list + 1] = drill("peaks.side.2", "text", lines, { from, 0 }, { { from + d, 0 } }, counted_key(math.abs(d), key),
      vim.list_extend({ "j", "k" }, vim.deepcopy(DIGITS)), "Only j and k, with a count. Read the relative number.")
  end

  -- 3. Paragraphs only: digits, { and }.
  do
    local lines = side_prose(rand, rand(10, 14))
    local blanks = {}
    for r, l in ipairs(lines) do
      if l == "" then
        blanks[#blanks + 1] = r
      end
    end
    local k = rand(2, math.min(7, #blanks))
    list[#list + 1] = drill("peaks.side.3", "text", lines, { 1, 0 }, { { blanks[k], 0 } }, counted_key(k, "}"),
      vim.list_extend({ "{", "}" }, vim.deepcopy(DIGITS)), "Only paragraph jumps. Count the blank lines: " .. k .. "}.")
  end

  -- 4. Brackets only: $ onto the {, then % there and back.
  do
    local lines = side_ts(rand, rand(5, 7))
    local heads = {}
    for r, l in ipairs(lines) do
      if l:match("^export function") then
        heads[#heads + 1] = r
      end
    end
    local h = heads[rand(1, #heads)]
    list[#list + 1] = drill("peaks.side.4", "typescript", lines, { h, 0 }, { { h + 6, 0 }, { h, #lines[h] - 1 } },
      { "$%", "%" }, { "$", "0", "^", "%" }, "% from the first bracket is the ( here. $ first, then %. % again to come back.")
  end

  -- 5. Top and bottom only: G and gg.
  do
    local lines = side_prose(rand, rand(10, 14))
    local from = rand(5, #lines - 5)
    list[#list + 1] = drill("peaks.side.5", "text", lines, { from, 0 }, { { #lines, 0 }, { 1, 0 } }, { "G", "gg" },
      { "G", "gg" }, "Bottom with G, top with gg.")
  end

  -- 6. A window jump (H, M, L or a half page), resolved at mount time.
  local lines = side_prose(rand, rand(30, 40))
  local motion = gen.pick(rand, { "H", "M", "L", "<C-d>", "<C-u>" })
  local top = motion == "<C-u>" and rand(40, 60) or rand(1, 10)
  local cur = (motion == "H" or motion == "<C-u>") and top + 4 or top + 1
  list[#list + 1] = dyn("peaks.side.6", "text", lines, { cur, 0 }, top, motion, "A window jump: H, M, L, Ctrl-d or Ctrl-u.")

  return list
end

return zone
