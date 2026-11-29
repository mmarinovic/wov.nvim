-- Long practice texts for Leaping Peaks, built deterministically (no
-- randomness): a prose chronicle with a table of contents, a TypeScript
-- gear module and a Lua trail module. Each is 150-260 lines, long enough
-- that walking line by line is hopeless.

local M = {}

local chapters = {
  {
    "The Village Below",
    {
      {
        "Every climb up the Leaping Peaks starts in Lowmarrow.",
        "The village sits in a bowl of green fields and old stone walls.",
        "Its people sell rope, soup, and advice, in that order of quality.",
      },
      {
        "The guides gather at the well each morning to argue about clouds.",
        "Nobody has ever won the argument, and nobody plans to stop.",
        "Travelers who listen long enough learn more than any map can teach.",
        "Travelers who listen too long miss the good weather.",
      },
      {
        "At the edge of the village a wooden sign points straight up.",
        "Someone carved a small goat on it, grinning.",
        "Locals touch the goat for luck before every climb.",
      },
    },
  },
  {
    "The Rope Bridge",
    {
      {
        "Half a day above Lowmarrow the trail meets the Sighing Gorge.",
        "A rope bridge crosses it, and the wind plays the ropes like a harp.",
        "The bridge has been rebuilt nine times and complained every time.",
      },
      {
        "The bridgekeeper charges one copper to cross and two to come back.",
        "When asked why, she says that going home is worth more.",
        "Nobody has found a good answer to that.",
      },
      {
        "Halfway across, the planks creak in a rhythm that sounds like a song.",
        "Some climbers hum along to stay calm.",
        "Others count the planks out loud, which does not help at all.",
        "The bridge holds anyway, because it is stubborn.",
      },
    },
  },
  {
    "The Switchbacks",
    {
      {
        "Above the gorge the trail folds back on itself again and again.",
        "Each turn looks exactly like the last one, only colder.",
        "Old climbers say the switchbacks were laid out by a bored giant.",
      },
      {
        "There are forty-two turns in all, and every one has a number.",
        "The numbers are painted on flat stones at the bends.",
        "Clever climbers skip ahead by the numbers instead of walking every bend.",
        "The trail does not mind. It has seen worse shortcuts.",
      },
      {
        "At turn thirty the air smells of snow and wild thyme.",
        "A bench waits there with a view of the whole valley.",
        "Most people sit down, look at the view, and forget to get up.",
      },
    },
  },
  {
    "The Goat Pastures",
    {
      {
        "The high pastures belong to the goats, who know it.",
        "They watch climbers pass with the calm of tax collectors.",
        "A goat will eat anything left on the ground, including advice.",
      },
      {
        "The herders count their flock every evening by moonlight.",
        "The count is always one goat short, and nobody knows which goat.",
        "Some say the missing goat climbs the peaks alone at night.",
      },
      {
        "Cheese from the pastures is sharp enough to cut rope.",
        "Climbers carry a wedge of it for emergencies and for morale.",
        "It has rescued more expeditions than any lantern ever has.",
        "Nobody can explain how, and the herders refuse to say.",
      },
    },
  },
  {
    "The Echo Wall",
    {
      {
        "Past the pastures stands a cliff so smooth it shines in the rain.",
        "Shout at it and it shouts back, a little late and a little rude.",
        "Climbers call it the Echo Wall and try not to take it personally.",
      },
      {
        "The wall repeats only the last word of anything you say.",
        "Long speeches turn into single grumpy words.",
        "Poets hate it, and generals love it.",
      },
      {
        "There is a narrow ledge along its base, just wide enough for boots.",
        "The trick is to look at the far end and never at your feet.",
        "Everyone looks at their feet anyway, at least once.",
      },
    },
  },
  {
    "The Frozen Stair",
    {
      {
        "The last climb before the summit is a staircase cut into the ice.",
        "Nobody knows who cut it, but the steps are exactly one boot long.",
        "Climbers whisper thanks to the unknown stonecutter on the way up.",
      },
      {
        "There are one hundred steps, and the wind counts every one.",
        "On a bad day it blows you back three steps for every five.",
        "On a good day it pushes you up like an impatient friend.",
        "Most days are neither, which is the worst kind of day.",
      },
      {
        "At the top of the stair hangs an iron bell, green with age.",
        "Ring it once and the guides in Lowmarrow know you made it.",
        "Ring it twice and they know you are showing off.",
      },
    },
  },
  {
    "The Summit",
    {
      {
        "The summit is smaller than anyone expects, about the size of a kitchen.",
        "A cairn of stones marks the highest point.",
        "Every climber adds one stone, so the mountain grows a little each year.",
      },
      {
        "From the top you can see three valleys, two lakes, and one village.",
        "On clear days the sea shines far away like a dropped coin.",
        "Nobody has ever seen the missing goat, but there are hoof prints.",
      },
      {
        "Going down is faster than going up, and far more dangerous.",
        "Guides say the mountain lets you leave only when it is ready.",
        "Then they laugh, and refuse to explain the joke.",
        "The descent ends where it began, at the well in Lowmarrow.",
      },
    },
  },
}

local roman = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X" }

--- The Chronicle of the Leaping Peaks: a title, a contents list with real
--- line numbers, then the chapters (heading, blank, paragraphs).
function M.chronicle()
  local head = {
    "THE CHRONICLE OF THE LEAPING PEAKS",
    "",
    "Contents (chapter: line)",
  }
  local toc_start = #head + 1
  local toc_len = #chapters
  local body = { "", "Read slowly, climb quickly." }
  local starts = {}
  local n = #head + toc_len + #body
  local lines_body = {}
  for ci, ch in ipairs(chapters) do
    lines_body[#lines_body + 1] = ""
    lines_body[#lines_body + 1] = ""
    starts[ci] = n + #lines_body + 1
    lines_body[#lines_body + 1] = "Chapter " .. roman[ci] .. ": " .. ch[1]
    for _, para in ipairs(ch[2]) do
      lines_body[#lines_body + 1] = ""
      for _, l in ipairs(para) do
        lines_body[#lines_body + 1] = l
      end
    end
  end
  lines_body[#lines_body + 1] = ""
  lines_body[#lines_body + 1] = "Here the chronicle ends. The goat, presumably, continues."
  local out = vim.list_extend({}, head)
  for ci, ch in ipairs(chapters) do
    local label = "  " .. roman[ci] .. ". " .. ch[1] .. " "
    out[toc_start + ci - 1] = label .. string.rep(".", 32 - #label) .. " " .. starts[ci]
  end
  vim.list_extend(out, body)
  vim.list_extend(out, lines_body)
  return out
end

-- Gear for the TypeScript module: name, plural, extra numeric field, limit.
local gear = {
  { "Rope", "ropes", "lengthM", 60 },
  { "Tent", "tents", "sleeps", 4 },
  { "Lantern", "lanterns", "hours", 12 },
  { "Boot", "boots", "size", 48 },
  { "Chart", "charts", "scale", 50000 },
  { "Stove", "stoves", "fuelMl", 500 },
  { "Axe", "axes", "edgeMm", 30 },
  { "Flask", "flasks", "volumeMl", 750 },
  { "Blanket", "blankets", "warmth", 5 },
  { "Whistle", "whistles", "decibels", 120 },
  { "Compass", "compasses", "accuracy", 2 },
  { "Kettle", "kettles", "capacityMl", 1200 },
}

local function lower(s)
  return s:sub(1, 1):lower() .. s:sub(2)
end

local ts_templates = {
  function(g)
    local T, field = g[1], g[3]
    return {
      "export function find" .. T .. "(list: " .. T .. "[], id: string): " .. T .. " | undefined {",
      "  for (const item of list) {",
      "    if (item.id === id) {",
      "      return item;",
      "    }",
      "  }",
      "  return undefined;",
      "}",
      "",
      "export function total" .. T .. field:sub(1, 1):upper() .. field:sub(2) .. "(list: " .. T .. "[]): number {",
      "  return list.reduce((sum, item) => sum + item." .. field .. ", 0);",
      "}",
    }
  end,
  function(g)
    local T, field, limit = g[1], g[3], g[4]
    return {
      "export function validate" .. T .. "(" .. lower(T) .. ": " .. T .. "): string[] {",
      "  const errors: string[] = [];",
      "  if (" .. lower(T) .. ".name.length === 0) {",
      "    errors.push(\"name is required\");",
      "  }",
      "  if (" .. lower(T) .. "." .. field .. " > " .. limit .. ") {",
      "    errors.push(\"" .. field .. " is over " .. limit .. "\");",
      "  }",
      "  return errors;",
      "}",
    }
  end,
  function(g)
    local T, plural = g[1], g[2]
    return {
      "export class " .. T .. "Store {",
      "  private items = new Map<string, " .. T .. ">();",
      "",
      "  add(" .. lower(T) .. ": " .. T .. "): void {",
      "    this.items.set(" .. lower(T) .. ".id, " .. lower(T) .. ");",
      "  }",
      "",
      "  all(): " .. T .. "[] {",
      "    return [...this.items.values()].sort((a, b) => a.name.localeCompare(b.name));",
      "  }",
      "}",
      "",
      "export const default" .. plural:sub(1, 1):upper() .. plural:sub(2) .. " = new " .. T .. "Store();",
    }
  end,
}

--- summit.ts: one interface per piece of gear and a helper or two for each.
--- `bug_line` names the line the header comment points at (filled in later).
function M.typescript()
  local body = {}
  for i, g in ipairs(gear) do
    local T, field = g[1], g[3]
    vim.list_extend(body, {
      "",
      "export interface " .. T .. " {",
      "  id: string;",
      "  name: string;",
      "  " .. field .. ": number;",
      "}",
      "",
    })
    vim.list_extend(body, ts_templates[(i - 1) % #ts_templates + 1](g))
  end
  local head = {
    "// summit.ts: gear checks for the Leaping Peaks expedition",
    "// error: summit.ts:@@: TypeError: list.reduce is not a function",
    "",
    "import { log } from \"./log\";",
  }
  local out = vim.list_extend(head, body)
  -- Point the error at the reduce line of the fourth template use.
  local seen, bug = 0, nil
  for i, l in ipairs(out) do
    if l:find("list.reduce", 1, true) then
      seen = seen + 1
      if seen == 3 then
        bug = i
      end
    end
  end
  out[2] = out[2]:gsub("@@", tostring(bug))
  return out
end

-- Trails for the Lua module: name, stops, height.
local trails = {
  { "lowmarrow", { "well", "sign", "gate" }, 900 },
  { "gorge", { "bridge", "toll", "far_side" }, 1400 },
  { "switchbacks", { "turn_1", "turn_30", "turn_42" }, 2100 },
  { "pastures", { "herders", "cheese_hut" }, 2600 },
  { "echo_wall", { "ledge", "overhang", "chimney" }, 3100 },
  { "frozen_stair", { "step_1", "step_50", "step_100", "bell" }, 3700 },
  { "summit", { "cairn" }, 4200 },
  { "descent", { "scree", "pines", "well" }, 900 },
}

--- trails.lua: a table per trail and a few helpers that walk them.
function M.lua()
  local out = {
    "-- trails.lua: routes up the Leaping Peaks",
    "-- warning: trails.lua:@@: height for frozen_stair looks wrong",
    "",
    "local M = {}",
    "",
    "M.trails = {}",
  }
  for _, t in ipairs(trails) do
    local name, stops, height = t[1], t[2], t[3]
    local quoted = {}
    for i, s in ipairs(stops) do
      quoted[i] = string.format("%q", s)
    end
    vim.list_extend(out, {
      "",
      "M.trails." .. name .. " = {",
      "  height = " .. height .. ",",
      "  stops = { " .. table.concat(quoted, ", ") .. " },",
      "  open = function(weather)",
      "    if weather == \"storm\" then",
      "      return false",
      "    end",
      height < 3000 and "    return true" or "    return weather ~= \"blizzard\"",
      "  end,",
      "}",
    })
  end
  vim.list_extend(out, {
    "",
    "--- Total climb in metres for a list of trail names.",
    "function M.total_height(names)",
    "  local sum = 0",
    "  for _, name in ipairs(names) do",
    "    local trail = M.trails[name]",
    "    if trail then",
    "      sum = sum + trail.height",
    "    end",
    "  end",
    "  return sum",
    "end",
    "",
    "--- Every stop on the way up, in order.",
    "function M.all_stops(names)",
    "  local out = {}",
    "  for _, name in ipairs(names) do",
    "    for _, stop in ipairs(M.trails[name].stops) do",
    "      table.insert(out, { trail = name, stop = stop })",
    "    end",
    "  end",
    "  return out",
    "end",
    "",
    "--- Trails that are open in this weather.",
    "function M.open_trails(weather)",
    "  local open = {}",
    "  for name, trail in pairs(M.trails) do",
    "    if trail.open(weather) then",
    "      open[#open + 1] = name",
    "    end",
    "  end",
    "  table.sort(open)",
    "  return open",
    "end",
    "",
    "return M",
  })
  for i, l in ipairs(out) do
    if l:find("height = 3700", 1, true) then
      out[2] = out[2]:gsub("@@", tostring(i))
    end
  end
  return out
end

--- {row, col} of the nth occurrence of plain `needle` (1-based row, 0-based col).
function M.find(lines, needle, nth)
  nth = nth or 1
  local seen = 0
  for r, l in ipairs(lines) do
    local init = 1
    while true do
      local s = l:find(needle, init, true)
      if not s then
        break
      end
      seen = seen + 1
      if seen == nth then
        return { r, s - 1 }
      end
      init = s + 1
    end
  end
  error("peaks_text.find: no occurrence " .. nth .. " of " .. needle)
end

return M
