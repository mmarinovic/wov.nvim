local M = {}

M.config = {}

function M.setup(opts)
  M.config = vim.tbl_deep_extend("force", M.config, opts or {})
end

local content = function()
  return require("wov.content")
end

local function zone_ctx(zone, title)
  return { title = title, goal = zone.goal, forbid = zone.forbid, glyph = zone.glyph, glyph_next = zone.glyph_next }
end

--- Items for one quest of a zone, shuffled.
function M.quest_items(zone, qi)
  local q = zone.quests[qi]
  local title = string.format("%s · %s", zone.name, q.name)
  local items = {}
  for _, ch in ipairs(require("wov.util").shuffle(q.challenges)) do
    items[#items + 1] = { challenge = ch, ctx = zone_ctx(zone, title), zone = zone.id, quest = qi }
  end
  return items, title
end

function M.play(zone_q, quest)
  local zone = content().find(zone_q)
  if not zone then
    return vim.notify("WoV: unknown zone " .. tostring(zone_q), vim.log.levels.WARN)
  end
  local qi = tonumber(quest) or 1
  if not zone.quests[qi] then
    return vim.notify("WoV: " .. zone.name .. " has no quest " .. qi, vim.log.levels.WARN)
  end
  local items, title = M.quest_items(zone, qi)
  require("wov.session").start(items, {
    title = title,
    intro = {
      { { "  " .. zone.name, "WovZone" }, { "  ·  quest " .. qi, "WovMuted" } },
      { { "  " .. zone.quests[qi].name, "WovTitle" } },
      "",
      { { "  " .. zone.quests[qi].intro } },
    },
    on_exit = function()
      M.map()
    end,
  })
end

function M.boss(zone_q)
  local zone = content().find(zone_q)
  if not zone then
    return vim.notify("WoV: unknown zone " .. tostring(zone_q), vim.log.levels.WARN)
  end
  local title = string.format("%s · Boss: %s", zone.name, zone.boss.name)
  require("wov.session").start({
    { challenge = zone.boss.challenge, ctx = zone_ctx(zone, title), zone = zone.id, quest = "boss" },
  }, {
    title = title,
    intro = {
      { { "  ☠ " .. zone.boss.name, "WovBad" } },
      "",
      { { "  " .. zone.boss.intro } },
    },
    on_exit = function()
      M.map()
    end,
  })
end

--- Temporary picker until the world map lands.
function M.map()
  local entries = {}
  for _, z in ipairs(content().zones()) do
    for qi, q in ipairs(z.quests) do
      entries[#entries + 1] = { label = string.format("%d. %s · %s", z.num, z.name, q.name), zone = z.id, quest = qi }
    end
    entries[#entries + 1] = { label = string.format("%d. %s · ☠ %s", z.num, z.name, z.boss.name), zone = z.id, boss = true }
  end
  vim.ui.select(entries, {
    prompt = "World of Vim",
    format_item = function(e)
      return e.label
    end,
  }, function(e)
    if not e then
      return
    end
    if e.boss then
      M.boss(e.zone)
    else
      M.play(e.zone, e.quest)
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
  quit = function()
    require("wov.session").quit(false)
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
    return vim.notify("WoV: unknown command " .. sub, vim.log.levels.WARN)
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
