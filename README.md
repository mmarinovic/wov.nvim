# World of Vim

A Neovim plugin that teaches Vim from zero to expert as a small RPG. You walk through ten
zones, talk to quest givers, clear challenges, earn XP and stars, beat a boss to open the next
zone, and keep your edge sharp with daily drills and golf in the Arena.

Everything happens inside Neovim: floating windows, highlights and virtual text. No Nerd Font
needed and no runtime dependencies. Requires Neovim 0.10 or newer (0.11+ recommended).

## Install

LazyVim, as a local plugin while developing:

```lua
-- ~/.config/nvim/lua/plugins/wov.lua
return { dir = "~/Projects/personal/wov.nvim", cmd = "WoV", opts = {} }
```

Restart Neovim and run `:WoV`.

To have strict mode on from startup (see below), load the plugin early:

```lua
return { dir = "~/Projects/personal/wov.nvim", event = "VeryLazy", opts = { strict = true } }
```

## How it plays

`:WoV` opens the world map:

```
╭──────────────────────────── ⚔ World of Vim ────────────────────────────╮
│  Lv 4  ██████████░░░░░░░░░░░░░░  86/140 xp   ★ 23   3-day streak         │
│  d daily quest   a arena   L quest log                                  │
│  ────────────────────────────────────────────────────────────────────  │
│ ▸  1  Homerow Forest        ★ 41/93     h j k l          ✓ cleared      │
│    2  Wordwood              ★ 12/93     w b e ge W B E   in progress    │
│    3  Findfar Cliffs                                     locked         │
│  ────────────────────────────────────────────────────────────────────  │
│  Wordwood                                                              │
│  Story      Deeper in, every tree is a word...                         │
│  Trail      ✓ Sapling Path ─ ◉ Undergrowth ─ ○ Old Growth Grove ─ …     │
│  ⏎ talk to Wexley the Owl   1-5 replay quest   b boss   q close        │
╰────────────────────────────────────────────────────────────────────────╯
```

Press Enter to talk to the zone's quest giver. They explain what you are about to learn, then
offer the quest:

```
     /\       Forester Hollis
    /__\
   ( ●‿● )    Ah, you're awake. Arrow keys? You won't need them.
   /|♣ |\     They don't work in this forest anyway.
    /  \                                            ⏎ continue

  ⚑ QUEST  The Forest Edge
  ◉ Forest Edge ─ ○ Mossy Trail ─ ○ Counting Stones ─ ☠ Hollow Stag
              ┌───┐ ┌───┐ ┌───┐ ┌───┐
  You learn   │ h │ │ j │ │ k │ │ l │
              └───┘ └───┘ └───┘ └───┘
                ←     ↓     ↑     →
  Hands       Index finger on j (the bump), middle on k, ring on l...
  Your job    Walk onto the glowing ◆. One lantern per clearing.
   a  Accept quest     q Not now
```

Then you play. The bar at the top counts your keys against par and runs the clock:

```
 keys 6/18  ⏱ 0:04.2  ◆ 1/3  ⚔ Homerow Forest · The Forest Edge 1/6
  4 ♣ total(animal: string): number {   ◇
  3     return this.sightings
  2       .filter((s) => s.animal === animal)   ◆
  1       .reduce((sum, s) => sum + s.count, 0);
31  ♣ }
```

In Homerow Forest the field is a page of real code (60-100 lines of TypeScript or Lua). The
glowing letter is the lantern to reach; ◇ marks the next ones. Par comes from an exact solver
that knows how `j` and `k` clamp to short lines and remember the column you wanted.

There are two kinds of challenge:

- **Move**: reach the highlighted spot (or several, in order).
- **Edit**: make your buffer match the target, shown read-only on the right with the
  differences highlighted live.

After each challenge a card shows keys against par, time, stars, XP, one good solution, and a
hint if you were far over par. `⏎` next, `r` retry, `q` back to the map.

## The world

| # | Zone | You learn |
|---|---|---|
| 1 | Homerow Forest | `h j k l`, counts like `7j`, on pages of real TypeScript and Lua |
| 2 | Wordwood | `w b e ge`, `W B E`, `3w` |
| 3 | Findfar Cliffs | `0 ^ $`, `f F t T`, `; ,` |
| 4 | Insertia | `i a I A o O`, `<Esc>`, insert-mode `Ctrl-w` / `Ctrl-u` |
| 5 | Typo Marshes | `x r`, `dw dd D`, `cw cc C`, `u` / `Ctrl-r` |
| 6 | Bracket Caverns | text objects: `ciw ci" ci( ci{ ci[ dap da( yi"`, `vi{` |
| 7 | Leaping Peaks | `gg G 42G`, `5j 12k`, `%`, `{ }`, `Ctrl-d/u`, `H M L` |
| 8 | Searchlight Harbor | `/ ? n N * #`, `:s`, `:%s/old/new/gc` |
| 9 | Dot Foundry | `.`, counts on operators (`3dw`, `2cc`) |
| 10 | Macro Citadel | `qa … q`, `@a @@ 5@a`, `Ctrl-v` block insert, `V >` |
| ∞ | The Arena | everything: golf holes, fewest keys wins |

Each zone has five quests and a boss:

1. **Learn 1–3**: one new idea at a time.
2. **Practice** (optional): the same keys on new text.
3. **Mixed** (optional): this zone's keys together with everything from earlier zones.
4. **Boss**: one longer challenge with a time limit. It opens once the three learn quests are
   done, and beating it unlocks the next zone.
5. **Side quests**: open after the boss. Freshly generated every time (a solver works out par),
   so there is always more XP to earn.

Practice text is mostly plain prose, with TypeScript and Lua where code matters.

### Progression

- **XP** per challenge: base XP, plus bonuses for reaching par, for speed and for a first-try
  win. Bosses give five times as much; replays give half. **Levels 1–60.**
- **Stars**: ★ finished, ★★ at or under par, ★★★ at or under par and fast.
- **Achievements**: 22 of them, from *First Steps* to *No Arrows Attached*, *Surgeon*,
  *Dot Matrix*, *Macro Mage* and *Daily Grinder*.
- **Daily quest** (`d` on the map): Coach Marlow picks five challenges from your weakest
  spots. Recent stars, keys over par, time and failures count, and spacing brings old weak
  spots back. Clear all five for a bonus and keep your streak.
- **Quest log** (`L` on the map): every zone and quest with stars and best times, your next
  goal, and achievements.

Progress is saved as JSON in `stdpath("data")/wov/progress.json`
(`~/.local/share/nvim/wov/progress.json`).

## Commands

```
:WoV               world map (from inside a quest: leave it and open the map)
:WoV play {zone} [n]   talk to the quest giver for the next (or nth) quest
:WoV boss {zone}   face a zone's boss
:WoV daily         the daily quest
:WoV arena [random]  golf holes, or five random ones
:WoV log           quest log and achievements
:WoV strict        toggle strict mode
:WoV reset         reset progress (asks first)
:WoV quit          leave the current game
:WoV reload        reload the plugin's code (after updating it)
```

On the map: `j`/`k` choose a zone, `⏎` continue, `1`–`5` replay a quest, `b` boss, `s` side
quest, `d` daily, `a` arena, `L` log, `q` close.

## Strict mode

`:WoV strict` works outside the games too. If you press `h j k l` (or an arrow) more than three
times in a row, it suggests a better motion: a relative jump like `5j`, `}` for paragraphs,
`w`/`e`/`f` along a line. With `opts = { strict = { block = true } }`, the extra presses are
also swallowed (Neovim 0.11+). Off by default; the setting is remembered.

## Why the counts are honest under LazyVim

Game buffers are scratch buffers with no filetype, so no LSP, formatter, ftplugin, spell or
wrap kicks in. Syntax highlighting comes from Treesitter, started directly. Completion
(blink.cmp), autopairs, mini.ai, flash on `f`/`t`/`;`/`,`, LazyVim's `H`/`L` buffer switching,
`j`/`k` → `gj`/`gk`, visual `<`/`>` that keep the selection, and insert-mode undo breakpoints
are all switched off for game buffers only, via buffer-local flags and mappings. Options that
change motion results (`ignorecase`, `smartcase`, `whichwrap`, `scrolloff`, `virtualedit`,
`clipboard`, …) are set to stock values while you play and restored when you leave.

Keys are counted with `vim.on_key` from what you actually typed, not what mappings expand to:
`ciw` is 3 keys and `<Esc>` is 1.

## Development

```sh
make test                 # all tests, headless
make test-only F=wordwood # tests whose name contains "wordwood"
make lint                 # luacheck and stylua --check, if installed
```

The most important test replays every challenge (quests, bosses, the Arena, and side quests over
several seeds) from its `solution` keys in a clean headless Neovim. It checks that the result
matches the target, that the solution fits within par, and that the live key counter agrees
with the count.

Authoring a zone: see `lua/wov/content/*.lua` and `lua/wov/dsl.lua`. Write the text with `▮`
for the cursor and `◎` for move targets, then let the solver find optimal paths so par stays
honest:

```sh
nvim --headless -u tests/minimal_init.lua -l scripts/solve.lua wordwood          # report
nvim --headless -u tests/minimal_init.lua -l scripts/solve.lua wordwood --write  # write <zone>_par.lua
```
