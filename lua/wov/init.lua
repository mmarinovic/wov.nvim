local M = {}

---@class wov.Config
---@field strict? boolean|{ block?: boolean } turn strict mode on at setup
M.config = {}

function M.setup(opts)
  M.config = vim.tbl_deep_extend("force", M.config, opts or {})
  local strict_opts = type(M.config.strict) == "table" and M.config.strict or {}
  local saved = require("wov.progress").get().strict
  if M.config.strict or saved then
    require("wov.strict").enable(strict_opts)
  end
  require("wov.endgame").setup()
end

--- The endgame: expeditions, the Forge and raids.
function M.endgame()
  require("wov.endgame").open(M.map)
end

local function content()
  return require("wov.content")
end
local function world()
  return require("wov.world")
end

local function zone_ctx(zone, title)
  return {
    title = title,
    goal = zone.goal,
    forbid = zone.forbid,
    forbid_notes = zone.forbid_notes,
    glyph = zone.glyph,
    glyph_next = zone.glyph_next,
    scenery = zone.scenery,
    skills = zone.skills,
  }
end

local function notify(msg)
  vim.notify("WoV: " .. msg, vim.log.levels.WARN)
end

--- Items for one quest of a zone, shuffled.
function M.quest_items(zone, qi)
  local q = zone.quests[qi]
  local title = string.format("%s · %s", zone.name, q.name)
  local util = require("wov.util")
  -- Quests with a generator get new challenges on every visit.
  local list = q.fresh and q.fresh(util.rng(os.time() + math.random(1, 1e6))) or util.shuffle(q.challenges)
  local items = {}
  for _, ch in ipairs(list) do
    items[#items + 1] = { challenge = ch, ctx = zone_ctx(zone, title), zone = zone.id, quest = qi }
  end
  return items, title
end

local function reward_text(n, zone, boss)
  local per = 10 + 2 * zone.num
  local max = math.floor(per * 1.75) + 5
  if boss then
    return string.format("A boss fight · up to 3 ★ · about %d xp · opens the next zone", max * 5)
  end
  return string.format("%d challenges · up to %d ★ · about %d xp", n, n * 3, n * max)
end

--- Start a quest right away (no dialogue).
function M.start_quest(zone, qi)
  local items, title = M.quest_items(zone, qi)
  -- Walk on to the next learn quest, or to the boss after the last one.
  local nxt
  for i = qi + 1, #zone.quests do
    if not zone.quests[i].optional then
      nxt = i
      break
    end
  end
  if not nxt and zone.quests[qi].optional and qi < #zone.quests then
    nxt = qi + 1
  end
  require("wov.session").start(items, {
    title = title,
    on_result = world().on_result,
    on_complete = function()
      return world().on_quest_complete(zone, qi)
    end,
    continue_label = nxt and ("walk on to " .. zone.quests[nxt].name) or ("face " .. zone.boss.name),
    on_continue = function()
      if nxt then
        M.talk(zone, nxt)
      else
        M.talk(zone, "boss")
      end
    end,
    on_exit = M.map,
  })
end

function M.start_boss(zone)
  local title = string.format("%s · ☠ %s", zone.name, zone.boss.name)
  require("wov.session").start({
    { challenge = zone.boss.fresh and zone.boss.fresh(require("wov.util").rng(os.time() + math.random(1, 1e6)))
      or zone.boss.challenge, ctx = zone_ctx(zone, title), zone = zone.id, quest = "boss" },
  }, {
    title = title,
    on_result = world().on_result,
    on_exit = M.map,
  })
end

--- Fresh generated challenges for a zone whose boss has fallen.
function M.side(zone)
  if not zone.side then
    return notify(zone.name .. " has no side quests yet")
  end
  if not world().boss_beaten(zone) then
    return notify("side quests open after you defeat " .. zone.boss.name)
  end
  local util = require("wov.util")
  local seed = os.time() + math.random(1, 1e6)
  local challenges = zone.side(util.rng(seed))
  local title = zone.name .. " · side quest"
  require("wov.ui.dialog").show({
    giver = zone.giver or { name = zone.name, portrait = {} },
    pages = { zone.side_talk or "Back again? Fresh trouble, same keys. I never run out." },
    offer = {
      title = "Side quest",
      subtitle = zone.name .. " · freshly generated",
      teach = zone.side_teach or { keys = {}, hands = "You know this.", job = "Clear the challenges, beat par." },
      reward = reward_text(#challenges, zone, false),
    },
    on_accept = function()
      local items = {}
      for _, ch in ipairs(challenges) do
        items[#items + 1] = { challenge = ch, ctx = zone_ctx(zone, title), zone = zone.id, quest = "side", side = true }
      end
      require("wov.session").start(items, {
        title = title,
        on_result = world().on_result,
        continue_label = "another side quest",
        on_continue = function()
          M.side(zone)
        end,
        on_exit = M.map,
      })
    end,
    on_decline = M.map,
  })
end

local COACH = {
  name = "Coach Marlow",
  portrait = {
    "   _____   ",
    "  [_____]  ",
    "  ( -_- )  ",
    "  /| ⏱ |\\  ",
    "   /   \\   ",
  },
}

--- The daily quest: five challenges from your weakest spots.
function M.daily()
  local daily = require("wov.daily")
  local entries, state = daily.today(function(z)
    return world().zone_unlocked(z)
  end)
  if #entries == 0 then
    return notify("nothing to practise yet. Play a quest first.")
  end
  local names = {}
  for _, e in ipairs(entries) do
    local q = e.zone.quests[e.quest]
    names[#names + 1] = q and q.name or e.zone.name
  end
  local streak = require("wov.progress").get().streak.count or 0
  require("wov.ui.dialog").show({
    giver = COACH,
    pages = {
      state.done and "You already did today's drills. Again? I admire that. Same five, no bonus."
        or "Every day, five drills. I pick the ones you're slowest or worst at. That's the job.",
      streak > 1 and string.format("You're on a %d-day streak. Don't break it now.", streak)
        or "Come back tomorrow and it becomes a streak. Streaks are how this sticks.",
      "Today: " .. table.concat(vim.fn.uniq(vim.fn.sort(names)), ", ") .. ".",
    },
    offer = {
      title = "Daily drills",
      subtitle = "Daily quest · " .. state.day,
      teach = {
        keys = {},
        hands = "Same as always: home row, eyes up.",
        job = "Clear all five. Beat par where you can.",
      },
      reward = state.done and "XP as usual" or "XP as usual, plus 50 xp for clearing all five",
    },
    on_accept = function()
      local items = {}
      for _, e in ipairs(entries) do
        items[#items + 1] = {
          challenge = e.challenge,
          ctx = zone_ctx(e.zone, "Daily · " .. e.zone.name),
          zone = e.zone.id,
          quest = e.quest,
        }
      end
      require("wov.session").start(items, {
        title = "Daily quest",
        on_result = world().on_result,
        on_complete = function(results)
          local p = require("wov.progress")
          local d = p.get()
          for _, r in pairs(results) do
            if not r.res.success then
              return {}
            end
          end
          if d.daily.done then
            return {}
          end
          d.daily.done = true
          d.xp = d.xp + 50
          p.save()
          return { { { "  ✦ ", "WovStar" }, { "Daily bonus +50 xp", "WovXpFull" } } }
        end,
        on_exit = M.map,
      })
    end,
    on_decline = M.map,
  })
end

--- The Arena: golf holes, fewest keys wins.
function M.arena(which)
  local arena = require("wov.arena")
  local progress = require("wov.progress")
  local function start(holes, title)
    local items = {}
    for _, ch in ipairs(holes) do
      items[#items + 1] = {
        challenge = ch,
        ctx = { title = "Arena · " .. ch.name, goal = "Make yours match. Fewest keys wins." },
        quest = "arena",
      }
    end
    require("wov.session").start(items, { title = title, on_result = world().on_result, on_exit = M.map })
  end
  if which == "random" then
    return start(vim.list_slice(require("wov.util").shuffle(arena.holes), 1, 5), "Arena · five random holes")
  end
  local cs = progress.get().challenges
  local entries = { { label = "⚂ Five random holes", random = true } }
  for _, ch in ipairs(arena.holes) do
    local c = cs[ch.id]
    local best = c and c.best_keys
    entries[#entries + 1] = {
      label = string.format(
        "%-24s par %-3d %s",
        ch.name,
        ch.par,
        best and string.format("best %d%s", best, best < ch.par and "  ✦ beat par!" or "") or "not played"
      ),
      ch = ch,
    }
  end
  vim.ui.select(entries, {
    prompt = "The Arena: fewest keys wins",
    format_item = function(e)
      return e.label
    end,
  }, function(e)
    if not e then
      return
    end
    if e.random then
      M.arena("random")
    else
      start({ e.ch }, "Arena · " .. e.ch.name)
    end
  end)
end

function M.strict()
  local s = M.config.strict
  require("wov.strict").toggle(type(s) == "table" and s or {})
end

function M.log()
  require("wov.ui.log").open(M.map)
end

--- Talk to the zone's quest giver, then accept (or not) the quest.
---@param at integer|"boss"
function M.talk(zone, at)
  local boss = at == "boss"
  if boss and not world().boss_open(zone) then
    return notify(string.format("finish %s's learn quests before facing %s", zone.name, zone.boss.name))
  end
  local q = boss and zone.boss or zone.quests[at]
  require("wov.ui.dialog").show({
    giver = zone.giver or { name = zone.name, portrait = {} },
    pages = q.talk or {},
    offer = {
      title = boss and ("☠ " .. zone.boss.name) or q.name,
      subtitle = boss and (zone.name .. " · boss")
        or string.format(
          "%s · quest %d of %d%s",
          zone.name,
          at,
          #zone.quests,
          q.optional and (" · " .. (q.kind or "optional") .. ", optional") or ""
        ),
      teach = q.teach or {},
      reward = reward_text(boss and 1 or #q.challenges, zone, boss),
    },
    on_accept = function()
      if boss then
        M.start_boss(zone)
      else
        M.start_quest(zone, at)
      end
    end,
    on_decline = M.map,
  })
end

local function find_unlocked(zone_q)
  local zone = content().find(zone_q)
  if not zone then
    notify("unknown zone " .. tostring(zone_q))
    return nil
  end
  if not world().zone_unlocked(zone) then
    local prev = content().get(content().order[zone.num - 1])
    notify(string.format("%s is locked. Defeat %s first.", zone.name, prev.boss.name))
    return nil
  end
  return zone
end

function M.play(zone_q, quest)
  local zone = find_unlocked(zone_q)
  if not zone then
    return
  end
  local qi = tonumber(quest) or world().next_quest(zone)
  if not qi then
    return M.talk(zone, "boss")
  end
  if not zone.quests[qi] then
    return notify(zone.name .. " has no quest " .. qi)
  end
  M.talk(zone, qi)
end

function M.boss(zone_q)
  local zone = find_unlocked(zone_q)
  if zone then
    M.talk(zone, "boss")
  end
end

function M.map()
  -- From inside a game, :WoV leaves the game and goes back to the map.
  local session = require("wov.session")
  if session.active() then
    session.quit(false)
    vim.schedule(M.map)
    return
  end
  require("wov.ui.map").open({
    daily = M.daily,
    log = M.log,
    arena = M.arena,
    side = M.side,
    quest = M.talk,
    endgame = M.endgame,
    boss = function(zone)
      M.talk(zone, "boss")
    end,
  })
end

function M.reset()
  vim.ui.input({ prompt = "Reset all World of Vim progress? Type yes: " }, function(answer)
    if answer == "yes" then
      require("wov.progress").reset()
      vim.notify("WoV: progress reset. Back to the forest edge.")
    end
  end)
end

M.subcommands = {
  play = function(args)
    M.play(args[1], args[2])
  end,
  boss = function(args)
    M.boss(args[1])
  end,
  map = M.map,
  daily = M.daily,
  log = M.log,
  endgame = M.endgame,
  arena = function(args)
    M.arena(args[1])
  end,
  strict = M.strict,
  reset = M.reset,
  quit = function()
    require("wov.session").quit(false)
  end,
  -- Pick up code changes without restarting Neovim (for development).
  reload = function()
    pcall(function()
      require("wov.session").quit(false)
    end)
    local config = M.config
    for name in pairs(package.loaded) do
      if name == "wov" or name:match("^wov%.") then
        package.loaded[name] = nil
      end
    end
    require("wov").setup(config)
    vim.notify("WoV: reloaded")
  end,
}

function M.command(opts)
  local args = opts.fargs
  local sub = table.remove(args, 1)
  if not sub then
    return M.map()
  end
  local fn = M.subcommands[sub]
  if not fn then
    return notify("unknown command " .. sub)
  end
  fn(args)
end

function M.complete(arglead, line)
  local words = vim.split(line, "%s+", { trimempty = true })
  local n = #words + (line:sub(-1) == " " and 1 or 0)
  local out = {}
  if n <= 2 then
    out = vim.tbl_keys(M.subcommands)
  elseif n == 3 and (words[2] == "play" or words[2] == "boss") then
    out = vim.deepcopy(content().order)
  end
  table.sort(out)
  return vim.tbl_filter(function(s)
    return s:find(arglead, 1, true) == 1
  end, out)
end

return M
