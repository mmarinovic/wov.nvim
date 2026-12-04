<div align="center">

<img src="assets/logo.svg" width="160" alt="World of Vim logo: a shield with h j k l keycaps around a glowing lantern">

# World of Vim

**Learn Vim as a small RPG, without leaving Neovim.**

Walk through eleven zones, talk to quest givers, light lanterns with `h j k l`, beat bosses,<br>
earn XP and stars, and keep sharp with daily drills and keystroke golf.

[![CI](https://github.com/mmarinovic/wov.nvim/actions/workflows/ci.yml/badge.svg)](https://github.com/mmarinovic/wov.nvim/actions/workflows/ci.yml)
![Neovim 0.10+](https://img.shields.io/badge/Neovim-0.10%2B-57A143?logo=neovim&logoColor=white)
![Lua](https://img.shields.io/badge/Made%20with-Lua-2C2D72?logo=lua&logoColor=white)
![No dependencies](https://img.shields.io/badge/dependencies-none-e0af68)
![Challenges](https://img.shields.io/badge/challenges-320%20%2B%20endless-7aa2f7)

</div>

<p align="center">
  <img src="assets/game.png" width="860" alt="A Homerow Forest challenge: a page of Lua with a glowing lantern letter, the quest panel in the corner showing lanterns 1 of 4, keys 16 / par 40">
</p>

## Why

You already know *what* Vim can do. The hard part is making it automatic. World of Vim turns
practice into a game with honest scoring: every challenge has a **par** (the fewest keys that
can do it, worked out by a solver), and your keys are counted live. Beat par, beat the clock,
earn three stars.

- **11 zones, 320 challenges**, from `h j k l` to macros, each zone with a quest giver and a boss
- **Real text**: pages of TypeScript, Lua and prose, not toy grids
- **Fair par**: every challenge is replayed in the test suite to prove its par is reachable
- **Endless side quests**, freshly generated, plus a daily quest built from your weak spots
- **The Arena**: keystroke golf, every trick allowed
- **Strict mode** that nudges you off `jjjj` in your everyday editing
- Runs inside Neovim with floats and highlights. No Nerd Font, no dependencies.

## Install

Requires Neovim 0.10 or newer (0.11+ recommended). With
[lazy.nvim](https://github.com/folke/lazy.nvim), LazyVim included:

```lua
-- ~/.config/nvim/lua/plugins/wov.lua
return { "mmarinovic/wov.nvim", cmd = "WoV", opts = {} }
```

Restart Neovim and run `:WoV`. The full manual is `:help wov`, and `:checkhealth wov`
checks your setup.

To have strict mode on from startup, load the plugin early:

```lua
return { "mmarinovic/wov.nvim", event = "VeryLazy", opts = { strict = true } }
```

## How it plays

`:WoV` opens the world map. Pick a zone with `j`/`k`; locked zones open when you beat the
previous zone's boss.

<p align="center">
  <img src="assets/map.png" width="700" alt="The world map: level and XP bar, the zones with stars and status, details of the selected zone and its quest trail">
</p>

Press `⏎` to talk to the zone's quest giver. One window tells you what's going on, your
objective, the keys you'll learn, a tip for your hands and the reward. `a` accepts, `d`
declines.

<p align="center">
  <img src="assets/quest.png" width="600" alt="A quest offer from Forester Hollis: the h j k l keycaps, hand placement tips, the job and the reward">
</p>

Then you play. The quest panel in the corner shows the goal, how many lanterns you have lit,
your keys against par and the clock. There are two kinds of challenge:

- **Move**: walk onto the glowing spot (or several, in order; ◇ marks the next ones).
- **Edit**: make your buffer match the target, shown read-only on the right with the
  differences highlighted live.

After each challenge a card shows keys against par, time, stars, XP, one good solution, and a
hint if you were far over par. `⏎` next, `r` retry, `q` back to the map.

## The world

| # | Zone | You learn |
|---|---|---|
| 1 | Homerow Forest | `h j k l`, counts like `7j`, on pages of real TypeScript and Lua, new lanterns every visit |
| 2 | Wordwood | `w b e ge`, `W B E`, `3w` |
| 3 | Findfar Cliffs | `0 ^ $`, `f F t T`, `; ,` |
| 4 | Insertia | `i a I A o O`, `<Esc>`, insert-mode `Ctrl-w` / `Ctrl-u` |
| 5 | Typo Marshes | `x r`, `dw dd D`, `cw cc C`, `u` / `Ctrl-r` |
| 6 | Bracket Caverns | text objects: `ciw ci" ci( ci{ ci[ dap da( yi"`, `vi{` |
| 7 | Mirror Market | copy and paste `yy yiw p P`, move lines with `dd p`, Visual `v V`, `viwP` |
| 8 | Leaping Peaks | `gg G 42G`, `5j 12k`, `%`, `{ }`, `Ctrl-d/u`, `H M L` |
| 9 | Searchlight Harbor | `/ ? n N * #`, `:s`, `:%s/old/new/gc` |
| 10 | Dot Foundry | `.`, counts on operators (`3dw`, `2cc`) |
| 11 | Macro Citadel | `qa … q`, `@a @@ 5@a`, `Ctrl-v` block insert, `V >` |
| ∞ | The Arena | everything: golf holes, fewest keys wins |

Each zone has five quests and a boss:

1. **Learn 1–3**: one new idea at a time.
2. **Practice** (optional): the same keys on new text.
3. **Mixed** (optional): this zone's keys together with everything from earlier zones.
4. **Boss**: one longer challenge with a time limit. It opens once the three learn quests are
   done, and beating it unlocks the next zone.
5. **Side quests**: open after the boss. Freshly generated every time (a solver works out par),
   so there is always more XP to earn.

Homerow Forest is shorter: two learn quests (walking, then counts) and an optional timed
quest, three pages each. Every visit picks new pages and lays a random number of lanterns on
them, so it never plays the same way twice.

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

## The endgame

Reach level 30 and beat every boss, and `E` on the map opens the endgame: quests for real
work, with XP that takes you on to level 60.

- **Expeditions**: habits played in your own editor. Accept one, close the game, and work as
  usual; it counts in the background (never in game buffers) and pays out when you're done.
  Open 10 files with the picker instead of the tree, 10 `gd` and `Ctrl-o` round trips, 3 LSP
  renames, 50 text objects, 30 dot repeats, 50 counted jumps, a macro replayed 5 times, 3
  substitutions, and 300 moves in a row without an arrow key.
- **The Forge**: build your own Neovim. Write a keymap, set options, add an autocmd and a user
  command, write your first plugin module. Each quest shows the code (`y` copies it), and
  `a` checks that it's really there by asking Neovim. The last one: open a pull request to a
  plugin you use.
- **Raids**: long timed edits on whole files (a TypeScript booking desk, a Lua library),
  using everything from all eleven zones.

Expeditions only count while the plugin is loaded, so load it at startup:

```lua
return { "mmarinovic/wov.nvim", event = "VeryLazy", opts = {} }
```

## Commands

```
:WoV               world map (from inside a quest: leave it and open the map)
:WoV play {zone} [n]   talk to the quest giver for the next (or nth) quest
:WoV boss {zone}   face a zone's boss
:WoV daily         the daily quest
:WoV arena [random]  golf holes, or five random ones
:WoV log           quest log and achievements
:WoV endgame       expeditions, the Forge and raids (after every boss)
:WoV strict        toggle strict mode
:WoV reset         reset progress (asks first)
:WoV quit          leave the current game
:WoV reload        reload the plugin's code (after updating it)
```

On the map: `j`/`k` choose a zone, `⏎` continue, `1`–`5` replay a quest, `b` boss, `s` side
quest, `d` daily, `a` arena, `L` log, `E` endgame, `q` close.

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

To work on a local clone, point lazy.nvim at it, and use `:WoV reload` to pick up changes:

```lua
return { dir = "~/path/to/wov.nvim", cmd = "WoV", opts = {} }
```

```sh
make test                 # all tests, headless
make test-only F=wordwood # tests whose name contains "wordwood"
make lint                 # stylua --check and luacheck
make typecheck            # lua-language-server against Neovim's own API
make check                # all of the above, as CI runs it
make format               # format with stylua
```

The tools: `brew install stylua luacheck lua-language-server`. CI runs the tests on Neovim
0.10, stable and nightly. Challenge data in `lua/wov/content/` is laid out by hand and skipped
by the formatter.

The most important test replays every challenge (quests, bosses, the Arena, and side quests over
several seeds) from its `solution` keys in a clean headless Neovim. It checks that the result
matches the target, that the solution fits within par, and that the live key counter agrees
with the count.

Authoring a zone: see `lua/wov/content/*.lua` and `lua/wov/authoring/dsl.lua`. Write the text with `▮`
for the cursor and `◎` for move targets, then let the solver find optimal paths so par stays
honest:

```sh
nvim --headless -u tests/minimal_init.lua -l scripts/solve.lua wordwood          # report
nvim --headless -u tests/minimal_init.lua -l scripts/solve.lua wordwood --write  # write <zone>_par.lua
```

## License

MIT, see [LICENSE](LICENSE).
