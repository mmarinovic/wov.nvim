-- A play session: a sequence of challenges in a dedicated tab, with a result
-- card after each one.

local card = require("wov.ui.card")
local float = require("wov.ui.float")
local hl = require("wov.ui.hl")
local replay = require("wov.teach.replay")
local runner = require("wov.game.runner")
local scoring = require("wov.progression.scoring")

local M = {}

---@class wov.Item
---@field challenge wov.Challenge
---@field ctx table runner context (title, goal, forbid, glyph)

---@class wov.SessionOpts
---@field title string
---@field on_result? fun(item: wov.Item, res: table, stars: integer): table? returns { xp?, extra? }
---@field on_complete? fun(results: table[]): wov.Line[]? summary lines
---@field on_exit? fun()
---@field continue_label? string
---@field quit_label? string what q on the result card leads to ("map")
---@field on_continue? fun()

---@class wov.SessionState
---@field items wov.Item[]
---@field opts wov.SessionOpts
---@field results table[] one per finished challenge
---@field i integer
---@field game? wov.Game
---@field tab? integer
---@field win? integer

---@type wov.SessionState?
local state = nil

function M.active()
  return state ~= nil
end

local function cleanup()
  local s = state
  if not s then
    return
  end
  state = nil
  if s.game then
    s.game:destroy()
  end
  pcall(vim.api.nvim_del_augroup_by_name, "wov_session")
  if s.tab and vim.api.nvim_tabpage_is_valid(s.tab) then
    if #vim.api.nvim_list_tabpages() > 1 then
      pcall(vim.cmd.tabclose, vim.api.nvim_tabpage_get_number(s.tab))
    end
  end
  return s
end

--- Stop the session and close its tab.
function M.quit(go_map)
  local s = cleanup()
  if s and go_map and s.opts.on_exit then
    vim.schedule(s.opts.on_exit)
  end
end

local function ensure_tab()
  local s = assert(state)
  if s.tab and vim.api.nvim_tabpage_is_valid(s.tab) and vim.api.nvim_win_is_valid(s.win) then
    vim.api.nvim_set_current_tabpage(s.tab)
    vim.api.nvim_set_current_win(s.win)
    return
  end
  vim.cmd("tabnew")
  s.tab = vim.api.nvim_get_current_tabpage()
  s.win = vim.api.nvim_get_current_win()
  vim.bo.bufhidden = "wipe"
  local group = vim.api.nvim_create_augroup("wov_session", { clear = true })
  vim.api.nvim_create_autocmd({ "TabClosed", "WinClosed" }, {
    group = group,
    callback = function()
      vim.schedule(function()
        if state and not (vim.api.nvim_tabpage_is_valid(state.tab) and vim.api.nvim_win_is_valid(state.win)) then
          cleanup()
        end
      end)
    end,
  })
end

local run, present

local function show_card(i, res)
  local s = assert(state)
  local item = s.items[i]
  local stars = scoring.stars(item.challenge, res)
  local extra = s.opts.on_result and s.opts.on_result(item, res, stars) or {}
  s.results[i] = { item = item, res = res, stars = stars, xp = extra.xp }
  if #s.items > 1 then
    local trail = { { "  " } }
    for j = 1, #s.items do
      local r = s.results[j]
      local mark = (r and r.res.success) and "◉" or (j == i and "✗" or "○")
      trail[#trail + 1] = { mark, (r and r.res.success) and "WovGood" or (j == i and "WovBad" or "WovMuted") }
      if j < #s.items then
        trail[#trail + 1] = { "──", "WovMuted" }
      end
    end
    extra.extra = extra.extra or {}
    table.insert(extra.extra, 1, "")
    table.insert(extra.extra, 2, trail)
  end
  s.results[i].card = {
    ch = item.challenge,
    res = res,
    stars = stars,
    xp = extra.xp,
    extra = extra.extra,
    title = item.ctx.title,
    last = i == #s.items,
    quit_label = s.opts.quit_label,
  }
  present(i)
end

--- Show the result card for challenge `i` (again, after a replay: the
--- result and its XP are recorded once, in show_card).
present = function(i)
  local s = assert(state)
  local info = s.results[i].card
  local res = info.res
  card.show(info, {
    next = function()
      if not state then
        return
      end
      if not res.success then
        run(i)
      elseif i < #s.items then
        run(i + 1)
      else
        M.complete()
      end
    end,
    retry = function()
      if state then
        run(i)
      end
    end,
    quit = function()
      M.quit(true)
    end,
    watch = function()
      if state then
        M.watch(i)
      end
    end,
  })
end

--- Replay the par run of challenge `i`, then show its card again.
function M.watch(i)
  local s = assert(state)
  ensure_tab()
  if s.game then
    s.game:destroy()
    s.game = nil
  end
  local item = s.items[i]
  local r = replay.play(s.win, item.challenge, item.ctx, function(_, again)
    if not state then
      return
    end
    if again then
      M.watch(i)
    else
      present(i)
    end
  end)
  s.game = r.game
end

run = function(i)
  local s = state
  if not s then
    return
  end
  ensure_tab()
  if s.game then
    s.game:destroy()
    s.game = nil
  end
  s.i = i
  local item = s.items[i]
  local ctx = vim.tbl_extend("force", {}, item.ctx, { progress = #s.items > 1 and (i .. "/" .. #s.items) or nil })
  local game = runner.new(item.challenge, ctx)
  s.game = game
  game:mount(s.win)
  game:start(function(res)
    if state and state.game == game then
      show_card(i, res)
    end
  end)
end

function M.complete()
  local s = state
  if not s then
    return
  end
  local lines = s.opts.on_complete and s.opts.on_complete(s.results) or {}
  local total = 0
  for _, r in pairs(s.results) do
    total = total + r.stars
  end
  local body = {
    "",
    { { "  ✦ ", "WovStar" }, { s.opts.title .. " complete", "WovTitle" } },
    "",
    { { "  stars  ", "WovMuted" }, { total .. " / " .. (#s.items * 3), "WovStar" } },
  }
  vim.list_extend(body, lines)
  local cont = s.opts.continue_label and s.opts.on_continue
  if cont then
    vim.list_extend(body, {
      "",
      {
        { "  ⏎", "WovKey" },
        { " " .. s.opts.continue_label .. "   ", "WovMuted" },
        { "q", "WovKey" },
        { " map", "WovMuted" },
      },
      "",
    })
  else
    vim.list_extend(body, { "", { { "  ⏎", "WovKey" }, { " back to the map  ", "WovMuted" } }, "" })
  end
  float.open(body, {
    width = 44,
    keys = {
      ["<CR>"] = function(close)
        close()
        if cont then
          cleanup()
          vim.schedule(cont)
        else
          M.quit(true)
        end
      end,
      q = function(close)
        close()
        M.quit(true)
      end,
    },
  })
end

--- Start a session.
---@param items wov.Item[]
---@param opts wov.SessionOpts
function M.start(items, opts)
  hl.ensure()
  if state then
    cleanup()
  end
  state = { items = items, opts = opts, results = {}, i = 0 }
  run(1)
end

--- For tests and :WoV quit.
function M.current_game()
  return state and state.game
end

return M
