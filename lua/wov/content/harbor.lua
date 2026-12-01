-- Zone 9: Searchlight Harbor. / ? n N * #, :s/old/new/, :%s/old/new/g and
-- :%s/old/new/gc.
--
-- Move pars come from the solver with search "composites" added to the
-- motions: /pat<CR>, ?pat<CR> (with up to four n) for every short substring
-- that starts at the target or at a word start on the target line, and * #
-- with n. A lone n or N in a later segment of a multi-target challenge is
-- one key, which no other motion can beat.
--
-- Edit pars count every key of the command line, <CR> included, and every
-- y/n answer. They are the minimum over: the shortest literal pattern, the
-- "* then :%s//new/" trick (an empty pattern reuses the last search), and
-- plain edits with cw.

local D = require("wov.dsl")
local gen = require("wov.gen")
local prose = require("wov.content.prose")
local util = require("wov.util")

-- On the Lamp Row, the Twin Beacons and in the Fog Bank (quests 1, 2 and 4)
-- line jumps and counts are switched off, so the beam is the way to travel.
-- The Lamp Row also keeps * and # for later.
local NO_JUMPS = {
  "j", "k", "G", "gg", "H", "M", "L", "{", "}", "%", "+", "-", "_", "(", ")", "|",
  "<C-d>", "<C-u>", "<C-e>", "<C-y>", "1", "2", "3", "4", "5", "6", "7", "8", "9",
}
local NO_JUMPS_NO_STAR = vim.list_extend({ "*", "#" }, NO_JUMPS)

local function m(id, ft, text, solution, par, hint)
  local forbid
  if id:find("%.q1%.") then
    forbid = NO_JUMPS_NO_STAR
  elseif id:find("%.q[24]%.") then
    forbid = NO_JUMPS
  end
  return D.move({ id = id, ft = ft, text = text, solution = solution, par = par, hint = hint, forbid = forbid })
end

local function e(id, ft, text, want, solution, par, hint)
  return D.edit({ id = id, ft = ft, text = text, want = want, solution = solution, par = par, hint = hint })
end

local OLD = {
  "h", "j", "k", "l", "w", "b", "e", "W", "B", "E", "ge", "0", "^", "$",
  "gg", "G", "{", "}", "%", "H", "M", "L",
}

local function with(list, extra)
  return vim.list_extend(vim.deepcopy(list), extra)
end

local zone = {
  id = "harbor",
  name = "Searchlight Harbor",
  tagline = "Point the light, find the ship. Then rename every ship at once.",
  story = "Searchlight Harbor never sleeps. Ships arrive with the wrong names, ledgers fill with typos, and the lighthouse keeper finds everything with one sweep of the beam.",
  learn = "Search with / and ?, repeat with n and N, grab the word under the cursor with * and #, then substitute with :s and :%s, with or without confirmation.",
  skills = "/ ? n N * #  :s :%s///g gc",
  goal = "Find the mark, or make your text match the target",
  motions = with(OLD, { "*", "#", "*n", "#n" }),
  forbid = {
    "<Left>", "<Right>", "<Up>", "<Down>", "<Home>", "<End>", "<PageUp>", "<PageDown>",
    "<C-f>", "<C-b>",
  },
  giver = {
    name = "Keeper Odalys Venn",
    portrait = {
      "    _/\\_    ",
      "   |_()_|   ",
      "   ( ◕‿◕)   ",
      "   /|~~|\\  ",
      "    |__|    ",
    },
  },
  quests = {
    {
      name = "The Lamp Row",
      talk = {
        "Evening, sailor. Up here we don't walk to things. We point the light at them.",
        "Type / and a few letters, then Enter: the cursor jumps to the next match. ? searches backwards.",
        "n repeats the search, N repeats it the other way. Every key counts, Enter too, so type just enough letters.",
        "Line jumps and counts don't work on the Lamp Row. Only the beam.",
      },
      teach = {
        keys = { { "/q<CR>", "search down" }, { "?br<CR>", "search up" }, { "n", "next match" }, { "N", "previous match" } },
        hands = "/ and ? share a key under your right pinky. Enter is a short reach to the right.",
        job = "Find each mark with a search. The fewer letters that are still unique, the better.",
      },
      challenges = {
        m("harbor.q1.01", "typescript", [[
▮import { Ship } from "./ship";

const berths = new Map<string, Ship>();

export function dock(ship: Ship, berth: string): void {
  if (berths.has(berth)) {
    throw new Error(`berth ${berth} is taken`);
  }
  berths.set(berth, ship);
}

export function harborFee(ship: Ship, nights: number): number {
  const base = ship.lengthM * 2;
  return base * nights + ◎quayTax(ship) + 3;
}

export const openAtNight = true;]], "/q<CR>", 3, "Only one word here has a q. /q and Enter."),
        m("harbor.q1.02", "text", [[
Harbor rules, posted by the harbormaster
1. No fishing from the lighthouse balcony.
2. Gulls are not to be fed, ◎bribed, or argued with.
3. Ships must dock bow first, unless the captain is very confident.
4. The fog horn is not a musical instrument.
5. Lost anchors belong to the sea, not to you.
6. Crates left on the pier after dark belong to the cat.
7. Every sailor signs the ledger on arrival and on departure.
8. Shouting "land ho" at the market is frowned upon.
9. The night watch carries a lantern, a whistle, and a sandwich.
1▮0. Complaints go in the blue box, which is emptied every winter.]], "?br<CR>", 4, "? searches upwards. Two letters are enough here."),
        m("harbor.q1.03", "text", [[
▮Pier Four belongs to the rope maker, who sells three kinds of rope.
Thin rope for nets is cheap, and it breaks if you look at it twice.
Thick rope holds anchors, carts, and the occasional stubborn mule.
The third kind is the golden rope, braided from the finest hemp.
She keeps it in a locked chest and shows it only to serious buyers.
Nobody has ever bought the golden rope, but everyone asks about it.
The rope maker says that a good rope sings when you pull it hard.
She says a bad rope sighs, and a ◎golden rope laughs at you.]], "?g<CR>n", 4, "Searches wrap around the ends. ? from the top lands at the bottom: ?g, then n for the next g up."),
        m("harbor.q1.04", "typescript", [[
▮export function loadCargo(ship: Ship): Crate[] {
  const crates = ship.hold.filter((c) => c.weight > 0);
  log("loading", crates.length);
  return crates;
}

export function unloadCargo(ship: Ship): void {
  for (const crate of ship.hold) {
    warehouse.store(crate);
  }
  ship.hold = [];
  log("unloaded", ship.name);
}

export function weighCargo(ship: Ship): number {
  ◎log("weighing", ship.name);
  return ship.hold.reduce((sum, c) => sum + c.weight, 0);
}]], "?l<CR>n", 4, "Backwards from the top wraps to the bottom. ?l, then n keeps going up."),
        m("harbor.q1.05", "text", [[
▮The harbor wakes before the sun does, and the gulls wake before the harbor.
Fishing boats bump against the posts, impatient to leave the bay.
The harbormaster counts them twice and frowns at the count once.
A cat sleeps on a coil of rope and refuses to move for anyone.
Crates of salt fish wait by the warehouse door for the noon cart.
Somewhere a bell rings, and nobody on the pier knows why it rings.
The night watchman yawns and hands his lantern to the day watchman.
Out past the breakwater the lighthouse still turns, slow and patient.
The first ship of the morning is the Brass Kettle, low in the water.
She carries flour, nails, and one very seasick goat named ◎Pickle.
The goat has opinions about boats, and shares them loudly with everyone.]], "?P<CR>", 3, "One capital P in the whole text."),
        m("harbor.q1.06", "typescript", [[
▮// TODO: rename these before the inspection
const shp = findShip("Brass Kettle");
const ◎crg = shp.hold;
let tmp = 0;
for (const c of ◎crg) {
  tmp += c.weight;
}
log(shp.name, ◎crg.length, tmp);]], { "/cr<CR>", "n", "n" }, 6, "Search once, then n for each mark."),
      },
    },
    {
      name = "The Twin Beacons",
      talk = {
        "Too lazy to type the word? Good. Put the cursor on it and press *.",
        "* jumps to the next place the same whole word appears. # jumps to the previous one.",
        "Whole word means ship does not match ships. Very handy in code. Line jumps are still switched off here.",
      },
      teach = {
        keys = { { "*", "next same word" }, { "#", "previous same word" }, { "n", "again" }, { "N", "back" } },
        hands = "* is Shift+8 and # is Shift+3. Both are top-row stretches; come straight back home.",
        job = "Land on the next or previous use of a word.",
      },
      challenges = {
        m("harbor.q2.01", "typescript", [[
export function dock(▮ship: Ship, berth: string): void {
  if (berths.has(berth)) {
    throw new Error(`berth ${berth} is taken`);
  }
  berths.set(berth, ◎ship);
}]], "*", 1, "* on ship jumps to the next ship."),
        m("harbor.q2.02", "typescript", [[
const tide = readTide();
const ◎ships = harbor.ships();
for (const ship of ships) {
  ship.moor(tide);
  if (ship.draft > tide.depth) {
    ship.wait();
  }
}
log(▮ships.length);]], "*", 1, "* skips ship (whole words only) and wraps around the bottom to the top."),
        m("harbor.q2.03", "typescript", [[
export function fee(▮nights: number, size: number): number {
  const base = size * 2;
  if (nights > 7) {
    return base * 7 + (nights - 7);
  }
  return base * ◎nights;
}]], "#", 1, "# searches backwards, and wraps around the top to the last nights."),
        m("harbor.q2.04", "text", [[
▮The keeper keeps the lamp lit, and the lamp keeps the keeper awake.
The lamp oil comes by boat from the south, in barrels marked LAMP.
Lamplighters from the town come up to watch the lamp being cleaned.
On stormy nights the keeper talks to the ◎lamp, and the lamp listens.]], "fm#n", 4, "Get onto lamp, then # goes backwards and wraps to the bottom. Lamp and LAMP don't count: case matters."),
        m("harbor.q2.05", "typescript", [[
function berthFor(ship: Ship): string {
  return ship.size > 40 ? "deep" : "shallow";
}

const ◎fee = rates.night;
const total = fee * nights;
log("fee", total);
▮return total + fee;]], "ff*", 3, "Onto fee with f, then * wraps around to the first one."),
        m("harbor.q2.06", "typescript", [[
const ▮crew = loadCrew(ship);
for (const sailor of crew) {
  sailor.pay();
}
if (◎crew.length < 3) {
  hire(◎crew);
}]], { "*n", "n" }, 3, "Search with *, then let n do the walking."),
      },
    },
    {
      name = "The Dockyard Ledger",
      talk = {
        "The ledger is full of wrong names. Fixing them one by one would take all night.",
        ":s/old/new/ fixes the current line. Add g to fix every match on it, and % to fix every line.",
        "With c, Vim asks at each match: y yes, n no, a all the rest, q quit, l this one and quit.",
        "Keeper's trick: after * the pattern is remembered, so :%s//new/ uses it without typing it.",
      },
      teach = {
        keys = { { ":s/a/b/g<CR>", "this line" }, { ":%s/a/b/g<CR>", "every line" }, { ":%s/a/b/gc<CR>", "ask each" }, { "*:%s//b<CR>", "reuse search" } },
        hands = "Colon is right pinky with Shift. Type only the part of the word that changes.",
        job = "Make the text match the target.",
      },
      challenges = {
        e("harbor.q3.01", "text", [[
FERRY TIMES, NORTH PIER
Monday 9:00, Monday 13:00, Monday 18:00
▮Monday 9:00, Monday 13:00, Monday 18:00
Wednesday 9:00, Wednesday 13:00, Wednesday 18:00]], [[
FERRY TIMES, NORTH PIER
Monday 9:00, Monday 13:00, Monday 18:00
Tuesday 9:00, Tuesday 13:00, Tuesday 18:00
Wednesday 9:00, Wednesday 13:00, Wednesday 18:00]], ":s/Mon/Tues/g<CR>", 14,
          "Only this line, every match on it: :s///g. The day part stays, so change only Mon."),
        e("harbor.q3.02", "typescript", [[
▮// harbor.ts: who is tied up where
const berths = new Map<string, string>();

export function dock(ship: string, berth: string): void {
  if (berths.has(berth)) {
    throw new Error(`berth ${berth} is taken`);
  }
  berths.set(berth, ship);
}

export function release(berth: string): void {
  berths.delete(berth);
}]], [[
// harbor.ts: who is tied up where
const slips = new Map<string, string>();

export function dock(ship: string, slip: string): void {
  if (slips.has(slip)) {
    throw new Error(`slip ${slip} is taken`);
  }
  slips.set(slip, ship);
}

export function release(slip: string): void {
  slips.delete(slip);
}]], ":%s/berth/slip/g<CR>", 17, "Every line, every match: :%s/berth/slip/g. berths becomes slips for free."),
        e("harbor.q3.03", "typescript", [[
export function inspect(▮ship: Ship, ships: Ship[]): boolean {
  const known = ships.includes(ship);
  log(`${ship.name} known: ${known}`);
  return known && ship.hullScore > 50;
}]], [[
export function inspect(vessel: Ship, ships: Ship[]): boolean {
  const known = ships.includes(vessel);
  log(`${vessel.name} known: ${known}`);
  return known && vessel.hullScore > 50;
}]], "*:%s//vessel<CR>", 13,
          "ships must stay. * searches the whole word ship, and :%s// reuses that search."),
        e("harbor.q3.04", "text", [[
Ship's log, day four.
▮Captain Moss ordered the sails trimmed at dawn.
Captain slept on the warm coil of rope again.
The crew fed Captain a sardine for good luck.
Captain Moss was not amused by the sardine.
By noon Captain had stolen two more.
Captain Moss wrote a strongly worded note to the cat.]], [[
Ship's log, day four.
Captain Moss ordered the sails trimmed at dawn.
Whiskers slept on the warm coil of rope again.
The crew fed Whiskers a sardine for good luck.
Captain Moss was not amused by the sardine.
By noon Whiskers had stolen two more.
Captain Moss wrote a strongly worded note to the cat.]], "*:%s//Whiskers/c<CR>nyynl", 22,
          "The cat is also called Captain. Confirm each match: n y y n, and l for the last one."),
        e("harbor.q3.05", "text", [[
▮Paint order for the harbor office
The doors are a deep sea colour, the shutters a sandy colour.
Every colour must survive salt, sun, and seagulls.
Our painter mixes each colour by hand and names it after a fish.
Mackerel is a lovely colour. Nobody likes the colour called Eel.]], [[
Paint order for the harbor office
The doors are a deep sea color, the shutters a sandy color.
Every color must survive salt, sun, and seagulls.
Our painter mixes each color by hand and names it after a fish.
Mackerel is a lovely color. Nobody likes the color called Eel.]], ":%s/ou/o/g<CR>", 11,
          "Only one letter goes. Find the shortest piece that appears only in colour."),
        e("harbor.q3.06", "typescript", [[
▮export function getFee(ship: Ship): number {
  return rates.get(ship.size) * 2;
}

export function totalFees(ships: Ship[]): number {
  let total = 0;
  for (const s of ships) {
    total += getFee(s);
  }
  return total;
}]], [[
export function harborFee(ship: Ship): number {
  return rates.get(ship.size) * 2;
}

export function totalFees(ships: Ship[]): number {
  let total = 0;
  for (const s of ships) {
    total += harborFee(s);
  }
  return total;
}]], ":%s/getF/harborF<CR>", 17, "rates.get must stay. Include just enough to tell them apart."),
      },
    },
    {
      name = "The Fog Bank",
      kind = "practice",
      optional = true,
      talk = {
        "Fog rolled in. You can't see far, but the searchlight still works.",
      },
      teach = {
        keys = { { "/", "search" }, { "?", "back" }, { "n N", "repeat" }, { "* #", "this word" }, { ":%s", "substitute" } },
        hands = "Search, don't scroll.",
        job = "Find the marks and fix the harbor notices.",
      },
      challenges = {
        m("harbor.q4.01", "text", [[
▮The fog came in at noon and sat on the harbor like a wet cat.
Sailors called to each other from boats they could not see.
The bell buoy rang, and three captains steered towards three different bells.
Only the lighthouse kept its head, sweeping the grey with a patient beam.
A fisherman rowed in by ear, following the sound of the fish market.
The ferry waited at the pier, its horn sounding every minute.
By evening the fog lifted, and everyone pretended they had known the ◎way.]], "?w<CR>", 3, "One letter is enough if it is rare. ? from the top wraps to the bottom."),
        m("harbor.q4.02", "text", [[
Lost and found, harbor office:
one left boot, size enormous;
a parrot that only says "port side";
three keys on a ring shaped like a ◎fish;
a map with the treasure already crossed out;
a jar of pickled onions, unopened, suspicious;
a letter addressed to the fish;
one oar, optimistic.
▮Ask at the desk. Bring proof, or a good story.]], "?f<CR>*", 4, "?f lands on a fish. * jumps to the next fish, wrapping around the top."),
        m("harbor.q4.03", "typescript", [[
export function lightOn(▮lamp: Lamp): void {
  lamp.wick.trim();
  lamp.oil.fill();
  lamp.lit = true;
  log("lamp on", ◎lamp.id);
}]], "#", 1, "Backwards from the first lamp wraps around to the last one."),
        e("harbor.q4.04", "text", [[
NOTICE TO SAILORS
The ▮north pier is closed for repairs until the north wind stops.
Use the south pier, or the north beach if the tide is low.
The harbormaster apologises to the north for the inconvenience.]], [[
NOTICE TO SAILORS
The east pier is closed for repairs until the east wind stops.
Use the south pier, or the east beach if the tide is low.
The harbormaster apologises to the east for the inconvenience.]], "*:%s//east/g<CR>", 13, "Every north becomes east. You are on one: * and reuse the search."),
        e("harbor.q4.05", "text", [[
▮Tonight's tides: high at nine, low at three.
Tomorrow's tides: high at ten, low at four.
Friday's tides: high at nine, low at three.]], [[
Tonight's tides: high at nine, low at three.
Tomorrow's tides: high at ten, low at four.
Friday's tides: high at eleven, low at five.]], "Gfncweleven<Esc>$bcwfive<Esc>", 21, "Only the last line. Sometimes plain cw is cheaper than :s."),
        e("harbor.q4.06", "text", [[
Cargo manifest, the Brass Kettle
▮barrel of nails
barrel of flour
crate of lemons
barrel of salt fish
crate of rope
barrel of lamp oil]], [[
Cargo manifest, the Brass Kettle
cask of nails
barrel of flour
crate of lemons
cask of salt fish
crate of rope
barrel of lamp oil]], "*:%s//cask/c<CR>ynl", 16, "Only the first and the third barrel. * then confirm."),
      },
    },
    {
      name = "Smugglers' Cove",
      kind = "mixed",
      optional = true,
      talk = {
        "The smugglers left a mess. Search to find it, then fix it with anything you know.",
        "ciw, cw, dd, %, G: all still yours.",
      },
      teach = {
        keys = { { "/pat<CR>", "find" }, { "ciw", "change word" }, { "dd", "delete line" }, { "*", "this word" }, { ":%s", "substitute" } },
        hands = "Find it with search, fix it with an operator.",
        job = "Fix each smuggler's note.",
      },
      challenges = {
        e("harbor.q5.01", "typescript", [[
▮export function smuggle(crate: Crate): boolean {
  if (crate.weight > 90) {
    return false;
  }
  hide(crate, "under the pier");
  return true;
}]], [[
export function smuggle(crate: Crate): boolean {
  if (crate.weight > 90) {
    return false;
  }
  hide(crate, "behind the lighthouse");
  return true;
}]], "4jci\"behind the lighthouse<Esc>", 27, "Down to the line, then ci\" finds the string on it."),
        e("harbor.q5.02", "text", [[
▮Things the smugglers forgot:
a lantern with no oil
a map of the harbor, upside down
a confession, signed
a parrot named Evidence
a spare key to the customs house]], [[
Things the smugglers forgot:
a lantern with no oil
a map of the harbor, upside down
a parrot named Evidence
a spare key to the customs house]], "3jdd", 4, "Sometimes the relative number beats a search. dd."),
        m("harbor.q5.03", "typescript", [[
export function ▮routeFor(ship: Ship): string[] {
  const route = ["harbor mouth", "north buoy"];
  if (ship.flag === "smuggler") {
    route.push("hidden cove", "back door");
  }
  return route;
◎}

export const COVES = 3;]], "$%", 2, "Brackets still match: $ onto the {, then %."),
        e("harbor.q5.04", "typescript", [[
const ▮loot = findLoot();
for (const item of loot) {
  stash(item);
}
log("stashed", loot.length);]], [[
const cargo = findLoot();
for (const item of cargo) {
  stash(item);
}
log("stashed", cargo.length);]], "*:%s//cargo<CR>", 12, "Rename the variable, not findLoot."),
        m("harbor.q5.05", "text", [[
The smugglers' code book, page one:
"The gull flies at midnight" means the boat is coming.
"The gull is hungry" means bring more lanterns.
"The gull rides a ◎zebra" means the customs officer is watching.
"The gull has a hat" means nothing, Barnaby just likes saying it.
▮"The gull is late" means hide everything and act natural.]], "?z<CR>", 3, "Search up for something rare: one letter can be enough."),
        e("harbor.q5.06", "text", [[
▮Smuggled goods found in the cove:
twelve barrels of rum
nine crates of rum
one parrot, also full of rum
Signed, the customs office]], [[
Smuggled goods found in the cove:
twelve barrels of lamp oil
nine crates of lamp oil
one parrot, also full of lamp oil
Signed, the customs office]], ":%s/rum/lamp oil<CR>", 17, "Every rum is really lamp oil. Or so the smugglers say."),
      },
    },
  },
  boss = {
    name = "The Mislabelled Fleet",
    talk = {
      "A whole fleet arrived with the wrong paperwork. The inspectors land in two minutes.",
      "Rename the cargo, fix the one tax rate, and leave the captain's name alone.",
    },
    teach = {
      keys = { { ":%s/a/b/g<CR>", "rename" }, { "*", "this word" }, { "/pat<CR>", "find" }, { "ciw", "fix" } },
      hands = "Plan the order: renames first, single fixes after.",
      job = "Match the target in 120 seconds.",
    },
    challenge = D.edit({
      id = "harbor.boss",
      ft = "typescript",
      time_limit = 120,
      text = [[
▮// fleet.ts: arrivals for tonight
const goods = loadGoods("Brass Kettle");
const taxRate = 0.4;

export function declare(goods: Goods[]): number {
  let total = 0;
  for (const g of goods) {
    total += g.value * taxRate;
  }
  log("declared goods", goods.length);
  return total;
}

export function inspectGoods(captain: string): boolean {
  return captain !== "Goodwin";
}]],
      want = [[
// fleet.ts: arrivals for tonight
const cargo = loadCargo("Brass Kettle");
const taxRate = 0.2;

export function declare(cargo: Cargo[]): number {
  let total = 0;
  for (const g of cargo) {
    total += g.value * taxRate;
  }
  log("declared cargo", cargo.length);
  return total;
}

export function inspectCargo(captain: string): boolean {
  return captain !== "Goodwin";
}]],
      solution = "jw*:%s//cargo/g<CR>:%s/Goods/Cargo<CR>/4<CR>r2",
      par = 37,
      hint = "goods is a whole word: * and :%s//cargo/g. Goods hides inside other names: type it. Then find the 4.",
    }),
  },
  side_talk = "New ships every night, new names, new typos.",
  side_teach = {
    keys = { { "/", "search" }, { "?", "back" }, { "*", "this word" }, { ":s", "this line" }, { ":%s", "every line" } },
    hands = "Type only what is unique, and only what changes.",
    job = "Fresh harbor traffic.",
  },
}

-- Motions for scripts/solve.lua: the keys each quest allows, plus the
-- self-contained search segments of the authored solutions (a lone n or N
-- depends on the previous search, so it is left out).
do
  local SAME = { "h", "l", "w", "b", "e", "W", "B", "E", "ge", "0", "^", "$" }
  for qi, q in ipairs(zone.quests) do
    local mo
    if qi == 1 then
      mo = vim.deepcopy(SAME)
    elseif qi == 2 or qi == 4 then
      mo = with(SAME, { "*", "#", "*n", "#n" })
    else
      mo = vim.deepcopy(zone.motions)
    end
    for _, ch in ipairs(q.challenges) do
      if ch.kind == "move" then
        for _, seg in ipairs(type(ch.solution) == "table" and ch.solution or { ch.solution }) do
          if not seg:match("^[nN]") then
            mo[#mo + 1] = seg
          end
        end
      end
    end
    q.motions = mo
  end
end

---------------------------------------------------------------------------
-- Side quests
---------------------------------------------------------------------------

local SPECIAL = "[%.%*%[%]~\\/%^%$&]"

-- Side moves are "search only": every other motion is switched off, so the
-- solver needs nothing but searches and stays fast at runtime.
local SEARCH_ONLY = vim.list_extend({
  "h", "l", "w", "b", "e", "W", "B", "E", "ge", "gE", "go", "0", "^", "$",
  "f", "F", "t", "T", ";", ",", "<CR>", "<BS>", "<Space>",
}, vim.deepcopy(NO_JUMPS))

--- Searches that can land on target t: /pat<CR> and ?pat<CR> for patterns
--- of 1..6 characters starting at t, with up to four n; and * # with n.
local function move_motions(lines, t)
  local out = { "*", "#", "*n", "#n", "*nn", "#nn" }
  local line = lines[t[1]]
  for len = 1, 6 do
    local p = line:sub(t[2] + 1, t[2] + len)
    if #p == len and not p:find(SPECIAL) then
      for _, dir in ipairs({ "/", "?" }) do
        for k = 0, 4 do
          out[#out + 1] = dir .. p .. "<CR>" .. string.rep("n", k)
        end
      end
    end
  end
  return out
end

local NAMES = { "Moss", "Pike", "Wren", "Holt", "Rook", "Vale", "Finch", "Garnet", "Tull", "Brine" }

local TEMPLATES = {
  "Captain %s checked the ropes twice before dawn.",
  "%s says the tide will be late again tonight.",
  "Nobody argues with %s before breakfast.",
  "The gulls follow %s along the pier every morning.",
  "%s keeps a lantern lit for the late boats.",
  "A letter for %s arrived on the evening ferry.",
  "The harbor cat sleeps on the coat of %s.",
  "%s paid the berth fee in salted fish.",
}

--- Filler sentences that contain none of the given words.
local function filler(rand, n, avoid)
  local out = {}
  for _, s in ipairs(util.shuffle(prose.sentences, rand)) do
    local ok = true
    for _, w in ipairs(avoid) do
      if s:find(w, 1, true) then
        ok = false
      end
    end
    if ok then
      out[#out + 1] = s
      if #out == n then
        break
      end
    end
  end
  return out
end

local function differ_at_ends(a, b)
  return a:sub(1, 1) ~= b:sub(1, 1) and a:sub(-1) ~= b:sub(-1)
end

local DAYS = { "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday" }

--- Shortest literal :s pattern on `line` turning every `old` into `new`
--- (whole line, g flag). Returns pattern and replacement.
local function shortest_sub(line, old, new, want)
  local best
  for i = 1, #old do
    for j = i, #old do
      local p = old:sub(i, j)
      if not p:find(SPECIAL) then
        -- Replacement: keep the shared prefix and suffix outside p.
        local pre, post = old:sub(1, i - 1), old:sub(j + 1)
        if new:sub(1, #pre) == pre and (#post == 0 or new:sub(-#post) == post) and #new >= #pre + #post then
          local r = new:sub(#pre + 1, #new - #post)
          local got = line:gsub(vim.pesc(p), (r:gsub("%%", "%%%%")))
          if got == want and (not best or #p + #r < #best[1] + #best[2]) then
            best = { p, r }
          end
        end
      end
    end
  end
  return best
end

function zone.side(rand)
  local list = {}
  local function add(ch)
    if ch then
      list[#list + 1] = ch
    end
  end

  -- 1 and 2: search down to a word deep in a prose block, then up.
  for slot, dir in ipairs({ "down", "up" }) do
    add(gen.retry(6, function()
      local lines = filler(rand, rand(7, 10), {})
      local cursor = dir == "down" and { 1, 0 } or { #lines, 0 }
      local r = dir == "down" and rand(math.ceil(#lines / 2), #lines - 1) or rand(2, math.floor(#lines / 2))
      local starts = gen.word_starts(lines[r])
      local c = starts[rand(math.min(4, #starts), #starts - 1)]
      return gen.move({
        id = "harbor.side." .. slot, lines = lines, cursor = cursor, targets = { { r, c } },
        motions = move_motions(lines, { r, c }), forbid = SEARCH_ONLY,
        hint = dir == "down" and "Search down with / and a few unique letters." or "Search up with ?.",
      })
    end))
  end

  -- 3. * to the next use of a name.
  add(gen.retry(6, function()
    local name = gen.pick(rand, NAMES)
    local lines = filler(rand, 6, NAMES)
    local tpl = gen.sample(rand, TEMPLATES, 2)
    local a, b = rand(1, 2), rand(4, 6)
    table.insert(lines, a, tpl[1]:format(name))
    table.insert(lines, b, tpl[2]:format(name))
    local s1 = lines[a]:find(name, 1, true) - 1
    local s2 = lines[b]:find(name, 1, true) - 1
    return gen.move({
      id = "harbor.side.3", lines = lines, cursor = { a, s1 }, targets = { { b, s2 } },
      motions = move_motions(lines, { b, s2 }), forbid = SEARCH_ONLY, hint = "Cursor on the name: * finds its next use.",
    })
  end))

  -- 4. Rename a name everywhere with * and :%s//new.
  do
    local pair
    repeat
      pair = gen.sample(rand, NAMES, 2)
    until differ_at_ends(pair[1], pair[2]) and not pair[1]:find(pair[2], 1, true) and not pair[2]:find(pair[1], 1, true)
    local old, new = pair[1], pair[2]
    local lines = filler(rand, 4, NAMES)
    local tpl = gen.sample(rand, TEMPLATES, rand(3, 4))
    local rows = {}
    for i, t in ipairs(tpl) do
      local at = math.min(#lines + 1, i * 2)
      table.insert(lines, at, t:format(old))
      rows[#rows + 1] = at
    end
    local want = {}
    for i, l in ipairs(lines) do
      want[i] = (l:gsub(old, new))
    end
    local row = rows[rand(1, #rows)]
    local col = lines[row]:find(old, 1, true) - 1
    add(gen.edit({
      id = "harbor.side.4", lines = lines, cursor = { row, col }, want = want,
      solution = "*:%s//" .. new .. "<CR>",
      hint = old .. " is now " .. new .. ". * on the name, then :%s// reuses the search.",
    }))
  end

  -- 5. Fix one line of a timetable with :s///g (only the changing part).
  do
    local pair = gen.sample(rand, DAYS, 2)
    local old, new = pair[1], pair[2]
    local function row(day)
      return string.format("%s 9:00, %s 13:00, %s 18:00", day, day, day)
    end
    local other = DAYS[(vim.fn.index(DAYS, new) + 1) % #DAYS + 1]
    if other == old then
      other = DAYS[(vim.fn.index(DAYS, other) + 1) % #DAYS + 1]
    end
    local lines = { "FERRY TIMES, SOUTH PIER", row(old), row(old), row(other) }
    local want = vim.deepcopy(lines)
    want[3] = row(new)
    local sub = shortest_sub(lines[3], old, new, want[3])
    local direct = ":s/" .. sub[1] .. "/" .. sub[2] .. "/g<CR>"
    -- Cursor on the line's first day: * stays on this line (three matches).
    local star = "*:s//" .. new .. "/g<CR>"
    local solution = util.count_keys(star) < util.count_keys(direct) and star or direct
    add(gen.edit({
      id = "harbor.side.5", lines = lines, cursor = { 3, 0 }, want = want, solution = solution,
      hint = "Line 3 should say " .. new .. ". :s///g fixes this line only; type only the part that changes.",
    }))
  end

  -- 6. Search with n: the third use of a word in a short TS snippet.
  add(gen.retry(6, function()
    local v = gen.pick(rand, { "berth", "crate", "ferry", "cargo", "anchor" })
    local f = gen.pick(rand, { "load", "weigh", "count", "check" })
    local lines = {
      "export function " .. f .. "All(items: Item[]): number {",
      "  let " .. v .. " = 0;",
      "  for (const item of items) {",
      "    " .. v .. " += item.size;",
      "  }",
      "  log(\"" .. f .. "\", " .. v .. ");",
      "  return " .. v .. ";",
      "}",
    }
    local r = ({ 4, 6, 7 })[rand(1, 3)]
    local c = lines[r]:find(v, 1, true) - 1
    return gen.move({
      id = "harbor.side.6", ft = "typescript", lines = lines, cursor = { 1, 0 }, targets = { { r, c } },
      motions = move_motions(lines, { r, c }), forbid = SEARCH_ONLY, hint = "Search for it, then n until you land.",
    })
  end))

  return list
end

return zone
