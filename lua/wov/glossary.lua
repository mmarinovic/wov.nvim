-- What each key does, in a few words. The quest panel lists the zone's keys
-- with these next to them, so you never have to remember what `T` was.

local M = {}

M.keys = {
  -- Homerow Forest
  h = "left",
  j = "down",
  k = "up",
  l = "right",
  -- Wordwood
  w = "next word start",
  b = "back a word",
  e = "end of word",
  ge = "end of previous word",
  W = "next WORD (by spaces)",
  B = "back a WORD",
  E = "end of WORD",
  ["3w"] = "3 words (any count)",
  -- Findfar Cliffs
  ["0"] = "very start of line",
  ["^"] = "first non-blank of line",
  ["$"] = "end of line",
  f = "find char →, land on it",
  F = "find char ←, land on it",
  t = "till char →, 1 short",
  T = "till char ←, 1 short",
  [";"] = "repeat last f/t",
  [","] = "repeat f/t, other way",
  -- Insertia
  i = "insert before cursor",
  a = "insert after cursor",
  I = "insert at line start",
  A = "insert at line end",
  o = "new line below",
  O = "new line above",
  ["<Esc>"] = "back to normal mode",
  ["<C-w>"] = "insert: del word back",
  ["<C-u>"] = "insert: del to start",
  -- Typo Marshes
  x = "delete char",
  r = "replace one char",
  dw = "delete word",
  dd = "delete line",
  D = "delete to line end",
  cw = "change word",
  cc = "change whole line",
  C = "change to line end",
  u = "undo",
  ["<C-r>"] = "redo",
  -- Bracket Caverns
  ciw = "change inside word",
  ['ci"'] = 'change inside "quotes"',
  ["ci("] = "change inside (parens)",
  ["ci{"] = "change inside {braces}",
  ["ci["] = "change inside [ ]",
  dap = "delete a paragraph",
  ["da("] = "delete (parens) too",
  ['yi"'] = 'copy inside "quotes"',
  ["vi{"] = "select inside {braces}",
  p = "paste after",
  -- Mirror Market
  yy = "copy line",
  yiw = "copy word",
  P = "paste before",
  v = "select chars",
  V = "select lines",
  viwP = "replace word with copy",
  -- Leaping Peaks
  gg = "first line",
  G = "last line",
  ["42G"] = "go to line 42",
  ["5j"] = "5 lines down",
  ["{"] = "previous blank line",
  ["}"] = "next blank line",
  ["%"] = "matching bracket",
  H = "top of screen",
  M = "middle of screen",
  L = "bottom of screen",
  ["^d"] = "half page down (Ctrl-d)",
  ["^u"] = "half page up (Ctrl-u)",
  -- Searchlight Harbor
  ["/"] = "search forward",
  ["?"] = "search backward",
  n = "next match",
  N = "previous match",
  ["*"] = "next same word",
  ["#"] = "previous same word",
  [":s"] = "substitute on this line",
  [":%s///g"] = "substitute whole file",
  gc = "toggle comment",
  -- Dot Foundry
  ["."] = "repeat last change",
  ["3dw"] = "delete 3 words",
  d3w = "delete 3 words",
  ["2cc"] = "change 2 lines",
  ["n."] = "next match, repeat",
  -- Macro Citadel
  qa = "record macro into a",
  q = "stop recording",
  ["@a"] = "play macro a",
  ["@@"] = "play last macro again",
  ["5@a"] = "play macro a 5 times",
  ["<C-v>I"] = "block select, insert",
  ["$A"] = "append at line ends",
  [">"] = "indent",
  ["<"] = "outdent",
}

--- Short description of `key`, or nil.
---@param key string
---@return string?
function M.describe(key)
  return M.keys[key]
end

--- Split a zone's skills string ("0 ^ $  f F t T  ; ,") into keys, once each.
---@param skills string
---@return string[]
function M.split(skills)
  local out, seen = {}, {}
  for key in (skills or ""):gmatch("%S+") do
    if not seen[key] then
      seen[key] = true
      out[#out + 1] = key
    end
  end
  return out
end

return M
