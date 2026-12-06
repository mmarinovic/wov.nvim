-- Read Vim keys the way a teacher would: "3dw" is "delete 3 words",
-- "ci(x<Esc>" is "change inside ( ) → "x"". Parses Vim's command grammar
-- (count, register, operator, motion, text object, visual mode, insert text,
-- search, :s, macros) into steps. Pure: no buffer is touched.

local util = require("wov.util")

local M = {}

---@class wov.Step
---@field keys string the keys of this step, in key notation
---@field n integer how many keys
---@field text string what it does, in plain words
---@field kind "move"|"edit"|"copy"|"insert"|"visual"|"search"|"ex"|"macro"|"undo"|"view"|"noop"|"unknown"
---@field head string the command without counts or arguments: "dw", "f", "ciw", ":s"
---@field count? integer
---@field typed? string text typed in insert mode, for display
---@field what? string the text without what was typed: "change word"
---@field cmd_n? integer keys of the command itself, before the typed text

---Quote a typed character for prose.
local function q(c)
  if c == nil then
    return "…"
  end
  local names = { ["<Space>"] = "space", ["<Tab>"] = "tab", ["<CR>"] = "a line break" }
  return names[c] or ('"' .. c .. '"')
end

--- "3th" → "3rd".
local function ordinals(s)
  return (
    s:gsub("(%d+)th", function(d)
      local n = tonumber(d)
      local last, tens = n % 10, n % 100
      local suffix = (tens >= 11 and tens <= 13) and "th" or ({ "st", "nd", "rd" })[last] or "th"
      return d .. suffix
    end)
  )
end

--- Pick the singular or counted form; counted forms take the count via %d.
local function form(one, many, n)
  if n and n > 1 then
    return ordinals(many and many:format(n) or (one .. " ×" .. n))
  end
  return one
end

-- Motions. move: what pressing it alone does. obj: what it covers after an
-- operator ("delete" + obj). Second strings are the counted forms.
-- arg = "char" | "mark" when the motion reads one more key.
local MOTIONS = {
  h = { "left", "%d left", "the char before", "%d chars before" },
  l = { "right", "%d right", "this char", "%d chars" },
  j = { "down", "down %d lines", "this line and the next", "this line and %d below" },
  k = { "up", "up %d lines", "this line and the one above", "this line and %d above" },
  ["<Left>"] = { "left (arrow)", "%d left (arrow)", "the char before", "%d chars before" },
  ["<Right>"] = { "right (arrow)", "%d right (arrow)", "this char", "%d chars" },
  ["<Down>"] = { "down (arrow)", "down %d lines (arrow)", "this line and the next", "this line and %d below" },
  ["<Up>"] = { "up (arrow)", "up %d lines (arrow)", "this line and the one above", "this line and %d above" },
  ["<Space>"] = { "right", "%d right", "this char", "%d chars" },
  ["<BS>"] = { "left", "%d left", "the char before", "%d chars before" },
  ["<CR>"] = { "start of next line", "start of the line %d down", "this line and the next", "this line and %d below" },
  ["+"] = { "start of next line", "start of the line %d down", "this line and the next", "this line and %d below" },
  ["-"] = { "start of line above", "start of the line %d up", "this line and the one above", "this line and %d above" },
  w = { "next word", "%d words forward", "word", "%d words" },
  W = { "next WORD", "%d WORDs forward", "WORD", "%d WORDs" },
  b = { "back a word", "back %d words", "the word before", "%d words before" },
  B = { "back a WORD", "back %d WORDs", "the WORD before", "%d WORDs before" },
  e = { "end of word", "end of the %dth word", "to the end of the word", "to the end of %d words" },
  E = { "end of WORD", "end of the %dth WORD", "to the end of the WORD", "to the end of %d WORDs" },
  ge = { "end of previous word", "back %d word ends", "back to the previous word end", "back %d word ends" },
  gE = { "end of previous WORD", "back %d WORD ends", "back to the previous WORD end", "back %d WORD ends" },
  ["0"] = { "line start", nil, "to the line start" },
  ["<Home>"] = { "line start", nil, "to the line start" },
  ["^"] = { "first non-blank", nil, "to the first non-blank" },
  ["$"] = { "line end", "end of the line %d down", "to the line end", "to the end of %d lines" },
  ["<End>"] = { "line end", nil, "to the line end" },
  g_ = { "last non-blank", nil, "to the last non-blank" },
  gg = { "first line", "line %d", "to the first line", "to line %d" },
  G = { "last line", "line %d", "to the last line", "to line %d" },
  ["}"] = { "next paragraph", "%d paragraphs down", "to the paragraph end", "to the end of %d paragraphs" },
  ["{"] = { "previous paragraph", "%d paragraphs up", "to the paragraph start", "back %d paragraphs" },
  [")"] = { "next sentence", "%d sentences on", "to the next sentence", "%d sentences" },
  ["("] = { "sentence start", "back %d sentences", "back to the sentence start", "back %d sentences" },
  ["%"] = { "matching bracket", "%d%% through the file", "to the matching bracket", "to %d%% of the file" },
  H = { "top of screen", nil, "to the top of the screen" },
  M = { "middle of screen", nil, "to the middle of the screen" },
  L = { "bottom of screen", nil, "to the bottom of the screen" },
  n = { "next match", "%d matches on", "to the next match", "to the %dth match" },
  N = { "previous match", "%d matches back", "back to the previous match", "back %d matches" },
  ["*"] = { "next match of this word", nil, "to the next match of this word" },
  ["#"] = { "previous match of this word", nil, "back to the previous match of this word" },
  [";"] = { "repeat last f/t", "repeat last f/t %d times", "to the f/t repeat", "%d f/t repeats on" },
  [","] = { "repeat f/t the other way", nil, "back to the f/t repeat" },
  gj = { "down a screen line", "down %d screen lines", "a screen line down" },
  gk = { "up a screen line", "up %d screen lines", "a screen line up" },
  ["<C-o>"] = { "jump back", "jump back %d", "" },
  ["<C-i>"] = { "jump forward", "jump forward %d", "" },
  ["<C-d>"] = { "half a page down", nil, "half a page down" },
  ["<C-u>"] = { "half a page up", nil, "half a page up" },
  ["<C-f>"] = { "a page down", "%d pages down", "a page down" },
  ["<C-b>"] = { "a page up", "%d pages up", "a page up" },
  f = { "to the next %s", "to the %dth %s", "up to and including %s", "up to and including the %dth %s", arg = "char" },
  F = { "back to %s", "back to the %dth %s", "back to %s", "back to the %dth %s", arg = "char" },
  t = { "just before the next %s", "just before the %dth %s", "up to %s", "up to the %dth %s", arg = "char" },
  T = { "just after the previous %s", nil, "back to just after %s", nil, arg = "char" },
  ["`"] = { "to mark %s", nil, "to mark %s", nil, arg = "mark" },
  ["'"] = { "to the line of mark %s", nil, "to the line of mark %s", nil, arg = "mark" },
}

local function motion_text(spec, n, arg, as_obj)
  local one, many = spec[as_obj and 3 or 1], spec[as_obj and 4 or 2]
  if spec.arg then
    local a = spec.arg == "char" and q(arg) or (arg or "…")
    if n and n > 1 and many then
      return ordinals(many:format(n, a))
    end
    return one:format(a) .. ((n and n > 1) and (" ×" .. n) or "")
  end
  return form(one, many, n)
end

-- Text objects, after i or a. [1] inner, [2] around.
local OBJECTS = {
  w = { "the word", "the word and a space" },
  W = { "the WORD", "the WORD and a space" },
  s = { "the sentence", "the sentence and a space" },
  p = { "the paragraph", "the paragraph and a blank line" },
  ["("] = { "inside ( )", "( ) and all inside" },
  b = { "inside ( )", "( ) and all inside" },
  ["{"] = { "inside { }", "{ } and all inside" },
  B = { "inside { }", "{ } and all inside" },
  ["["] = { "inside [ ]", "[ ] and all inside" },
  ["<"] = { "inside < >", "< > and all inside" },
  ['"'] = { 'inside "quotes"', '"quotes" and all inside' },
  ["'"] = { "inside 'quotes'", "'quotes' and all inside" },
  ["`"] = { "inside `backticks`", "`backticks` and all inside" },
  t = { "inside the tag", "the whole tag" },
}
OBJECTS[")"] = OBJECTS["("]
OBJECTS["}"] = OBJECTS["{"]
OBJECTS["]"] = OBJECTS["["]
OBJECTS[">"] = OBJECTS["<"]

-- Short names for the glossary-style key column: "inside word" reads better
-- than "the word" when it stands alone.
local function object_text(ia, o, n)
  local spec = OBJECTS[o]
  if not spec then
    return nil
  end
  local s = spec[ia == "i" and 1 or 2]
  if n and n > 1 then
    if o == "w" or o == "W" or o == "s" or o == "p" then
      return s:gsub("^the (%a+)", "%%d %1s"):format(n)
    end
    return s .. " (" .. n .. " levels out)"
  end
  return s
end

local OPERATORS = {
  d = "delete",
  c = "change",
  y = "copy",
  [">"] = "indent",
  ["<"] = "unindent",
  ["="] = "re-indent",
  ["g~"] = "toggle case of",
  gu = "lowercase",
  gU = "uppercase",
  gq = "reflow",
  gw = "reflow",
  ["!"] = "filter",
  zf = "fold",
}

-- Insert-mode entries.
local INSERTS = {
  i = "insert before cursor",
  a = "append after cursor",
  I = "insert at line start",
  A = "append at line end",
  o = "new line below",
  O = "new line above",
  s = "replace char",
  S = "replace the line",
  C = "change to line end",
  gi = "insert where you last left off",
  gI = "insert at column 0",
  R = "overwrite",
}

-- One-key commands. [1] plain, [2] counted (%d), kind.
local SIMPLE = {
  x = { "delete char", "delete %d chars", "edit" },
  ["<Del>"] = { "delete char", "delete %d chars", "edit" },
  X = { "delete char before", "delete %d chars before", "edit" },
  D = { "delete to line end", "delete to the end of %d lines", "edit" },
  Y = { "copy to line end", nil, "copy" },
  p = { "paste after", "paste %d times", "edit" },
  P = { "paste before", "paste %d times before", "edit" },
  gp = { "paste after, cursor after it", nil, "edit" },
  gP = { "paste before, cursor after it", nil, "edit" },
  u = { "undo", "undo %d changes", "undo" },
  U = { "undo the whole line", nil, "undo" },
  ["<C-r>"] = { "redo", "redo %d changes", "undo" },
  ["."] = { "repeat last change", "repeat last change (count %d)", "edit" },
  J = { "join with next line", "join %d lines", "edit" },
  gJ = { "join, no space", "join %d lines, no spaces", "edit" },
  ["~"] = { "toggle case", "toggle case of %d chars", "edit" },
  ["<C-a>"] = { "add 1 to the number", "add %d to the number", "edit" },
  ["<C-x>"] = { "subtract 1 from the number", "subtract %d from the number", "edit" },
  ["&"] = { "repeat :s on this line", nil, "edit" },
  ["g&"] = { "repeat :s on every line", nil, "edit" },
  zz = { "scroll: cursor to middle", nil, "view" },
  zt = { "scroll: cursor to top", nil, "view" },
  zb = { "scroll: cursor to bottom", nil, "view" },
  ["<C-e>"] = { "scroll down a line", "scroll down %d lines", "view" },
  ["<C-y>"] = { "scroll up a line", "scroll up %d lines", "view" },
  gv = { "reselect the last selection", nil, "visual" },
  ["g;"] = { "back to the last change", nil, "move" },
  ["g,"] = { "forward in the change list", nil, "move" },
  ZZ = { "save and quit", nil, "ex" },
  ZQ = { "quit without saving", nil, "ex" },
  ["@@"] = { "replay the last macro", "replay the last macro %d times", "macro" },
  ["@:"] = { "repeat the last : command", nil, "ex" },
}

local VISUAL = { v = "select characters", V = "select lines", ["<C-v>"] = "select a block" }

-- What an operator does to a selection.
local VISUAL_OPS = {
  d = "delete the selection",
  x = "delete the selection",
  c = "change the selection",
  s = "change the selection",
  y = "copy the selection",
  [">"] = "indent the selection",
  ["<"] = "unindent the selection",
  ["="] = "re-indent the selection",
  ["~"] = "toggle case of the selection",
  u = "lowercase the selection",
  U = "uppercase the selection",
  ["g~"] = "toggle case of the selection",
  gu = "lowercase the selection",
  gU = "uppercase the selection",
  gq = "reflow the selection",
  J = "join the selected lines",
  gJ = "join the selected lines, no spaces",
  p = "paste over the selection",
  P = "paste over the selection",
  D = "delete the selected lines",
  X = "delete the selected lines",
  Y = "copy the selected lines",
  C = "change the selected lines",
  S = "change the selected lines",
  R = "change the selected lines",
  I = "insert before the selection",
  A = "append after the selection",
  ["<C-a>"] = "add 1 to each number",
  ["<C-x>"] = "subtract 1 from each number",
  ["g<C-a>"] = "count up through the numbers",
}
local VISUAL_INSERT = { c = true, s = true, C = true, S = true, R = true, I = true, A = true }

local PREFIX = { g = true, z = true, Z = true, ["["] = true, ["]"] = true }

local ENDS_INSERT = { ["<Esc>"] = true, ["<C-c>"] = true, ["<C-[>"] = true }

local PRETTY = {
  ["<Esc>"] = "⎋",
  ["<CR>"] = "⏎",
  ["<BS>"] = "⌫",
  ["<Space>"] = "␣",
  ["<Tab>"] = "⇥",
  ["<Del>"] = "⌦",
  ["<Left>"] = "←",
  ["<Right>"] = "→",
  ["<Up>"] = "↑",
  ["<Down>"] = "↓",
}

--- One key as it should look on screen: "<Esc>" → "⎋", "<C-w>" → "⌃w".
---@param tok string
---@return string
function M.pretty_key(tok)
  if PRETTY[tok] then
    return PRETTY[tok]
  end
  local ctrl = tok:match("^<C%-(.)>$")
  if ctrl then
    return "⌃" .. ctrl:lower()
  end
  return tok
end

--- A key sequence as it should look on screen.
---@param keys string|string[]
---@return string
function M.pretty(keys)
  local out = {}
  local toks = type(keys) == "table" and keys or util.tokenize(keys --[[@as string]])
  for _, tok in ipairs(toks) do
    out[#out + 1] = M.pretty_key(tok)
  end
  return table.concat(out)
end

--- What a register prefix adds to a description.
local function register_note(reg, pasting)
  if not reg then
    return ""
  end
  if reg == "_" then
    return " (without saving it)"
  end
  if reg == "+" or reg == "*" then
    return pasting and " from the clipboard" or " (to the clipboard)"
  end
  return pasting and (" from register " .. reg) or (" (into register " .. reg .. ")")
end

-- Ex commands, described.
local function ex_text(cmd)
  local range, rest = cmd:match("^([%%%.%$,'<>%d%+%-]*)(.*)$")
  local where = ({ ["%"] = " in the whole file", [""] = " on this line", ["'<,'>"] = " in the selection" })[range]
    or (" on lines " .. range)
  local name, delim = rest:match("^(s%a*)([^%w%s])")
  if name and ("substitute"):sub(1, #name) == name then
    local parts = vim.split(rest:sub(#name + 2), delim, { plain = true })
    local pat, rep, flags = parts[1] or "", parts[2] or "", parts[3] or ""
    local what = pat == "" and "the last search" or q(pat)
    local every = flags:find("g") and "every " or ""
    local text = "replace " .. every .. what .. " with " .. q(rep) .. where
    if flags:find("c") then
      text = text .. ", asking each time"
    end
    return text, ":s", flags:find("c") ~= nil
  end
  local bang, gpat, gcmd = rest:match("^g%a*(!?)/(.-)/(.*)$")
  if not gpat then
    gpat, gcmd = rest:match("^v%a*/(.-)/(.*)$")
    bang = gpat and "!" or nil
  end
  if gpat then
    local which = (bang == "!" and "not matching " or "matching ") .. q(gpat)
    if gcmd == "d" then
      return "delete every line " .. which, ":g"
    end
    return "on every line " .. which .. ", run :" .. gcmd, ":g"
  end
  local keys = rest:match("^norm%a*!?%s+(.*)$")
  if keys then
    return "type " .. q(keys) .. " on each line" .. (range == "" and "" or where), ":norm"
  end
  if rest:match("^%d+$") then
    return "go to line " .. rest, ":N"
  end
  if range ~= "" and rest == "" then
    return "go to line " .. range, ":N"
  end
  local simple = {
    d = "delete lines",
    w = "save",
    q = "quit",
    wq = "save and quit",
    x = "save and quit",
    sort = "sort lines",
    noh = "clear search highlight",
    nohlsearch = "clear search highlight",
    u = "undo",
    undo = "undo",
    j = "join lines",
    y = "copy lines",
  }
  if simple[rest] then
    return simple[rest] .. (range == "" and "" or where), ":" .. rest
  end
  local m_to = rest:match("^m%s*(.+)$")
  if m_to then
    return "move lines to after line " .. m_to, ":m"
  end
  local t_to = rest:match("^t%s*(.+)$") or rest:match("^co%s*(.+)$")
  if t_to then
    return "copy lines to after line " .. t_to, ":t"
  end
  return "run :" .. cmd, ":" .. (rest:match("^%a+") or "")
end

local ANSWERS = { y = "yes", n = "skip", a = "all", q = "stop", l = "last", ["<C-e>"] = "scroll", ["<C-y>"] = "scroll" }

--- Parse keys into steps.
---@param keys string|string[] key notation, or segments of it
---@return wov.Step[]
function M.parse(keys)
  local t = util.tokenize(util.join(keys))
  local i = 1
  local steps = {}
  local recording = false

  local function peek(o)
    return t[i + (o or 0)]
  end
  local function take()
    local k = t[i]
    if k then
      i = i + 1
    end
    return k
  end
  local function count()
    local s = ""
    while t[i] and t[i]:match("^%d$") and (s ~= "" or t[i] ~= "0") do
      s = s .. take()
    end
    return s ~= "" and tonumber(s) or nil
  end
  local function mul(a, b)
    if a and b then
      return a * b
    end
    return a or b
  end
  --- Read keys up to <CR> (a search or : command). Returns the text and
  --- whether it was cancelled.
  local function until_cr()
    local parts = {}
    while t[i] and t[i] ~= "<CR>" and not ENDS_INSERT[t[i]] do
      local k = take()
      parts[#parts + 1] = k == "<Space>" and " " or (#k == 1 and k or M.pretty_key(k))
    end
    local ended = take()
    return table.concat(parts), ended ~= "<CR>"
  end
  --- Text typed in insert mode, up to and including <Esc>.
  local function typed()
    local parts = {}
    while t[i] and not ENDS_INSERT[t[i]] do
      local k = take()
      parts[#parts + 1] = k == "<Space>" and " " or (#k == 1 and k or M.pretty_key(k))
    end
    take()
    return table.concat(parts)
  end

  local function search(dir, n)
    local pat, cancelled = until_cr()
    if cancelled then
      return { kind = "noop", text = "cancelled the search", head = dir }
    end
    local back = dir == "?"
    local text = pat == "" and (back and "repeat the search backwards" or "repeat the last search")
      or ((back and "search back for " or "search for ") .. q(pat))
    if n and n > 1 then
      text = text .. ", " .. ordinals(n .. "th") .. " match"
    end
    return { kind = "search", text = text, head = dir, pattern = pat }
  end

  local function ex(range_prefix)
    local cmd, cancelled = until_cr()
    if cancelled then
      return { kind = "noop", text = "cancelled the command", head = ":" }
    end
    cmd = (range_prefix or "") .. cmd
    local text, head, confirm = ex_text(cmd)
    return { kind = "ex", text = text, head = head, confirm = confirm }
  end

  --- After :s///c: the y/n/a/q/l answers, as one step.
  local function answers()
    local start, said = i, {}
    while t[i] and ANSWERS[t[i]] do
      local k = take()
      said[#said + 1] = ANSWERS[k]
      if k == "a" or k == "q" or k == "l" then
        break
      end
    end
    if i > start then
      steps[#steps + 1] = {
        keys = table.concat(t, "", start, i - 1),
        n = i - start,
        kind = "ex",
        head = "answer",
        text = "answer: " .. table.concat(said, ", "),
      }
    end
  end

  local function operator(op, n, reg)
    local verb = OPERATORS[op]
    n = mul(n, count())
    local k = take()
    local step = { kind = op == "y" and "copy" or "edit", insert = op == "c" }
    if not k then
      step.text, step.head = verb .. " …", op
      return step
    end
    -- Doubled: dd, cc, >>, g~~, guu, gUU, gugu.
    if k == op or (#op == 2 and k == op:sub(2)) or (#op == 2 and k == "g" and peek() == op:sub(2)) then
      if k == "g" then
        take()
      end
      step.head = op .. op:sub(-1)
      step.text = verb .. " " .. form("the line", "%d lines", n) .. register_note(reg)
      step.count = n
      return step
    end
    if (k == "i" or k == "a") and peek() and OBJECTS[peek()] then
      local o = take()
      step.head = op .. k .. o
      step.text = verb .. " " .. object_text(k, o, n) .. register_note(reg)
      return step
    end
    if k == "g" and (peek() == "n" or peek() == "N") then
      take()
      step.head = op .. "gn"
      step.text = verb .. " the " .. (n and n > 1 and (n .. "th ") or "") .. "next match" .. register_note(reg)
      return step
    end
    if k == "/" or k == "?" then
      local pat = until_cr()
      step.head = op .. k
      step.text = verb .. (k == "/" and " up to " or " back to ") .. q(pat) .. register_note(reg)
      return step
    end
    if PREFIX[k] and peek() and MOTIONS[k .. peek()] then
      k = k .. take()
    end
    local spec = MOTIONS[k]
    if not spec then
      step.kind, step.head = "unknown", op .. k
      step.text = verb .. " (" .. M.pretty_key(k) .. "?)"
      return step
    end
    local arg = spec.arg and take() or nil
    step.head = op .. k
    -- "change word" reads better than "change to the next word start".
    local obj = motion_text(spec, n, arg, true)
    if op == "c" and (k == "w" or k == "W") then
      obj = form(k == "w" and "word" or "WORD", k == "w" and "%d words" or "%d WORDs", n)
    end
    step.text = verb .. " " .. obj .. register_note(reg)
    step.count = n
    return step
  end

  --- One normal-mode command. Sets step.insert or step.visual when the mode
  --- changes.
  local function normal()
    local n = count()
    local reg
    if peek() == '"' and peek(1) then
      take()
      reg = take()
      n = mul(n, count())
    end
    local k = take()
    if not k then
      return { kind = "unknown", text = "count " .. tostring(n), head = "" }
    end
    if (PREFIX[k] or k == "@") and peek() then
      local two = k .. peek()
      if MOTIONS[two] or OPERATORS[two] or INSERTS[two] or SIMPLE[two] then
        k = k .. take()
      end
    end
    if OPERATORS[k] then
      return operator(k, n, reg)
    end
    if k == "q" and recording then
      recording = false
      return { kind = "macro", text = "stop recording", head = "q" }
    end
    if k == "q" and peek() then
      local r = take()
      if r == ":" or r == "/" or r == "?" then
        return { kind = "unknown", text = "open the command history window", head = "q" .. r }
      end
      recording = true
      return { kind = "macro", text = "record a macro into " .. r, head = "q" }
    end
    if k == "@" and peek() then
      local r = take()
      return { kind = "macro", text = "play macro " .. r .. form("", " %d times", n), head = "@", count = n }
    end
    local spec = MOTIONS[k]
    if spec then
      local arg = spec.arg and take() or nil
      return { kind = "move", text = motion_text(spec, n, arg, false), head = k, count = n }
    end
    if k == "/" or k == "?" then
      return search(k, n)
    end
    if k == ":" then
      return ex(n and (n == 1 and "." or (".,.+" .. (n - 1))) or nil)
    end
    if INSERTS[k] then
      local text = INSERTS[k]
      if k == "s" and n and n > 1 then
        text = "replace " .. n .. " chars"
      elseif (k == "o" or k == "O" or k == "i" or k == "a") and n and n > 1 then
        text = text .. " (×" .. n .. ")"
      end
      return { kind = "insert", text = text, head = k, insert = true, count = n }
    end
    if VISUAL[k] then
      return { kind = "visual", text = VISUAL[k], head = k, visual = k }
    end
    if k == "r" then
      local c = take()
      local what = c == "<CR>" and "split the line here"
        or ("replace " .. form("char", "%d chars", n) .. " with " .. q(c))
      return { kind = "edit", text = what, head = "r", count = n }
    end
    if k == "m" then
      return { kind = "view", text = "set mark " .. (take() or "…"), head = "m" }
    end
    if k == "<Esc>" then
      return { kind = "noop", text = "nothing to cancel: already in normal mode", head = "<Esc>" }
    end
    local simple = SIMPLE[k]
    if simple then
      local text = form(simple[1], simple[2], n)
      if k == "p" or k == "P" or k == "gp" or k == "gP" then
        text = text .. register_note(reg, true)
      end
      return { kind = simple[3], text = text, head = k, count = n }
    end
    return { kind = "unknown", text = "", head = k }
  end

  local function push(start, step)
    step.keys = table.concat(t, "", start, i - 1)
    step.n = i - start
    steps[#steps + 1] = step
    return step
  end

  --- Glue the text typed after an insert-entering step onto it.
  local function then_type(step)
    step.cmd_n = step.n
    local before = i
    local s = typed()
    step.keys = step.keys .. table.concat(t, "", before, i - 1)
    step.n = step.n + (i - before)
    step.typed = s
    step.what = step.text
    if s ~= "" then
      step.text = step.text .. " → " .. q(s)
    end
  end

  local function visual(mode)
    while i <= #t do
      local start = i
      local n = count()
      local k = take()
      if PREFIX[k] and peek() then
        local two = k .. peek()
        if MOTIONS[two] or VISUAL_OPS[two] then
          k = k .. take()
        end
      end
      if k == "<Esc>" or k == mode then
        push(start, { kind = "visual", text = "stop selecting", head = k })
        return
      end
      if VISUAL[k] then
        mode = k
        push(start, { kind = "visual", text = "switch to: " .. VISUAL[k], head = k })
      elseif (k == "i" or k == "a") and peek() and OBJECTS[peek()] then
        local o = take()
        push(start, { kind = "visual", text = "select " .. object_text(k, o, n), head = k .. o })
      elseif k == "o" or k == "O" then
        push(start, { kind = "visual", text = "jump to the other end", head = k })
      elseif MOTIONS[k] then
        local spec = MOTIONS[k]
        local arg = spec.arg and take() or nil
        push(start, { kind = "visual", text = "extend: " .. motion_text(spec, n, arg, false), head = k, count = n })
      elseif k == ":" then
        push(start, ex("'<,'>"))
        return
      elseif k == "r" then
        push(start, { kind = "edit", text = "replace every selected char with " .. q(take()), head = "vr" })
        return
      elseif VISUAL_OPS[k] then
        local text = VISUAL_OPS[k]
        if (k == ">" or k == "<") and n and n > 1 then
          text = text .. " " .. n .. " times"
        end
        if mode == "<C-v>" and (k == "I" or k == "A") then
          text = (k == "I" and "insert" or "append") .. " on every selected line"
        end
        local step = push(start, { kind = (k == "y" or k == "Y") and "copy" or "edit", text = text, head = "v" .. k })
        if VISUAL_INSERT[k] then
          then_type(step)
        end
        return
      else
        push(start, { kind = "unknown", text = "", head = k })
        return
      end
    end
  end

  while i <= #t do
    local start = i
    local step = push(start, normal())
    if step.insert then
      then_type(step)
    elseif step.visual then
      visual(step.visual)
    elseif step.confirm then
      answers()
    end
    step.insert, step.visual, step.confirm = nil, nil, nil
  end
  return steps
end

--- The description to show next to the keys: the keys already show what
--- was typed, so "ciwfoo⎋" reads "change the word and type".
---@param step wov.Step
---@return string
function M.short(step)
  if step.typed and step.typed ~= "" and step.what then
    return step.what .. " and type"
  end
  return step.text
end

--- Merge repeats: w W W becomes w, then "WW  next WORD ×2".
---@param steps wov.Step[]
---@return wov.Step[]
function M.group(steps)
  local out = {}
  for _, s in ipairs(steps) do
    local prev = out[#out]
    if prev and prev.base == s.keys and s.text ~= "" then
      prev.reps = prev.reps + 1
      prev.keys = prev.keys .. s.keys
      prev.n = prev.n + s.n
      prev.text = prev.base_text .. " ×" .. prev.reps
    else
      out[#out + 1] = vim.tbl_extend("force", {}, s, { base = s.keys, base_text = s.text, reps = 1 })
    end
  end
  for _, s in ipairs(out) do
    s.base, s.base_text, s.reps = nil, nil, nil
  end
  return out
end

--- Everything explained, as one line of prose.
---@param keys string|string[]
---@return string
function M.describe(keys)
  local parts = {}
  for _, s in ipairs(M.parse(keys)) do
    if s.text ~= "" then
      parts[#parts + 1] = s.text
    end
  end
  return table.concat(parts, ", then ")
end

return M
