-- Zone 2: Wordwood. w b e ge W B E, and counts. Prose, with some TS and Lua.
-- Solutions and par come from the solver: run
--   nvim --headless -u tests/minimal_init.lua -l scripts/solve.lua wordwood --write
-- after changing any text here.

local D = require("wov.authoring.dsl")
local gen = require("wov.authoring.gen")
local prose = require("wov.content.prose")
local util = require("wov.util")

local ok, PAR = pcall(require, "wov.content.wordwood_par")
if not ok then
  PAR = {}
end

local NO_LETTERS = { "h", "l" }

local function m(id, ft, text, hint, opts)
  opts = opts or {}
  local p = PAR[id] or { solution = "", par = 1 }
  return D.move({
    id = id,
    ft = ft,
    text = text,
    solution = p.solution,
    par = p.par,
    hint = hint,
    forbid = not opts.letters and NO_LETTERS or nil,
    time_limit = opts.time_limit,
  })
end

local W1 = { "w", "b", "j", "k" }
local ALL = { "w", "b", "e", "ge", "W", "B", "E", "gE", "j", "k" }
local MIXED = { "w", "b", "e", "ge", "W", "B", "E", "gE", "j", "k", "h", "l" }

return {
  id = "wordwood",
  name = "Wordwood",
  tagline = "Past the forest the trees grow letters. Hop word to word.",
  story = "Deeper in, every tree is a word. Walking letter by letter is frowned upon here, so you hop.",
  learn = "Jump by words (w b e ge) and by WORDs (W B E), and multiply jumps with counts like 3w.",
  skills = "w b e ge  W B E  3w",
  goal = "Reach the highlighted character",
  motions = ALL,
  giver = {
    name = "Wexley the Owl",
    portrait = {
      "   ,___,   ",
      "  ( ◉,◉ )  ",
      "  /)   )   ",
      '  ‾"‾‾"‾  ',
    },
  },
  forbid = util.concat(D.ARROWS, {
    "<Home>", "<End>", "0", "^", "$", "f", "F", "t", "T", ";", ",", "/", "?", "<BS>", "<Space>",
  }),
  quests = {
    {
      name = "Sapling Path",
      motions = W1,
      talk = {
        "Hoo. A walker. In Wordwood we don't go letter by letter, so h and l are banned. Rude, frankly.",
        "w hops to the start of the next word and b hops back. Commas and dots count as words too, little ones.",
      },
      teach = {
        keys = { { "w", "next word" }, { "b", "back a word" } },
        hands = "w is your left ring finger, b your left index reaching down. Right hand stays on j k.",
        job = "Hop to the highlighted letter in each line.",
      },
      challenges = {
        m("wordwood.q1.01", "text", "▮The fox crossed the ◎bridge at dawn.", "w hops one word at a time."),
        m("wordwood.q1.02", "text", "She packed bread, ◎cheese, and a ▮rope.", "b goes back. The commas are words too."),
        m("wordwood.q1.03", "text", "▮Our guide's map was ◎upside down.", "The apostrophe splits guide's into three words."),
        m("wordwood.q1.04", "typescript", "▮const total = ◎items.length;", "= is a word. So is the dot."),
        m("wordwood.q1.05", "text", "The bell rang ▮twice.\n◎Nobody came.", "w crosses line breaks."),
        m("wordwood.q1.06", "lua", 'local ◎name = config.▮title or "untitled"', "Count the hops back: . config = name"),
      },
    },
    {
      name = "The Undergrowth",
      motions = ALL,
      talk = {
        "Some words grow long. e lands on the last letter of a word, ge on the end of the word before.",
        "Capitals jump further. W B E treat everything between spaces as one WORD. Lovely for user.profile.name.",
      },
      teach = {
        keys = { { "e", "word end" }, { "ge", "prev end" }, { "W", "next WORD" }, { "B", "back WORD" }, { "E", "WORD end" } },
        hands = "Hold Shift with your right pinky for W B E, so your left hand never leaves its keys.",
        job = "Reach each mark with the fewest hops.",
      },
      challenges = {
        m("wordwood.q2.01", "text", "▮Lanterns swung over the marke◎t square.", "e lands on the last letter of a word."),
        m("wordwood.q2.02", "text", "▮The wizard's well-known spectacles were ◎missing.", "W skips the apostrophe and the hyphen in one go."),
        m("wordwood.q2.03", "typescript", "◎user.profile.address.city = input.▮city;", "B walks back by WORDs: space to space."),
        m("wordwood.q2.04", "text", "The ferr◎y leaves at no▮on.", "ge lands on the end of the previous word."),
        m("wordwood.q2.05", "text", "▮Ask the ferryman (politely) about the tide◎.", "E jumps to the end of a WORD, punctuation included."),
        m("wordwood.q2.06", "lua", "local opts = {\n  ▮timeout = 30,\n  retries = ◎3,\n}", "Down a line, then hop."),
      },
    },
    {
      name = "Old Growth Grove",
      motions = ALL,
      counts = true,
      talk = {
        "Old growth. Long lines, longer branches.",
        "Counts work here too: 5w hops five words in two keys. Count first, then jump.",
      },
      teach = {
        keys = { { "3w", "3 words" }, { "2B", "2 WORDs back" }, { "4e", "4 ends" } },
        hands = "Count with your eyes and type with your fingers. Don't count out loud, the trees are listening.",
        job = "Reach each mark in about two keys.",
      },
      challenges = {
        m("wordwood.q3.01", "text", "▮Every morning the baker counts her loaves twice, just to ◎be sure.", "Count the words, commas included."),
        m("wordwood.q3.02", "text", "The village clock runs four minutes fast, and ◎nobody fixes ▮it.", "A count works backwards too: 3b."),
        m("wordwood.q3.03", "typescript", 'export function ▮formatPrice(amount: number, currency = "EUR"): ◎string {', "Count the WORDs with W."),
        m("wordwood.q3.04", "text", "▮The scribe sharpened his quill\nand sighed at the blank ◎page.", "Counts carry across lines."),
        m("wordwood.q3.05", "lua", '▮vim.keymap.set("n", "<leader>w", "<cmd>write<cr>", { ◎desc = "Save" })', "WORDs are faster across punctuation soup."),
        m("wordwood.q3.06", "text", "Three crows argued about a shiny button until the ◎wind took i▮t.", "Back by WORDs, with a count."),
      },
    },
    {
      name = "Mosslight Glade",
      kind = "practice",
      optional = true,
      motions = ALL,
      counts = true,
      talk = {
        "The glade is quiet. A good place to practise without anyone judging your hops. Except me. Hoo.",
        "Two or three marks per passage. Pick the smallest jump that gets you there.",
      },
      teach = {
        keys = { { "w", "" }, { "b", "" }, { "e", "" }, { "W", "" }, { "B", "" }, { "E", "" }, { "3w", "" } },
        hands = "Right pinky on Shift for capitals. Don't look down.",
        job = "Collect every mark in each passage, in order.",
      },
      challenges = {
        m("wordwood.q4.01", "text", "▮The road out of the village ◎climbs a gentle hill.\nAt the top there is a ◎bench, a view, and usually a goat.", "Words along the line, then a count."),
        m("wordwood.q4.02", "text", "▮Fishmongers shout, children ◎chase pigeons, and nobody hurries.\nBy noon the square smells of oranges and warm ◎bread.", "e and E land on ends."),
        m("wordwood.q4.03", "typescript", "▮const user = await db.users.◎findById(id);\nif (!user) throw new ◎NotFoundError(id);", "W for big jumps, w for the small ones."),
        m("wordwood.q4.04", "text", "Our boat was small, our oars were ◎mismatched, and the lake was calm.\nWe rowed in circles for an hour before anyone ◎admitte▮d it.", "Backwards: b, B and ge."),
        m("wordwood.q4.05", "lua", "▮local function greet(name)\n  return \"Hello, \" .. ◎name .. \"!\"\n◎end", "Counts cross lines."),
        m("wordwood.q4.06", "text", "▮Winter came early that year, and the ◎river froze in a night.\nThe children skated, the ◎elders complained, and the dogs ◎barked.", "Three marks. Plan the route."),
      },
    },
    {
      name = "The Rootways",
      kind = "mixed",
      optional = true,
      motions = MIXED,
      counts = true,
      talk = {
        "Down in the Rootways, h j k l are allowed again. Mix them with word hops.",
        "Lines with j and k, words with w and e, one letter with h or l. Whatever is shortest wins.",
      },
      teach = {
        keys = { { "j", "↓" }, { "k", "↑" }, { "w", "" }, { "e", "" }, { "W", "" }, { "4j", "" } },
        hands = "Right hand on j k, left hand on w e b. They take turns.",
        job = "Collect the marks across several lines.",
      },
      challenges = {
        m("wordwood.q5.01", "text", "▮The archive keeps every letter\nthe town has ever received.\nMost are about the ◎weather.", "Lines first, then words.", { letters = true }),
        m("wordwood.q5.02", "typescript", "▮function sum(xs: number[]) {\n  let total = 0;\n  for (const x of xs) total += ◎x;\n  return ◎total;\n}", "j keeps your column. Then hop.", { letters = true }),
        m("wordwood.q5.03", "text", "Snow fell softly on the rooftops\nand on the ◎sleeping cat.\nThe minstrel knew six ▮songs.", "Up with k, then words.", { letters = true }),
        m("wordwood.q5.04", "lua", "▮local M = {}\n\nfunction M.setup(opts)\n  M.config = ◎opts or {}\nend\n\nreturn ◎M", "Counts on j, then w or e.", { letters = true }),
        m("wordwood.q5.05", "text", "▮A heron stood in the shallows,\nperfectly still, judging ◎everyone.\nThe wind carried the smell of ◎pine.", "Two marks, two lines.", { letters = true }),
        m("wordwood.q5.06", "typescript", "type Config = {\n  port: number;\n  host: ◎string;\n  ▮debug: boolean;\n};", "Sometimes one l beats a word hop.", { letters = true }),
      },
    },
  },
  side_talk = "Hoo. The trees rearranged their words again. Fresh sentences, same hops.",
  side_teach = {
    keys = { { "w", "" }, { "b", "" }, { "e", "" }, { "ge", "" }, { "W", "" }, { "B", "" }, { "E", "" }, { "3w", "" } },
    hands = "Left hand hops, right hand on j k.",
    job = "Five fresh passages. Beat par for the bonus.",
  },
  side = function(rand)
    local list = {}
    for i = 1, 5 do
      list[i] = gen.retry(10, function()
        local lines = gen.sample(rand, prose.sentences, rand(1, 2))
        local targets, at = {}, { 1, 0 }
        for _ = 1, rand(1, 2) do
          local r = rand(1, #lines)
          local cols = rand(1, 2) == 1 and gen.word_starts(lines[r]) or gen.word_ends(lines[r])
          local c = cols[rand(1, #cols)]
          if not (r == at[1] and c == at[2]) then
            targets[#targets + 1] = { r, c }
            at = { r, c }
          end
        end
        if #targets == 0 then
          return nil
        end
        return gen.move({
          id = "wordwood.side." .. i,
          lines = lines,
          cursor = { 1, 0 },
          targets = targets,
          motions = ALL,
          counts = true,
          forbid = NO_LETTERS,
          hint = "w b e ge for words, W B E for WORDs, counts for long hops.",
        })
      end)
    end
    return list
  end,
  boss = {
    name = "Gnarlroot, the Tangled",
    counts = true,
    motions = ALL,
    talk = {
      "Gnarlroot has tangled six marks into one long passage.",
      "You have sixty seconds. Count your lines with j, then hop along by words. Hoo-ever you like.",
    },
    teach = {
      keys = { { "w", "" }, { "e", "" }, { "W", "" }, { "E", "" }, { "j", "" }, { "5j", "" } },
      hands = "Remember: j and k keep your column.",
      job = "Hit all 6 marks in 60 seconds.",
    },
    challenge = m(
      "wordwood.boss",
      "text",
      [[
▮The lighthouse keeper writes letters to ships that never answer.
She signs each one with a ◎drawing of the lamp, and seals it with wax.
On stormy nights she writes two, sometimes ◎three.
The postman, who delivers by boat when the road floods,
has never once ◎complained about the extra weight.
He says the letters are light, but the ◎words are heavy.
Last spring a ship finally wrote ◎back.
It said: thank you for the light. We saw it every ◎night.]],
      "j and k keep your column. Count the lines, then hop by words.",
      { time_limit = 60 }
    ),
  },
}
