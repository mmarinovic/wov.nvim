-- Quest flow, menus, and session wiring.

local content = require("wov.content")
local dialog = require("wov.ui.dialog")
local session = require("wov.session")
local util = require("wov.util")
local world = require("wov.progression.world")
local xp = require("wov.progression.xp")

local M = {}

local function notify(msg)
  vim.notify("WoV: " .. msg, vim.log.levels.WARN)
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

local function reward_text(n, zone, boss)
  local max = xp.award({ zone_num = zone.num, stars = 3, first_try = true, boss = boss })
  if boss then
    return string.format("A boss fight · up to 3 ★ · about %d xp · opens the next zone", max)
  end
  return string.format("%d challenges · up to %d ★ · about %d xp", n, n * 3, n * max)
end

local function launch(items, opts)
  session.start(
    items,
    vim.tbl_extend("keep", opts, {
      on_result = world.on_result,
      on_exit = M.map,
    })
  )
end

local function find_unlocked(zone_q)
  local zone = content.find(zone_q)
  if not zone then
    notify("unknown zone " .. tostring(zone_q))
    return nil
  end
  if not world.zone_unlocked(zone) then
    local prev = assert(content.get(content.order[zone.num - 1]), "zone 1 is never locked")
    notify(string.format("%s is locked. Defeat %s first.", zone.name, prev.boss.name))
    return nil
  end
  return zone
end

--- Items for one quest of a zone, shuffled (or freshly generated).
function M.quest_items(zone, qi)
  local q = zone.quests[qi]
  local title = string.format("%s · %s", zone.name, q.name)
  local list = q.fresh and q.fresh(util.fresh_rng()) or util.shuffle(q.challenges)
  local items = {}
  for _, ch in ipairs(list) do
    items[#items + 1] = { challenge = ch, ctx = zone_ctx(zone, title), zone = zone.id, quest = qi }
  end
  return items, title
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
  launch(items, {
    title = title,
    on_complete = function()
      return world.on_quest_complete(zone, qi)
    end,
    continue_label = nxt and ("walk on to " .. zone.quests[nxt].name) or ("face " .. zone.boss.name),
    on_continue = function()
      M.talk(zone, nxt or "boss")
    end,
  })
end

function M.start_boss(zone)
  local title = string.format("%s · ☠ %s", zone.name, zone.boss.name)
  local ch = zone.boss.fresh and zone.boss.fresh(util.fresh_rng()) or zone.boss.challenge
  launch({ { challenge = ch, ctx = zone_ctx(zone, title), zone = zone.id, quest = "boss" } }, { title = title })
end

--- Talk to the zone's quest giver, then accept (or decline) the quest.
---@param at integer|"boss"
function M.talk(zone, at)
  local boss = at == "boss"
  if boss and not world.boss_open(zone) then
    return notify(string.format("finish %s's learn quests before facing %s", zone.name, zone.boss.name))
  end
  local q = boss and zone.boss or zone.quests[at]
  dialog.show({
    giver = zone.giver or { name = zone.name, portrait = {} },
    pages = q.talk or {},
    offer = {
      title = boss and ("☠ " .. zone.boss.name) or q.name,
      subtitle = boss and (zone.name .. " · boss") or string.format(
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

--- Fresh generated challenges for a zone whose boss has fallen.
function M.side(zone)
  if not zone.side then
    return notify(zone.name .. " has no side quests yet")
  end
  if not world.boss_beaten(zone) then
    return notify("side quests open after you defeat " .. zone.boss.name)
  end
  local challenges = zone.side(util.fresh_rng())
  local title = zone.name .. " · side quest"
  dialog.show({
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
      launch(items, {
        title = title,
        continue_label = "another side quest",
        on_continue = function()
          M.side(zone)
        end,
      })
    end,
    on_decline = M.map,
  })
end

--- A tour of move challenges through code you already have: `src` from
--- teach/here.source. No XP and nothing recorded: it's practice on your
--- terms, and the scores would not compare with the zones' anyway.
local function here_tour(src)
  local here = require("wov.teach.here")
  local tour = here.tour(src, util.fresh_rng())
  if #tour == 0 then
    return notify("no good landing spots here. Try another part of the file.")
  end
  local title = "Your code · " .. src.name
  local items = {}
  for _, ch in ipairs(tour) do
    items[#items + 1] = {
      challenge = ch,
      ctx = { title = title, goal = ch.goal, skills = here.SKILLS },
    }
  end
  launch(items, {
    title = title,
    on_result = function()
      return {}
    end,
    on_exit = function() end,
    quit_label = "done",
    continue_label = "another tour of this code",
    on_continue = function()
      here_tour(src)
    end,
  })
end

--- Practise motions on the code around your cursor (:WoV here).
function M.here()
  local buf = vim.api.nvim_get_current_buf()
  if vim.b[buf].wov then
    return notify("open one of your own files first, then :WoV here")
  end
  local src, problem = require("wov.teach.here").source(buf, vim.api.nvim_win_get_cursor(0)[1])
  if not src then
    return notify(problem or "nothing to practise on here")
  end
  here_tour(src)
end

--- The daily quest: five challenges from your weakest spots.
function M.daily()
  local daily = require("wov.progression.daily")
  local entries, state = daily.today(world.zone_unlocked)
  if #entries == 0 then
    return notify("nothing to practise yet. Play a quest first.")
  end
  local names = {}
  for _, e in ipairs(entries) do
    local q = e.zone.quests[e.quest]
    names[#names + 1] = q and q.name or e.zone.name
  end
  local streak = require("wov.progression.progress").get().streak.count or 0
  dialog.show({
    giver = daily.COACH,
    pages = {
      state.done and "You already did today's drills. Again? I admire that. Same five, no bonus."
        or "Every day, five drills. I pick the ones you're slowest or worst at. That's the job.",
      streak > 1 and string.format("You're on a %d-day streak. Don't break it now.", streak)
        or "Come back tomorrow and it becomes a streak. Streaks are how this sticks.",
      "Today: " .. table.concat(util.uniq_sorted(names), ", ") .. ".",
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
      launch(items, { title = "Daily quest", on_complete = daily.complete })
    end,
    on_decline = M.map,
  })
end

--- The Arena: golf holes, fewest keys wins.
function M.arena(which)
  local arena = require("wov.content.arena")
  local function start(holes, title)
    local items = {}
    for _, ch in ipairs(holes) do
      items[#items + 1] = {
        challenge = ch,
        ctx = { title = "Arena · " .. ch.name, goal = "Make yours match. Fewest keys wins." },
        quest = "arena",
      }
    end
    launch(items, { title = title })
  end
  if which == "random" then
    return start(vim.list_slice(util.shuffle(arena.holes), 1, 5), "Arena · five random holes")
  end
  local cs = require("wov.progression.progress").get().challenges
  local entries = { { label = "⚂ Five random holes", random = true } }
  for _, ch in ipairs(arena.holes) do
    local best = cs[ch.id] and cs[ch.id].best_keys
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

function M.play(zone_q, quest)
  local zone = find_unlocked(zone_q)
  if not zone then
    return
  end
  local qi = tonumber(quest) or world.next_quest(zone)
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

function M.log()
  require("wov.ui.log").open(M.map)
end

function M.endgame()
  require("wov.endgame").open(M.map)
end

function M.map()
  -- From inside a game, :WoV leaves the game and goes back to the map.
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

return M
