-- Pages of code for Homerow Forest. The forest keeps its records as code, so
-- you learn h j k l on the kind of text you will move through every day.
-- ASCII only, spaces for indentation: one byte is one column, which keeps
-- the h/j/k/l solver exact.

local M = {}

M.lantern = {
  ft = "typescript",
  text = [[
// lantern.ts - the lanterns along the forest edge
type Glow = "dark" | "dim" | "bright";

interface LanternOptions {
  id: number;
  oil: number;
  wick?: number;
}

export class Lantern {
  readonly id: number;
  private oil: number;
  private wick: number;
  private glow: Glow = "dark";

  constructor(opts: LanternOptions) {
    this.id = opts.id;
    this.oil = opts.oil;
    this.wick = opts.wick ?? 3;
  }

  light(): boolean {
    if (this.oil <= 0) {
      return false;
    }
    this.glow = this.oil > 5 ? "bright" : "dim";
    return true;
  }

  burn(hours: number): void {
    this.oil = Math.max(0, this.oil - hours);
    if (this.oil === 0) {
      this.glow = "dark";
    } else if (this.oil < 5) {
      this.glow = "dim";
    }
  }

  refill(amount: number): number {
    const room = 10 - this.oil;
    const added = Math.min(room, amount);
    this.oil += added;
    return amount - added;
  }

  trim(): void {
    this.wick = Math.max(1, this.wick - 1);
  }

  get isLit(): boolean {
    return this.glow !== "dark";
  }

  describe(): string {
    const state = this.isLit ? "lit" : "out";
    return `lantern ${this.id} is ${state} (${this.oil} oil)`;
  }
}

export function lightAll(row: Lantern[]): number {
  let lit = 0;
  for (const lantern of row) {
    if (lantern.light()) {
      lit += 1;
    }
  }
  return lit;
}
]],
}

M.trail = {
  ft = "typescript",
  text = [[
// trail.ts - marking the paths between clearings
export type Step = { x: number; y: number };

const DIRECTIONS: Record<string, Step> = {
  h: { x: -1, y: 0 },
  j: { x: 0, y: 1 },
  k: { x: 0, y: -1 },
  l: { x: 1, y: 0 },
};

export class Trail {
  private steps: Step[] = [];
  private blocked = new Set<string>();

  constructor(
    readonly name: string,
    private start: Step,
  ) {}

  block(at: Step): void {
    this.blocked.add(`${at.x},${at.y}`);
  }

  isOpen(at: Step): boolean {
    return !this.blocked.has(`${at.x},${at.y}`);
  }

  walk(keys: string): Step {
    let at = { ...this.start };
    for (const key of keys) {
      const dir = DIRECTIONS[key];
      if (!dir) {
        continue;
      }
      const next = { x: at.x + dir.x, y: at.y + dir.y };
      if (this.isOpen(next)) {
        at = next;
        this.steps.push(at);
      }
    }
    return at;
  }

  get length(): number {
    return this.steps.length;
  }

  last(): Step | undefined {
    return this.steps[this.steps.length - 1];
  }

  reset(): void {
    this.steps = [];
  }

  distance(to: Step): number {
    const from = this.last() ?? this.start;
    return Math.abs(to.x - from.x) + Math.abs(to.y - from.y);
  }

  toString(): string {
    const end = this.last() ?? this.start;
    return `${this.name}: ${this.length} steps to ${end.x},${end.y}`;
  }
}

export function shortest(a: Trail, b: Trail): Trail {
  return a.length <= b.length ? a : b;
}
]],
}

M.ranger = {
  ft = "typescript",
  text = [[
// ranger.ts - the forester's daily log
interface Sighting {
  animal: string;
  count: number;
  near: string;
  at: Date;
}

const RARE = new Set(["hollow stag", "silver fox", "moss owl"]);

export class RangerLog {
  private sightings: Sighting[] = [];
  private notes = new Map<string, string[]>();

  constructor(readonly ranger: string) {}

  spot(animal: string, near: string, count = 1): void {
    this.sightings.push({ animal, count, near, at: new Date() });
  }

  note(place: string, text: string): void {
    const list = this.notes.get(place) ?? [];
    list.push(text);
    this.notes.set(place, list);
  }

  total(animal: string): number {
    return this.sightings
      .filter((s) => s.animal === animal)
      .reduce((sum, s) => sum + s.count, 0);
  }

  rare(): Sighting[] {
    return this.sightings.filter((s) => RARE.has(s.animal));
  }

  busiest(): string | undefined {
    const counts = new Map<string, number>();
    for (const s of this.sightings) {
      counts.set(s.near, (counts.get(s.near) ?? 0) + s.count);
    }
    let best: string | undefined;
    let most = 0;
    for (const [place, n] of counts) {
      if (n > most) {
        best = place;
        most = n;
      }
    }
    return best;
  }

  notesFor(place: string): string[] {
    return this.notes.get(place) ?? [];
  }

  clear(): void {
    this.sightings = [];
    this.notes.clear();
  }

  summary(): string {
    const lines = [`Log of ${this.ranger}`];
    for (const s of this.sightings) {
      lines.push(`- ${s.count} ${s.animal} near ${s.near}`);
    }
    const rare = this.rare().length;
    if (rare > 0) {
      lines.push(`(${rare} rare sightings!)`);
    }
    return lines.join("\n");
  }
}

export function merge(a: RangerLog, b: RangerLog): string {
  return [a.summary(), b.summary()].join("\n\n");
}
]],
}

M.camp = {
  ft = "lua",
  text = [[
-- camp.lua: a forester's camp for the night
local Camp = {}
Camp.__index = Camp

local SUPPLIES = { "rope", "kettle", "blanket", "lamp oil" }

function Camp.new(name, size)
  local self = setmetatable({}, Camp)
  self.name = name
  self.size = size or 4
  self.fire = 0
  self.guests = {}
  self.packed = {}
  for _, item in ipairs(SUPPLIES) do
    self.packed[item] = true
  end
  return self
end

function Camp:welcome(guest)
  if #self.guests >= self.size then
    return false, "the camp is full"
  end
  table.insert(self.guests, guest)
  return true
end

function Camp:leave(guest)
  for i, g in ipairs(self.guests) do
    if g == guest then
      table.remove(self.guests, i)
      return true
    end
  end
  return false
end

function Camp:stoke(logs)
  self.fire = math.min(10, self.fire + logs)
  return self.fire
end

function Camp:night(hours)
  self.fire = math.max(0, self.fire - hours)
  if self.fire == 0 then
    return "cold"
  elseif self.fire < 4 then
    return "cozy"
  end
  return "warm"
end

function Camp:missing()
  local out = {}
  for _, item in ipairs(SUPPLIES) do
    if not self.packed[item] then
      out[#out + 1] = item
    end
  end
  return out
end

function Camp:describe()
  local n = #self.guests
  return string.format("%s: %d of %d guests, fire %d", self.name, n, self.size, self.fire)
end

return Camp
]],
}

M.weather = {
  ft = "lua",
  text = [[
-- weather.lua: what the sky over the forest is doing
local Weather = {}
Weather.__index = Weather

local KINDS = {
  clear = { light = 1.0, damp = 0 },
  mist = { light = 0.6, damp = 1 },
  rain = { light = 0.4, damp = 3 },
  storm = { light = 0.2, damp = 5 },
}

local ORDER = { "clear", "mist", "rain", "storm" }

function Weather.new(seed)
  local self = setmetatable({}, Weather)
  self.seed = seed or 7
  self.day = 1
  self.kind = "clear"
  self.history = {}
  return self
end

local function roll(self)
  self.seed = (self.seed * 1103515245 + 12345) % 2147483648
  return self.seed % 100
end

function Weather:advance()
  local r = roll(self)
  local i = 1
  if r > 85 then
    i = 4
  elseif r > 65 then
    i = 3
  elseif r > 40 then
    i = 2
  end
  table.insert(self.history, self.kind)
  self.kind = ORDER[i]
  self.day = self.day + 1
  return self.kind
end

function Weather:light()
  return KINDS[self.kind].light
end

function Weather:damp()
  return KINDS[self.kind].damp
end

function Weather:streak(kind)
  local n = 0
  for i = #self.history, 1, -1 do
    if self.history[i] ~= kind then
      break
    end
    n = n + 1
  end
  return n
end

function Weather:forecast(days)
  local copy = Weather.new(self.seed)
  local out = {}
  for d = 1, days do
    out[d] = copy:advance()
  end
  return out
end

function Weather:report()
  return ("day %d: %s, light %.1f"):format(self.day, self.kind, self:light())
end

return Weather
]],
}

M.hollow = {
  ft = "typescript",
  text = [[
// hollow.ts - tracking the Hollow Stag through the Old Hollow
import { Lantern } from "./lantern";
import { Trail, type Step } from "./trail";

type Track = { at: Step; depth: number; fresh: boolean };

const FADE_AFTER = 60;
const MAX_TRACKS = 8;

export class OldHollow {
  private tracks: Track[] = [];
  private lanterns: Lantern[] = [];
  private seconds = 0;

  constructor(
    readonly width: number,
    readonly height: number,
  ) {
    for (let i = 0; i < 4; i++) {
      this.lanterns.push(new Lantern({ id: i, oil: 8 }));
    }
  }

  stagPasses(path: Step[]): void {
    for (const at of path.slice(0, MAX_TRACKS)) {
      this.tracks.push({ at, depth: 2, fresh: true });
    }
  }

  tick(dt: number): void {
    this.seconds += dt;
    if (this.seconds < FADE_AFTER) {
      return;
    }
    for (const track of this.tracks) {
      track.fresh = false;
      track.depth = Math.max(0, track.depth - 1);
    }
  }

  inside(at: Step): boolean {
    return at.x >= 0 && at.y >= 0 && at.x < this.width && at.y < this.height;
  }

  follow(trail: Trail, keys: string): number {
    const end = trail.walk(keys);
    if (!this.inside(end)) {
      return 0;
    }
    let found = 0;
    for (const track of this.tracks) {
      if (track.fresh && track.at.x === end.x && track.at.y === end.y) {
        track.fresh = false;
        found += 1;
      }
    }
    return found;
  }

  remaining(): number {
    return this.tracks.filter((t) => t.fresh).length;
  }

  lightTheWay(): number {
    let lit = 0;
    for (const lantern of this.lanterns) {
      if (lantern.light()) {
        lit += 1;
      }
    }
    return lit;
  }

  get timeLeft(): number {
    return Math.max(0, FADE_AFTER - this.seconds);
  }

  status(): string {
    const left = this.remaining();
    if (left === 0) {
      return "every track followed: the stag bows and leaves";
    }
    if (this.timeLeft === 0) {
      return `the tracks fade (${left} left)`;
    }
    return `${left} tracks, ${this.timeLeft.toFixed(0)}s`;
  }

  reset(): void {
    this.tracks = [];
    this.seconds = 0;
  }
}

export function hunt(hollow: OldHollow, trail: Trail): string {
  hollow.lightTheWay();
  hollow.follow(trail, "jjjlll");
  return hollow.status();
}
]],
}

return M
