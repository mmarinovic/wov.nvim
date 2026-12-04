-- The result card shown after each challenge.

local float = require("wov.ui.float")
local util = require("wov.util")

local M = {}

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

---@param info { ch: wov.Challenge, res: table, stars: integer, xp?: integer, title?: string, extra?: wov.Line[], last?: boolean }
---@param handlers { next: function, retry: function, quit: function }
function M.show(info, handlers)
  local ch, res = info.ch, info.res
  local lines = {}
  local function add(l)
    lines[#lines + 1] = l
  end
  add("")
  if res.success then
    local pick = info.stars >= 2 and cheers or nudges
    add({ { "  ✦ ", "WovStar" }, { "Cleared", "WovTitle" }, { "  " .. pick[math.random(#pick)], "WovMuted" } })
  else
    add({ { "  ✗ ", "WovBad" }, { res.reason or "Failed", "WovBad" } })
  end
  add("")
  local stars = { { "  " } }
  vim.list_extend(stars, M.stars_chunks(info.stars))
  add(stars)
  add("")
  add({
    { "  keys   ", "WovMuted" },
    { tostring(res.keys), res.keys <= ch.par and "WovGood" or "WovBad" },
    { " / par " .. ch.par, "WovMuted" },
  })
  add({ { "  time   ", "WovMuted" }, { util.fmt_time(res.time) } })
  if info.xp then
    add({ { "  xp     ", "WovMuted" }, { "+" .. info.xp, "WovXpFull" } })
  end
  add("")
  add({ { "  one way  ", "WovMuted" }, { util.join(ch.solution), "WovKey" } })
  if ch.hint and (not res.success or res.keys > ch.par + math.max(2, math.floor(ch.par / 2))) then
    add({ { "  hint     ", "WovMuted" }, { ch.hint } })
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
    { "q", "WovKey" },
    { " map  ", "WovMuted" },
  }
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
  return float.open(lines, {
    title = info.title,
    width = 40,
    keys = {
      ["<CR>"] = act(handlers.next),
      ["<Space>"] = act(handlers.next),
      r = act(handlers.retry),
      q = act(handlers.quit),
      ["<Esc>"] = act(handlers.quit),
    },
  })
end

return M
