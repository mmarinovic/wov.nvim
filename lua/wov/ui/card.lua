-- The result card shown after each challenge.

local coach = require("wov.teach.coach")
local explain = require("wov.teach.explain")
local float = require("wov.ui.float")
local util = require("wov.util")

local M = {}

M.WIDTH = 52
local INNER = M.WIDTH - 4 -- two cells of margin each side
local PAR_ROWS = 6

--- What the coach saw in your run, one finding per line.
---@param res table the run result, with its key log
---@param ch wov.Challenge
---@return wov.Line[]
function M.coach_lines(res, ch)
  local out = {}
  for _, f in ipairs(coach.analyze(res.log or {}, ch.solution, 3, res.forbidden)) do
    local line = { { "  " } }
    local used = 0
    local function put(text, group)
      line[#line + 1] = { text, group }
      used = used + util.width(text)
    end
    if f.kind == "new" then
      put("try ", "WovMuted")
      put(f.better, "WovKey")
    else
      put(f.you, "WovBad")
      if f.better then
        put(" → ", "WovMuted")
        put(f.better, "WovGood")
      end
      if f.saves then
        put("  −" .. f.saves, "WovGood")
      end
    end
    put("  " .. util.fit(f.why, math.max(8, INNER - used - 2)), "WovMuted")
    out[#out + 1] = line
  end
  if #out == 0 and res.success and res.keys > ch.par then
    out[1] = {
      { "  " },
      { (res.keys - ch.par) .. " keys over par.", "WovMuted" },
      { " w", "WovKey" },
      { " shows how.", "WovMuted" },
    }
  end
  return out
end

--- The par solution, one command per line with what it does.
---@param solution string|string[]
---@param rows? integer at most this many lines
---@return wov.Line[]
function M.par_lines(solution, rows)
  rows = rows or PAR_ROWS
  local steps = explain.group(explain.parse(solution))
  local keyw = 0
  for _, s in ipairs(steps) do
    keyw = math.max(keyw, math.min(util.width(explain.pretty(s.keys)), 12))
  end
  local out = {}
  for n, s in ipairs(steps) do
    if n == rows and #steps > rows then
      out[#out + 1] = {
        { "  … " .. (#steps - rows + 1) .. " more steps.", "WovMuted" },
        { " w", "WovKey" },
        { " watches them all.", "WovMuted" },
      }
      break
    end
    out[#out + 1] = {
      { "  " },
      { util.pad(util.fit(explain.pretty(s.keys), keyw), keyw), "WovKey" },
      { "  " .. util.fit(explain.short(s), INNER - keyw - 2), "WovMuted" },
    }
  end
  return out
end

local cheers = {
  "Clean.",
  "Smooth.",
  "Like a native.",
  "Your pinky thanks you.",
  "Textbook.",
  "The cursor obeys.",
  "Vim nods approvingly.",
  "Efficient. Suspiciously so.",
}
local nudges = {
  "Done. Now do it in fewer keys.",
  "It counts. Barely.",
  "Par is a suggestion. A good one.",
  "You got there. The scenic route.",
}

function M.stars_chunks(n, max)
  max = max or 3
  local out = {}
  for i = 1, max do
    out[#out + 1] = { i <= n and "★" or "☆", i <= n and "WovStar" or "WovStarEmpty" }
  end
  return out
end

---@param info { ch: wov.Challenge, res: table, stars: integer, xp?: integer, title?: string, extra?: wov.Line[], last?: boolean, cheer?: string, quit_label?: string }
---@param handlers { next: function, retry: function, quit: function, watch?: function }
function M.show(info, handlers)
  local ch, res = info.ch, info.res
  local lines = {}
  local function add(l)
    lines[#lines + 1] = l
  end
  add("")
  local head = { { "  " } }
  vim.list_extend(head, M.stars_chunks(info.stars))
  if res.success then
    -- Pick once, so the card reads the same when it comes back after a replay.
    local pick = info.stars >= 2 and cheers or nudges
    info.cheer = info.cheer or pick[math.random(#pick)]
    vim.list_extend(head, { { "  Cleared", "WovTitle" }, { "  " .. info.cheer, "WovMuted" } })
  else
    head[#head + 1] = { "  " .. (res.reason or "Failed"), "WovBad" }
  end
  add(head)
  local score = {
    { "  keys ", "WovMuted" },
    { tostring(res.keys), res.keys <= ch.par and "WovGood" or "WovBad" },
    { " / par " .. ch.par .. "   ", "WovMuted" },
    { "⏱ ", "WovMuted" },
    { util.fmt_time(res.time) },
  }
  if info.xp then
    vim.list_extend(score, { { "   " }, { "+" .. info.xp .. " xp", "WovXpFull" } })
  end
  add(score)
  local tips = M.coach_lines(res, ch)
  if #tips > 0 then
    add("")
    add({ { "  coach", "WovTitle" } })
    vim.list_extend(lines, tips)
  end
  add("")
  add({ { "  par run", "WovTitle" }, { "  " .. ch.par .. " keys", "WovMuted" } })
  vim.list_extend(lines, M.par_lines(ch.solution))
  if ch.hint and (not res.success or res.keys > ch.par + math.max(2, math.floor(ch.par / 2))) then
    add("")
    for _, l in ipairs(util.wrap("hint: " .. ch.hint, INNER)) do
      add({ { "  " .. l, "WovMuted" } })
    end
  end
  for _, l in ipairs(info.extra or {}) do
    add(l)
  end
  add("")
  local nav = {
    { "  " },
    { "⏎", "WovKey" },
    { info.last and " finish   " or " next   ", "WovMuted" },
    { "r", "WovKey" },
    { " retry   ", "WovMuted" },
  }
  if handlers.watch then
    vim.list_extend(nav, { { "w", "WovKey" }, { " watch par   ", "WovMuted" } })
  end
  vim.list_extend(nav, {
    { "q", "WovKey" },
    { " " .. (info.quit_label or "map") .. "  ", "WovMuted" },
  })
  add(nav)
  add("")

  local acted = false
  local function act(fn)
    return function(close)
      if acted then
        return
      end
      acted = true
      close()
      vim.schedule(fn)
    end
  end
  local keys = {
    ["<CR>"] = act(handlers.next),
    ["<Space>"] = act(handlers.next),
    r = act(handlers.retry),
    q = act(handlers.quit),
    ["<Esc>"] = act(handlers.quit),
  }
  if handlers.watch then
    keys.w = act(handlers.watch)
  end
  return float.open(lines, { title = info.title, width = M.WIDTH, keys = keys })
end

return M
