-- Raids: long timed edits on whole files, the endgame's in-game challenge.
-- Each one strings together tasks from every zone. Par is the solution
-- below; the targets were made by playing it, and the tests replay it.

local D = require("wov.dsl")
local util = require("wov.util")

local M = {}

local INN = { "6G2fuciwfalse<Esc>", "jyypf3r4f4r6", "/find<CR>", "cwfreeRoom<Esc>", "n.", "/Sor<CR>",
  'ci"No rooms left.<Esc>', "/= f<CR>", ">>", "Gdap" }

local LIBRARY = { "3G3l<C-v>4j~", "/The p<CR>", "ddp", "/^s<CR>", ">>", "?:l<CR>", "yap}p", "flcwrenew<Esc>",
  "/wi<CR>", "iout <Esc>" }

M.list = {
  {
    name = "The Sprawling Inn",
    text = "The Sprawling Inn's booking code is a mess and the guests are queueing. Free room 2, add a room 4 with six beds, rename findRoom to freeRoom everywhere, say \"No rooms left.\" when it's full, fix the indent in checkout and throw out the debug helper.",
    objective = "Make inn.ts match the target in 4 minutes.",
    keys = { { "yyp", "" }, { "r", "" }, { "cw n .", "" }, { "ci\"", "" }, { ">>", "" }, { "dap", "" } },
    tip = "Search to get around (/find, /Sor), then one small edit at each stop.",
    challenge = D.edit({
      id = "raid.inn",
      ft = "typescript",
      time_limit = 240,
      text = [=[
▮// inn.ts - the Sprawling Inn's booking desk
type Room = { number: number; beds: number; taken: boolean };

const rooms: Room[] = [
  { number: 1, beds: 2, taken: false },
  { number: 2, beds: 1, taken: true },
  { number: 3, beds: 4, taken: false },
];

function findRoom(beds: number): Room | undefined {
  for (const room of rooms) {
    if (room.beds >= beds && !room.taken) {
      return room;
    }
  }
  return undefined;
}

function book(guest: string, beds: number): string {
  const room = findRoom(beds);
  if (!room) {
    return "Sorry, we are full.";
  }
  room.taken = true;
  return `Welcome, ${guest}! Room ${room.number}.`;
}

function checkout(number: number): void {
  const room = rooms.find((r) => r.number === number);
  if (room) {
  room.taken = false;
  }
}

// TODO: remove the debug helper below
function debugDump(): void {
  console.log(rooms);
}]=],
      want = [=[
// inn.ts - the Sprawling Inn's booking desk
type Room = { number: number; beds: number; taken: boolean };

const rooms: Room[] = [
  { number: 1, beds: 2, taken: false },
  { number: 2, beds: 1, taken: false },
  { number: 3, beds: 4, taken: false },
  { number: 4, beds: 6, taken: false },
];

function freeRoom(beds: number): Room | undefined {
  for (const room of rooms) {
    if (room.beds >= beds && !room.taken) {
      return room;
    }
  }
  return undefined;
}

function book(guest: string, beds: number): string {
  const room = freeRoom(beds);
  if (!room) {
    return "No rooms left.";
  }
  room.taken = true;
  return `Welcome, ${guest}! Room ${room.number}.`;
}

function checkout(number: number): void {
  const room = rooms.find((r) => r.number === number);
  if (room) {
    room.taken = false;
  }
}]=],
      solution = INN,
      par = util.count_keys(INN),
      hint = "/true, ciw. yyp and r for room 4. /find, cw, n . for the rename. ci\" for the message. >> and Gdap.",
    }),
  },
  {
    name = "The Tangled Library",
    text = "The Tangled Library's catalogue needs a librarian. Capitalise every title, put the river after the lanterns, fix the indent in returned, give lend a twin called renew, and say who a book is out with.",
    objective = "Make library.lua match the target in 3 minutes.",
    keys = { { "<C-v> ~", "" }, { "ddp", "" }, { ">>", "" }, { "yap } p", "" }, { "cw", "" }, { "i", "" } },
    tip = "One Ctrl-v block and a single ~ capitalises all five titles at once.",
    challenge = D.edit({
      id = "raid.library",
      ft = "lua",
      time_limit = 180,
      text = [=[
▮-- library.lua: the Tangled Library's catalogue
local books = {
  "the silent forest",
  "a map of nowhere",
  "seven small doors",
  "the patient river",
  "notes on lanterns",
}

local Library = {}
Library.__index = Library

function Library.new()
  local self = setmetatable({}, Library)
  self.loans = {}
  return self
end

function Library:lend(title, who)
  self.loans[title] = who
end

function Library:returned(title)
self.loans[title] = nil
end

function Library:report()
  for title, who in pairs(self.loans) do
    print(title .. " is with " .. who)
  end
end

return Library]=],
      want = [=[
-- library.lua: the Tangled Library's catalogue
local books = {
  "The silent forest",
  "A map of nowhere",
  "Seven small doors",
  "Notes on lanterns",
  "The patient river",
}

local Library = {}
Library.__index = Library

function Library.new()
  local self = setmetatable({}, Library)
  self.loans = {}
  return self
end

function Library:lend(title, who)
  self.loans[title] = who
end

function Library:renew(title, who)
  self.loans[title] = who
end

function Library:returned(title)
  self.loans[title] = nil
end

function Library:report()
  for title, who in pairs(self.loans) do
    print(title .. " is out with " .. who)
  end
end

return Library]=],
      solution = LIBRARY,
      par = util.count_keys(LIBRARY),
      hint = "Block ~ on the first letters, ddp, >>, yap } p and cw for renew, then insert \"out \".",
    }),
  },
}

return M
