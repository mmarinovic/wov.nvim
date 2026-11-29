-- The Arena: golf. Start text, target text, fewest keys wins. Every trick is
-- allowed. Par is our best known solution; beat it and brag.

local D = require("wov.dsl")

local M = {}

local function hole(id, name, ft, text, want, solution, hint)
  local ch = D.edit({ id = "arena." .. id, ft = ft, text = text, want = want, solution = solution, hint = hint })
  ch.par = require("wov.util").count_keys(solution)
  ch.name = name
  return ch
end

M.holes = {
  hole("swap", "Swap two words", "text", "▮the quick fox brown jumps", "the quick brown fox jumps", "wwdwwP",
    "Delete one word, hop, paste it back."),
  hole("title", "Title case", "text", "▮hello world", "Hello World", "~w~", "~ flips the case and moves on."),
  hole("semis", "Semicolons", "typescript", "▮const a = 1\nconst b = 2\nconst c = 3",
    "const a = 1;\nconst b = 2;\nconst c = 3;", "A;<Esc>j.j.", "Change once, repeat with dot."),
  hole("para", "Drop a paragraph", "text",
    "The first paragraph ▮is not needed.\nIt goes on a bit.\n\nThe second one stays.",
    "The second one stays.", "dap", "a paragraph is a text object."),
  hole("rename", "Rename", "typescript", "let ▮count = 0;\ncount += 1;\nconsole.log(count);",
    "let total = 0;\ntotal += 1;\nconsole.log(total);", "*ciwtotal<Esc>n.n.", "Star, change, then n and dot."),
  hole("quote", "Quote it", "lua", "local name = ▮bob", 'local name = "bob"', 'A"<Esc>bi"<Esc>',
    "Two small inserts beat retyping."),
  hole("join", "Join the gang", "text", "▮one\ntwo\nthree", "one two three", "3J", "J joins lines. Counts work."),
  hole("checks", "Checklist", "markdown", "- ▮milk\n- eggs\n- bread", "- [ ] milk\n- [ ] eggs\n- [ ] bread",
    "<C-v>jjI[ ] <Esc>", "Block insert writes on every line at once."),
  hole("args", "Drop the arguments", "typescript", "fetchUser(id, { cache: ▮true })", "fetchUser()", "di(",
    "Inside the parens, di( clears them, nested braces and all."),
  hole("greeting", "New greeting", "typescript", '▮greet("hello")', 'greet("goodbye")', 'ci"goodbye<Esc>',
    'ci" finds the string on the line by itself.'),
  hole("dup", "Seeing double", "typescript", "▮const x = 1;", "const x = 1;\nconst x = 1;", "yyp", "Yank the line, put it."),
  hole("flip", "Flip", "text", "▮second\nfirst", "first\nsecond", "ddp", "Delete, then put below."),
  hole("indent", "Indent the body", "lua", "function f()\n▮local a = 1\nreturn a\nend",
    "function f()\n  local a = 1\n  return a\nend", ">j", "> with a motion indents a range."),
  hole("teh", "Teh typo", "text", "T▮eh quick brown fox", "The quick brown fox", "xp", "Cut a letter, put it after the next."),
  hole("cut", "Cut it short", "text", "▮keep this, remove all of this", "keep this", "f,D", "Find, then delete to the end."),
  hole("very", "Very very", "text", "a ▮very very very long road", "a long road", "3dw", "Counts work on operators."),
  hole("shout", "Shout", "text", "▮warning: disk full", "WARNING: DISK FULL", "gUU", "gU uppercases, gUU the whole line."),
  hole("numbers", "Number the list", "markdown", "▮item\nitem\nitem", "1. item\n2. item\n3. item",
    "<C-v>jjI1. <Esc>jVjg<C-a>", "Block insert, then g Ctrl-a counts up."),
  hole("csv", "CSV to tables", "lua", "▮alice,30\nbob,25\ncarol,41",
    '{ name = "alice", age = 30 },\n{ name = "bob", age = 25 },\n{ name = "carol", age = 41 },',
    'qaI{ name = "<Esc>f,s", age = <Esc>A },<Esc>jq2@a', "Record one line, replay on the rest."),
  hole("wrap", "Wrap in a call", "typescript", "const n = ▮value;", "const n = Number(value);", "iNumber(<Esc>ea)<Esc>",
    "Insert the start, hop to the end, append."),
  hole("comments", "No comments", "lua", "▮local a = 1\n-- one\nlocal b = 2\n-- two", "local a = 1\nlocal b = 2", "jddjdd",
    "Sometimes plain is shortest."),
  hole("square", "Write: square", "typescript", "▮", "const square = (n: number) => n * n;",
    "iconst square = (n: number) => n * n;<Esc>", "Write this small function. Typing counts too."),
  hole("lgreet", "Write: greet", "lua", "▮", 'local function greet(name)\n  return "Hi, " .. name\nend',
    'ilocal function greet(name)<CR>  return "Hi, " .. name<CR><C-d>end<Esc>', "Ctrl-d removes one indent level in insert mode."),
}

return M
