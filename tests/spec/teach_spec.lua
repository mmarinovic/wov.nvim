-- The teaching layer: explaining keys, coaching a run, practising on your
-- own code, and the replay narrator.

local T = require("helpers")
local content = require("wov.content")
local util = require("wov.util")

T.describe("explain", function()
  local explain = require("wov.teach.explain")

  local function texts(keys)
    return vim.tbl_map(function(s)
      return s.text
    end, explain.parse(keys))
  end

  T.it("reads operators, counts, motions and text objects", function()
    T.eq(texts("3dw"), { "delete 3 words" })
    T.eq(texts("d3w"), { "delete 3 words" })
    T.eq(texts("2d3w"), { "delete 6 words" })
    T.eq(texts("dd"), { "delete the line" })
    T.eq(texts("3yy"), { "copy 3 lines" })
    T.eq(texts("guu"), { "lowercase the line" })
    T.eq(texts("gUiw"), { "uppercase the word" })
    T.eq(texts("da("), { "delete ( ) and all inside" })
    T.eq(texts("dt,"), { 'delete up to ","' })
    T.eq(texts("cgn"), { "change the next match" })
    T.eq(texts('"_dd'), { "delete the line (without saving it)" })
    T.eq(texts('"ayiw'), { "copy the word (into register a)" })
  end)

  T.it("reads motions with counts and ordinals", function()
    T.eq(texts("5j"), { "down 5 lines" })
    T.eq(texts("3f."), { 'to the 3rd "."' })
    T.eq(texts("2fe"), { 'to the 2nd "e"' })
    T.eq(texts("11w"), { "11 words forward" })
    T.eq(texts("12G"), { "line 12" })
    T.eq(texts("$"), { "line end" })
  end)

  T.it("glues insert-mode text onto the command that started it", function()
    T.eq(texts("ci(x, y<Esc>"), { 'change inside ( ) → "x, y"' })
    T.eq(texts("A;<Esc>"), { 'append at line end → ";"' })
    T.eq(texts("cwShe<Esc>"), { 'change word → "She"' })
    local s = explain.parse("ohello<Esc>")[1]
    T.eq(s.keys, "ohello<Esc>")
    T.eq(s.n, 7)
    T.eq(s.typed, "hello")
  end)

  T.it("reads visual mode, search, :s with its answers, and macros", function()
    T.eq(texts("vjd"), { "select characters", "extend: down", "delete the selection" })
    T.eq(texts("<C-v>2jI// <Esc>"), {
      "select a block",
      "extend: down 2 lines",
      'insert on every selected line → "// "',
    })
    T.eq(texts("/foo<CR>n"), { 'search for "foo"', "next match" })
    T.eq(texts(":%s/a/b/gc<CR>yyn"), {
      'replace every "a" with "b" in the whole file, asking each time',
      "answer: yes, yes, skip",
    })
    T.eq(texts(":g/TODO/d<CR>"), { 'delete every line matching "TODO"' })
    T.eq(texts("qaA;<Esc>jq3@a"), {
      "record a macro into a",
      'append at line end → ";"',
      "down",
      "stop recording",
      "play macro a 3 times",
    })
  end)

  T.it("calls out an Esc that does nothing", function()
    local s = explain.parse("<Esc>")[1]
    T.eq(s.kind, "noop")
  end)

  T.it("groups repeats", function()
    local g = explain.group(explain.parse("wWWww"))
    T.eq(
      vim.tbl_map(function(s)
        return s.keys .. "=" .. s.text
      end, g),
      { "w=next word", "WW=next WORD ×2", "ww=next word ×2" }
    )
  end)

  T.it("pretty-prints special keys", function()
    T.eq(explain.pretty("ciwx<Esc>"), "ciwx⎋")
    T.eq(explain.pretty("A<C-w>a<CR>"), "A⌃wa⏎")
  end)

  T.it("understands every solution in the game, key for key", function()
    local seen = 0
    for _, id in ipairs(content.order) do
      local zone = assert(content.get(id))
      local list = {}
      for _, q in ipairs(zone.quests) do
        vim.list_extend(list, q.challenges)
      end
      if zone.boss then
        list[#list + 1] = zone.boss.challenge
      end
      for _, ch in ipairs(list) do
        local n = 0
        for _, s in ipairs(explain.parse(ch.solution)) do
          T.ok(s.kind ~= "unknown", ch.id .. ": can't explain " .. s.keys .. " in " .. util.join(ch.solution))
          T.ok(s.text ~= "", ch.id .. ": no words for " .. s.keys)
          n = n + s.n
        end
        T.eq(n, util.count_keys(ch.solution), ch.id .. ": steps lose keys")
        seen = seen + 1
      end
    end
    T.ok(seen >= 300, "expected every challenge, saw " .. seen)
  end)
end)

T.describe("coach", function()
  local coach = require("wov.teach.coach")
  local function keys(s)
    return util.tokenize(s)
  end

  T.it("turns repeats into counts, with what it saves", function()
    local f = coach.analyze(keys("jjjj"), "4j")[1]
    T.eq({ f.you, f.better, f.saves }, { "jjjj", "4j", 2 })
  end)

  T.it("merges several runs of one command", function()
    local f = coach.analyze(keys("wwwbwwwwww"))[1]
    T.eq({ f.better, f.saves }, { "6w", 5 }) -- www → 3w saves 1, wwwwww → 6w saves 4
    T.ok(f.why:find("2 runs", 1, true), f.why)
  end)

  T.it("doesn't count letters typed in insert mode as motions", function()
    T.eq(coach.analyze(keys("ijjjj<Esc>")), {})
  end)

  T.it("flags Esc in normal mode and keys the challenge blocks", function()
    local found = coach.analyze(keys("<Esc>lll<Esc>w"), nil, 5, { "l" })
    local by = {}
    for _, f in ipairs(found) do
      by[f.why:match("^%S+")] = f
    end
    T.eq(found[1].saves, 3)
    T.ok(found[1].why:find("blocked", 1, true), "blocked keys come first: they saved the most")
    T.eq(by["already"].saves, 2)
  end)

  T.it("flags backspacing a word away and arrow keys", function()
    local found = coach.analyze(keys("Aword<BS><BS><BS><BS><Esc><Down>"))
    local better = vim.tbl_map(function(f)
      return f.better
    end, found)
    T.ok(vim.tbl_contains(better, "⌃w"), vim.inspect(found))
    T.ok(vim.tbl_contains(better, "hjkl"), vim.inspect(found))
  end)

  T.it("suggests a tool the par run used and you didn't", function()
    local found = coach.analyze(keys("lllllllx"), "f(x")
    local new = found[#found]
    T.eq({ new.kind, new.better }, { "new", "f(" })
  end)
end)

T.describe("motion model", function()
  local model = require("wov.authoring.model")

  -- Every motion the model knows, from random spots in real text, against
  -- what Neovim does with the same keys.
  T.it("moves exactly like Neovim", function()
    local buffer = require("wov.game.buffer")
    local texts = {}
    for _, f in ipairs({ "lua/wov/session.lua", "README.md", "doc/wov.txt" }) do
      local ls = vim.fn.readfile(T.root .. "/" .. f)
      for s = 1, #ls - 25, 61 do
        local chunk = {}
        for k = s, s + 24 do
          chunk[#chunk + 1] = (ls[k]:gsub("\t", "    "):gsub("%s+$", ""))
        end
        texts[#texts + 1] = chunk
      end
    end
    for _, id in ipairs({ "wordwood", "findfar", "peaks" }) do
      for _, q in ipairs(assert(content.get(id)).quests) do
        texts[#texts + 1] = q.challenges[1].start
      end
    end
    local motions = {
      "h",
      "l",
      "j",
      "k",
      "w",
      "b",
      "e",
      "W",
      "B",
      "E",
      "ge",
      "gE",
      "0",
      "^",
      "$",
      "{",
      "}",
      "3w",
      "5j",
      "4k",
      "2e",
      "3b",
      "2$",
      "7l",
      "3h",
      "2}",
      "2{",
      "4E",
      "3gE",
      ";",
      ",",
      "fa",
      "Fe",
      "ta",
      "Te",
      "2fe",
      "t(",
      "f.",
      "F,",
      "f)",
    } -- stylua: ignore
    local rand = util.rng(11)
    T.reset_windows()
    local win = vim.api.nvim_get_current_win()
    local checks, moved = 0, 0
    for ti, lines in ipairs(texts) do
      local b = buffer.create(lines, "text", { modifiable = false })
      vim.api.nvim_win_set_buf(win, b)
      buffer.setup_win(win)
      buffer.apply_globals()
      local m = model.new(lines)
      for _ = 1, 40 do
        local r = rand(1, #lines)
        local i = rand(1, math.max(1, #m.chars[r]))
        local col = model.col(m, r, i)
        local cs = ({ "", "e10", "a00", "(11", "o01" })[rand(1, 5)]
        local mo = motions[rand(1, #motions)]
        local v = vim.fn.virtcol({ r, col + 1 }) - 1
        vim.fn.winrestview({ lnum = r, col = col, curswant = v })
        if cs == "" then
          vim.fn.setcharsearch({ char = "", forward = 1, ["until"] = 0 })
        else
          vim.fn.setcharsearch({
            char = cs:sub(1, 1),
            forward = tonumber(cs:sub(2, 2)),
            ["until"] = tonumber(cs:sub(3, 3)),
          })
        end
        pcall(vim.api.nvim_feedkeys, util.termcodes(mo), "nx", false)
        local got = vim.api.nvim_win_get_cursor(win)
        local q = model.apply(m, { r, i, v, cs }, mo)
        local want = q and { q[1], model.col(m, q[1], q[2]) } or { r, col }
        T.eq(got, want, string.format("text %d: %s from {%d,%d} (%q)", ti, mo, r, col, lines[r]))
        checks = checks + 1
        if got[1] ~= r or got[2] ~= col then
          moved = moved + 1
        end
      end
      buffer.restore_globals()
    end
    T.ok(checks > 1000 and moved > checks / 2, ("only %d of %d checks moved"):format(moved, checks))
  end)

  T.it("aims at a set of columns, or anywhere on a line", function()
    local m = model.new({ "local name = value", "", "return name" })
    local motions = { "j", "k", "w", "b", "e", "2j" }
    T.eq({ model.path(m, { 1, 0 }, { 3 }, motions) }, { 2, "2j", { 3, 1, 0, "" } })
    -- "name" is columns 6 to 9: w lands on its first letter.
    T.eq({ model.path(m, { 1, 0 }, { 1, cols = { 6, 7, 8, 9 } }, motions) }, { 1, "w", { 1, 7, 6, "" } })
    -- From inside "local", e reaches the end of "name" no sooner than w.
    T.eq({ model.path(m, { 1, 4 }, { 1, cols = { 9 } }, motions) }, { 1, "e", { 1, 10, 9, "" } })
  end)

  T.it("finds short paths", function()
    local m = model.new({ "local name = value", "", "return name" })
    T.eq({ model.path(m, { 1, 0 }, { 1, 13 }, { "w", "e", "b", "3w" }) }, { 2, "3w", { 1, 14, 13, "" } })
    local cost, keys = model.path(m, { 1, 0 }, { 3, 7 }, { "j", "k", "w", "b", "e", "2j", "}" })
    T.eq(cost, 3)
    T.ok(keys == "2jw" or keys == "}jw" or keys == "}2w" or keys == "2j" .. "w", keys)
  end)
end)

T.describe(":WoV here", function()
  local here = require("wov.teach.here")
  local solver = require("wov.authoring.solver")

  local function source_of(lines, tabstop)
    T.reset_windows()
    local b = vim.api.nvim_get_current_buf()
    vim.bo[b].tabstop = tabstop or 8
    vim.api.nvim_buf_set_lines(b, 0, -1, false, lines)
    vim.bo[b].modified = false
    return here.source(b, 1)
  end

  T.it("refuses a buffer with too little in it", function()
    local src, problem = source_of({ "just a line" })
    T.eq(src, nil)
    T.ok(problem and problem:find("too little"), problem)
  end)

  T.it("builds a verified tour, each challenge starting where the last landed", function()
    local lines = vim.fn.readfile(T.root .. "/lua/wov/session.lua", "", 40)
    local src = assert(source_of(lines))
    vim.o.columns, vim.o.lines = 160, 50
    local tour = here.tour(src, util.rng(5))
    T.eq(#tour, here.ROUNDS)
    local edits = 0
    for k, ch in ipairs(tour) do
      if k > 1 then
        T.ok(ch.cursor[1] >= 1 and ch.cursor[1] <= #src.lines, ch.id .. " starts inside the text")
      end
      T.ok(ch.par >= 2, ch.id .. ": par " .. ch.par)
      T.eq(util.count_keys(ch.solution), ch.par)
      if ch.kind == "move" then
        T.ok(solver.verify(ch), ch.id .. ": " .. ch.solution .. " misses")
      else
        edits = edits + 1
        T.ok(solver.verify_edit(ch), ch.id .. ": " .. ch.solution .. " doesn't make the target")
        T.ok(not ch.goal:find("^Rename local ") and not ch.goal:find("^Rename function "), ch.goal)
      end
    end
    T.ok(edits >= 2, "a tour of code has edits in it")
  end)

  T.it("chains moves: each starts where the last one landed", function()
    local lines = vim.fn.readfile(T.root .. "/README.md", "", 40)
    local src = assert(source_of(lines))
    local tour = here.tour(src, util.rng(9))
    for k = 2, #tour do
      if tour[k - 1].kind == "move" then
        T.eq(tour[k].cursor, tour[k - 1].target)
      end
    end
  end)

  T.it("expands tabs so columns match what you see", function()
    local src = assert(source_of({ "\tif x then", "\t\treturn one, two, three", "\tend", "word word word word" }, 4))
    T.eq(src.lines[2], "        return one, two, three")
  end)
end)

T.describe("replay", function()
  local replay = require("wov.teach.replay")
  local explain = require("wov.teach.explain")

  T.it("feeds commands whole, typed text key by key", function()
    local feed = replay.schedule(explain.parse('ci"ab<Esc>3dw'))
    T.eq(
      vim.tbl_map(function(f)
        return f.keys
      end, feed),
      { 'ci"', "a", "b", "<Esc>", "3dw" }
    )
    T.eq(
      vim.tbl_map(function(f)
        return f.last
      end, feed),
      { false, false, false, true, true }
    )
  end)

  T.it("feeds :s///c answers with the Enter that asks them", function()
    local feed = replay.schedule(explain.parse(":s/a/b/c<CR>yn"))
    local last = feed[#feed]
    T.eq(last.keys, "<CR>yn")
    T.eq(last.last, true)
  end)

  -- Every par run, fed in the replay's groups, must still finish its
  -- challenge: a group boundary inside a pending command would break it.
  T.it("plays every challenge to the end in its feeding groups", function()
    local runner = require("wov.game.runner")
    local failed = {}
    for _, id in ipairs(content.order) do
      local zone = assert(content.get(id))
      local list = {}
      for _, q in ipairs(zone.quests) do
        vim.list_extend(list, q.challenges)
      end
      for _, ch in ipairs(list) do
        T.reset_windows()
        local game = runner.new(ch, {})
        game:mount(vim.api.nvim_get_current_win())
        local steps = explain.group(explain.parse(ch.solution))
        local groups = {}
        for _, f in ipairs(replay.schedule(steps)) do
          -- A timer types a command line or insert-mode text key by key;
          -- a synchronous feedkeys can't stop halfway through either (it
          -- ends the command line, and waits for input in insert mode), so
          -- the test joins those. Nothing is pending there: the boundaries
          -- that matter, between commands, stay.
          local prev = groups[#groups]
          local ps = prev and steps[prev.step]
          local typing = ps and (ps.kind == "ex" or ps.kind == "search" or ps.cmd_n)
          if prev and typing and not prev.last then
            prev.keys = prev.keys .. f.keys
            prev.step, prev.last = f.step, f.last
          else
            groups[#groups + 1] = { keys = f.keys, step = f.step, last = f.last }
          end
        end
        local ok = true
        for _, g in ipairs(groups) do
          ok = pcall(vim.api.nvim_feedkeys, util.termcodes(g.keys), "ntx!", false) and ok
          game:check()
        end
        if vim.api.nvim_get_mode().mode ~= "n" then
          vim.api.nvim_feedkeys(util.termcodes("<Esc>"), "nx", false)
          ok = false
        end
        if not (ok and game:check()) then
          failed[#failed + 1] = ch.id .. " " .. util.join(ch.solution)
        end
        game:destroy()
      end
    end
    T.eq(failed, {})
  end)

  T.it("narrates: done steps ticked, the current one lit key by key", function()
    local ch = assert(content.get("insertia")).quests[1].challenges[4]
    T.reset_windows()
    vim.o.columns, vim.o.lines = 120, 40
    local r = replay.play(vim.api.nvim_get_current_win(), ch, {}, function() end)
    r:stop(false) -- no timers in this test: set the progress by hand
    r.at = 3
    T.snapshot("replay_narrator", r:lines())
    r.at = #r.feed
    T.snapshot("replay_done", r:lines())
    r.game:destroy()
  end)
end)
