-- Pages of code for Homerow Forest. The forest keeps its records as code, so
-- you learn h j k l on the kind of text you will move through every day.
-- At most 50 lines each, so a whole page fits on screen. ASCII only, spaces
-- for indentation: one byte is one column, which keeps the h/j/k/l solver
-- exact.

local M = {}

M.lantern = {
  ft = "typescript",
  text = [[
// lantern.ts - the lanterns along the forest edge
type Glow = "dark" | "dim" | "bright";

export class Lantern {
  private glow: Glow = "dark";

  constructor(
    readonly id: number,
    private oil: number,
  ) {}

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
    }
  }

  refill(amount: number): number {
    const added = Math.min(10 - this.oil, amount);
    this.oil += added;
    return amount - added;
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
  return row.filter((lantern) => lantern.light()).length;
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

  constructor(readonly name: string, private start: Step) {}

  block(at: Step): void {
    this.blocked.add(`${at.x},${at.y}`);
  }

  walk(keys: string): Step {
    let at = { ...this.start };
    for (const key of keys) {
      const dir = DIRECTIONS[key];
      const next = { x: at.x + dir.x, y: at.y + dir.y };
      if (dir && !this.blocked.has(`${next.x},${next.y}`)) {
        at = next;
        this.steps.push(at);
      }
    }
    return at;
  }

  get length(): number {
    return this.steps.length;
  }

  distance(to: Step): number {
    const from = this.steps.at(-1) ?? this.start;
    return Math.abs(to.x - from.x) + Math.abs(to.y - from.y);
  }

  toString(): string {
    return `${this.name}: ${this.length} steps`;
  }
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
}

const RARE = new Set(["hollow stag", "silver fox", "moss owl"]);

export class RangerLog {
  private sightings: Sighting[] = [];

  constructor(readonly ranger: string) {}

  spot(animal: string, near: string, count = 1): void {
    this.sightings.push({ animal, count, near });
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
    const sorted = [...counts].sort((a, b) => b[1] - a[1]);
    return sorted[0]?.[0];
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
]],
}

M.camp = {
  ft = "lua",
  text = [[
-- camp.lua: a forester's camp for the night
local Camp = {}
Camp.__index = Camp

function Camp.new(name, size)
  local self = setmetatable({}, Camp)
  self.name = name
  self.size = size or 4
  self.fire = 0
  self.guests = {}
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
  self.kind = ORDER[i]
  self.day = self.day + 1
  return self.kind
end

function Weather:light()
  return KINDS[self.kind].light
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
import { Trail, type Step } from "./trail";

type Track = { at: Step; fresh: boolean };

const FADE_AFTER = 60;

export class OldHollow {
  private tracks: Track[] = [];
  private seconds = 0;

  constructor(readonly width: number, readonly height: number) {}

  stagPasses(path: Step[]): void {
    for (const at of path.slice(0, 8)) {
      this.tracks.push({ at, fresh: true });
    }
  }

  tick(dt: number): void {
    this.seconds += dt;
    if (this.seconds >= FADE_AFTER) {
      this.tracks.forEach((t) => (t.fresh = false));
    }
  }

  follow(trail: Trail, keys: string): number {
    const end = trail.walk(keys);
    let found = 0;
    for (const track of this.tracks) {
      if (track.fresh && track.at.x === end.x && track.at.y === end.y) {
        track.fresh = false;
        found += 1;
      }
    }
    return found;
  }

  status(): string {
    const left = this.tracks.filter((t) => t.fresh).length;
    if (left === 0) {
      return "every track followed: the stag bows and leaves";
    }
    const time = Math.max(0, FADE_AFTER - this.seconds);
    return `${left} tracks, ${time.toFixed(0)}s`;
  }
}
]],
}

return M
