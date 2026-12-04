-- Expeditions: endgame quests you play in your real editor. Accept one, close
-- the game and work as usual; a tracker counts the habit in the background
-- (outside game buffers) and pays out XP when the goal is reached.
--
-- Tracking uses vim.on_key (what you typed, never what mappings expand to)
-- plus a few autocmds: BufEnter for opened files, LspRequest for renames,
-- RecordingLeave for macros, CmdlineLeave for :s. Nothing leaves Neovim.

local M = {}

---@class wov.Expedition
---@field id string
---@field name string
---@field event string what the tracker counts
---@field goal integer
---@field xp integer
---@field text string
---@field objective string
---@field keys table
---@field tip string

---@type wov.Expedition[]
M.list = {
  {
    id = "pathfinder",
    name = "Pathfinder",
    event = "file",
    goal = 10,
    xp = 300,
    text = "Real projects have hundreds of files, and clicking through a tree to find one is slow. Find files by name instead: press Space Space, type a few letters, Enter.",
    objective = "Open 10 different files without going through the file tree.",
    keys = { { "␣␣", "find file" }, { "␣/", "search text" }, { "␣,", "open buffers" } },
    tip = "A few letters from anywhere in the path are enough: 'usrsvc' finds user_service.go.",
  },
  {
    id = "definitions",
    name = "Into the Definition",
    event = "gd_back",
    goal = 10,
    xp = 300,
    text = "Reading code is jumping: to where a function is defined, and back to where you were. gd takes you to the definition and Ctrl-o brings you back. It works across files.",
    objective = "Jump to a definition with gd and back with Ctrl-o, 10 times, in real code.",
    keys = { { "gd", "definition" }, { "<C-o>", "back" }, { "<C-i>", "forward" }, { "K", "docs" } },
    tip = "Needs a language server: in LazyVim, :LazyExtras and turn on lang.go or lang.typescript.",
  },
  {
    id = "true_names",
    name = "True Names",
    event = "rename",
    goal = 3,
    xp = 250,
    text = "Search and replace renames text. The language server renames the symbol: every use, in every file, and nothing that only looks the same.",
    objective = "Rename 3 symbols with the language server (Space c r in LazyVim).",
    keys = { { "␣cr", "rename" }, { "␣ca", "code action" } },
    tip = "Put the cursor on the name, Space c r, type the new name, Enter.",
  },
  {
    id = "inner_circle",
    name = "Inner Circle",
    event = "textobj",
    goal = 50,
    xp = 350,
    text = "Text objects are the biggest speed-up in everyday editing. Strings, arguments, blocks, words: change, delete or copy them from anywhere inside.",
    objective = 'Use 50 text objects (ciw, ci", di(, yi{, va[ ...) while you work.',
    keys = { { "ciw", "" }, { 'ci"', "" }, { "di(", "" }, { "ya{", "" }, { "vi[", "" } },
    tip = "Before you reach for x or a long motion, ask: what's the pair of brackets around it?",
  },
  {
    id = "echoes",
    name = "Echoes",
    event = "dot",
    goal = 30,
    xp = 250,
    text = "Do a change once, then repeat it with a dot. Find the next spot with n or ;, and press . again.",
    objective = "Repeat a change with . 30 times in real code.",
    keys = { { ".", "repeat" }, { "n", "next match" }, { ";", "next f/t" } },
    tip = "* on a word, cw the new word, then n . n . for each one you want to change.",
  },
  {
    id = "leaps",
    name = "Long Leaps",
    event = "count_jk",
    goal = 50,
    xp = 250,
    text = "The relative numbers in the gutter tell you how far every line is. Read the number, type it, then j or k. No more jjjjj.",
    objective = "Make 50 counted jumps of 3 or more lines (like 7j or 12k).",
    keys = { { "7j", "7 down" }, { "12k", "12 up" } },
    tip = "Strict mode (:WoV strict) reminds you when you hold j instead.",
  },
  {
    id = "clockwork",
    name = "Clockwork",
    event = "macro",
    goal = 5,
    xp = 300,
    text = "When the same edit repeats on many lines, record it once and let Vim do the rest.",
    objective = "Record a macro in a real file and replay it 5 times (counts add up: 5@a is five).",
    keys = { { "qa", "record" }, { "q", "stop" }, { "@a", "replay" }, { "@@", "again" } },
    tip = "End the recording on the next line (j or n), so each replay starts in the right place.",
  },
  {
    id = "sweeping",
    name = "Sweeping Changes",
    event = "substitute",
    goal = 3,
    xp = 200,
    text = "Some changes touch the whole file. :%s/old/new/g does them at once, and adding c asks you at each one.",
    objective = "Run 3 substitutions (:s or :%s) in real files.",
    keys = { { ":%s/a/b/g", "every line" }, { ":%s/a/b/gc", "ask each" } },
    tip = "After * the pattern is remembered: :%s//new/g.",
  },
  {
    id = "home_row",
    name = "Home Row Only",
    event = "no_arrows",
    goal = 300,
    xp = 300,
    text = "One last habit to break. Your hands belong on the home row, in every mode.",
    objective = "Move 300 times in a row without touching an arrow key. An arrow starts the count again.",
    keys = { { "h j k l", "" }, { "w b e", "" }, { "f t", "" } },
    tip = "In insert mode, Esc, move, then i or a again. It feels slow for a day, then it doesn't.",
  },
}

local by_id = {}
for _, e in ipairs(M.list) do
  by_id[e.id] = e
end
M.by_id = by_id

local function store()
  local d = require("wov.progression.progress").get()
  d.endgame = d.endgame or {}
  d.endgame.expeditions = d.endgame.expeditions or {}
  return d.endgame.expeditions
end

--- State of one expedition: nil (not accepted) or { count, accepted, done? }.
function M.state(id)
  return store()[id]
end

---------------------------------------------------------------------------
-- Progress
---------------------------------------------------------------------------

local save_timer
local function save_soon()
  save_timer = save_timer or assert(vim.uv.new_timer())
  save_timer:stop()
  save_timer:start(
    2000,
    0,
    vim.schedule_wrap(function()
      require("wov.progression.progress").save()
    end)
  )
end

--- Count `n` for every accepted, unfinished expedition tracking `event`.
--- `set` replaces the count instead (for streaks).
function M.bump(event, n, set)
  local s = store()
  for _, e in ipairs(M.list) do
    local st = s[e.id]
    if e.event == event and st and not st.done then
      st.count = math.min(e.goal, set and n or (st.count or 0) + (n or 1))
      if st.count >= e.goal then
        st.done = require("wov.progression.progress").today()
        local endgame = require("wov.endgame")
        local msg = endgame.award(e.xp)
        vim.schedule(function()
          vim.notify(string.format("WoV: Expedition complete: %s! +%d xp%s", e.name, e.xp, msg), vim.log.levels.INFO)
        end)
        require("wov.progression.progress").save()
      else
        save_soon()
      end
    end
  end
end

function M.accept(id)
  local s = store()
  if not s[id] then
    s[id] = { count = 0, accepted = require("wov.progression.progress").today() }
    require("wov.progression.progress").save()
  end
  M.start()
end

function M.abandon(id)
  store()[id] = nil
  require("wov.progression.progress").save()
end

--- Accepted and unfinished expeditions.
function M.active()
  local out = {}
  for _, e in ipairs(M.list) do
    local st = store()[e.id]
    if st and not st.done then
      out[#out + 1] = e
    end
  end
  return out
end

---------------------------------------------------------------------------
-- Tracker
---------------------------------------------------------------------------

local OBJECTS = {}
for c in ("wWsptbB\"'`()[]{}<>"):gmatch(".") do
  OBJECTS[c] = true
end
local MOTIONS = {}
for _, k in ipairs({
  "h",
  "j",
  "k",
  "l",
  "w",
  "b",
  "e",
  "W",
  "B",
  "E",
  "f",
  "F",
  "t",
  "T",
  "0",
  "^",
  "$",
  "G",
  "{",
  "}",
  "%",
  "n",
  "N",
  "*",
  "#",
  "H",
  "M",
  "L",
  ";",
  ",",
  "gg",
}) do
  MOTIONS[k] = true
end
local ARROWS = { ["<Up>"] = true, ["<Down>"] = true, ["<Left>"] = true, ["<Right>"] = true }
local TREES = {
  ["neo-tree"] = true,
  NvimTree = true,
  oil = true,
  netrw = true,
  minifiles = true,
  snacks_picker_list = true,
}

local tok = {} -- recent keys typed in normal, operator-pending and Visual mode
local streak = nil -- moves without an arrow, in memory between saves
local last_gd_at = nil
local recorded = nil
local opened = {} -- files counted this session
local left_ft = nil
local started = false

--- Real editing only: not the game, not floats, not special buffers.
local function real_buffer()
  return not vim.b.wov and vim.bo.buftype == "" and vim.api.nvim_win_get_config(0).relative == ""
end

local function from_end(i)
  return tok[#tok - i + 1]
end

--- Number typed just before the last key (digits in tok), or nil.
local function count_before(skip)
  local digits = ""
  for i = #tok - skip, 1, -1 do
    if tok[i]:match("^%d$") then
      digits = tok[i] .. digits
    else
      break
    end
  end
  return tonumber(digits)
end

function M.on_key(k, mode)
  if ARROWS[k] then
    streak = 0
    M.bump("no_arrows", 0, true)
  end
  local normal = mode == "n"
  local pending = mode:sub(1, 2) == "no"
  local visual = mode == "v" or mode == "V" or mode == "\22"
  if not (normal or pending or visual) then
    tok = {}
    return
  end
  tok[#tok + 1] = k
  if #tok > 8 then
    table.remove(tok, 1)
  end

  -- ciw, di(, ya{, vi" ... (the object key arrives in op-pending/Visual mode)
  if
    (pending or visual)
    and OBJECTS[k]
    and (from_end(2) == "i" or from_end(2) == "a")
    and ({ c = true, d = true, y = true, v = true })[from_end(3) or ""]
  then
    M.bump("textobj")
  end

  if normal then
    if k == "." then
      M.bump("dot")
    elseif (k == "j" or k == "k") and (count_before(1) or 0) >= 3 then
      M.bump("count_jk")
    elseif k == "d" and from_end(2) == "g" then
      local buf, pos = vim.api.nvim_get_current_buf(), vim.api.nvim_win_get_cursor(0)
      vim.defer_fn(function()
        local moved = vim.api.nvim_get_current_buf() ~= buf
        if not moved then
          local now = vim.api.nvim_win_get_cursor(0)
          moved = now[1] ~= pos[1] or now[2] ~= pos[2]
        end
        if moved then
          last_gd_at = vim.uv.now()
        end
      end, 300)
    elseif k == "<C-O>" and last_gd_at and vim.uv.now() - last_gd_at < 10 * 60 * 1000 then
      last_gd_at = nil
      M.bump("gd_back")
    elseif from_end(2) == "@" and recorded and (k == "@" or k == recorded) then
      M.bump("macro", count_before(2) or 1)
    end
    if MOTIONS[k] or (k == "g" and from_end(2) == "g") then
      streak = (streak or (M.state("home_row") or {}).count or 0) + 1
      M.bump("no_arrows", streak, true)
    end
  end
end

--- Start tracking (once per session). Cheap when nothing is accepted.
function M.start()
  if started then
    return
  end
  started = true
  local ns = vim.api.nvim_create_namespace("wov_expeditions")
  vim.on_key(function(_, typed)
    if not typed or typed == "" or #M.active() == 0 then
      return
    end
    if not real_buffer() then
      tok = {}
      return
    end
    M.on_key(vim.fn.keytrans(typed), vim.api.nvim_get_mode().mode)
  end, ns)

  local group = vim.api.nvim_create_augroup("wov_expeditions", { clear = true })
  vim.api.nvim_create_autocmd("WinLeave", {
    group = group,
    callback = function()
      left_ft = vim.bo.filetype
    end,
  })
  vim.api.nvim_create_autocmd("BufEnter", {
    group = group,
    callback = function(args)
      local name = vim.api.nvim_buf_get_name(args.buf)
      if vim.bo[args.buf].buftype ~= "" or name == "" or opened[name] or vim.b[args.buf].wov then
        return
      end
      if TREES[left_ft or ""] then
        opened[name] = true -- opened from the tree: seen, but not counted
        return
      end
      if vim.uv.fs_stat(name) then
        opened[name] = true
        M.bump("file")
      end
    end,
  })
  vim.api.nvim_create_autocmd("LspRequest", {
    group = group,
    callback = function(args)
      local req = args.data and args.data.request
      if req and req.method == "textDocument/rename" and req.type == "complete" then
        M.bump("rename")
      end
    end,
  })
  vim.api.nvim_create_autocmd("RecordingLeave", {
    group = group,
    callback = function()
      if real_buffer() then
        recorded = vim.v.event.regname
      end
    end,
  })
  vim.api.nvim_create_autocmd("CmdlineLeave", {
    group = group,
    callback = function()
      if vim.v.event.abort or vim.v.event.cmdtype ~= ":" or not real_buffer() then
        return
      end
      if vim.fn.getcmdline():match("^[%s%%%d,'<>%.%$]*s[ubstitute]*/") then
        M.bump("substitute")
      end
    end,
  })
end

-- For tests.
function M._reset()
  tok, streak, last_gd_at, recorded, opened = {}, nil, nil, nil, {}
end
function M._set_recorded(r)
  recorded = r
end

return M
