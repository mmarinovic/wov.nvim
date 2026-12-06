local M = {}

--- Split a key notation string into keystrokes: "3wciw<Esc>" -> { "3", "w", "c", "i", "w", "<Esc>" }.
--- `<...>` groups count as one key only if they look like real key notation.
---@param keys string
---@return string[]
function M.tokenize(keys)
  local out, i = {}, 1
  while i <= #keys do
    local tok = keys:match("^<[%a%d%-]+>", i)
    if tok and #tok > 2 then
      out[#out + 1] = tok
      i = i + #tok
    else
      local ch = keys:match("^[%z\1-\127\194-\244][\128-\191]*", i)
      out[#out + 1] = ch
      i = i + #ch
    end
  end
  return out
end

---@param keys string|string[]
function M.count_keys(keys)
  if type(keys) == "table" then
    local n = 0
    for _, k in ipairs(keys) do
      n = n + M.count_keys(k)
    end
    return n
  end
  return #M.tokenize(keys)
end

---@param keys string|string[]
---@return string
function M.join(keys)
  if type(keys) == "table" then
    return table.concat(keys)
  end
  return keys
end

function M.termcodes(keys)
  return vim.api.nvim_replace_termcodes(keys, true, false, true)
end

--- Small deterministic PRNG (LCG) so generated content is stable across runs.
function M.rng(seed)
  local state = seed % 2147483647
  if state <= 0 then
    state = state + 2147483646
  end
  return function(a, b)
    state = (state * 16807) % 2147483647
    local f = (state - 1) / 2147483646
    if not a then
      return f
    end
    return a + math.floor(f * (b - a + 1))
  end
end

function M.seed_of(str)
  local h = 5381
  for i = 1, #str do
    h = (h * 33 + str:byte(i)) % 2147483647
  end
  return h
end

---@generic T
---@param list T[]
---@param rand? fun(a:integer,b:integer):integer
---@return T[]
function M.shuffle(list, rand)
  rand = rand or math.random
  local t = vim.list_extend({}, list)
  for i = #t, 2, -1 do
    local j = rand(1, i)
    t[i], t[j] = t[j], t[i]
  end
  return t
end

function M.fresh_rng()
  return M.rng(os.time() + math.random(1, 1e6))
end

function M.concat(...)
  local out = {}
  for _, list in ipairs({ ... }) do
    vim.list_extend(out, list)
  end
  return out
end

function M.fmt_time(sec)
  sec = math.max(0, sec or 0)
  return string.format("%d:%04.1f", math.floor(sec / 60), sec % 60)
end

--- Sorted copy of `list` without duplicates.
---@param list string[]
---@return string[]
function M.uniq_sorted(list)
  local seen, out = {}, {}
  for _, v in ipairs(list) do
    if not seen[v] then
      seen[v] = true
      out[#out + 1] = v
    end
  end
  table.sort(out)
  return out
end

--- A clock: time taken, or time left when there is a limit.
---@param sec number seconds elapsed
---@param limit? number seconds allowed
function M.fmt_clock(sec, limit)
  return limit and (M.fmt_time(math.max(0, limit - sec)) .. " left") or M.fmt_time(sec)
end

function M.now()
  return vim.uv.hrtime() / 1e9
end

--- Display width of a string.
function M.width(s)
  return vim.api.nvim_strwidth(s)
end

function M.pad(s, w)
  return s .. string.rep(" ", math.max(0, w - M.width(s)))
end

--- Cut `s` to at most `w` display cells, ending in "…" when cut.
function M.fit(s, w)
  if M.width(s) <= w then
    return s
  end
  local out, used = {}, 0
  for _, c in ipairs(vim.fn.split(s, "\\zs")) do
    local cw = M.width(c)
    if used + cw > w - 1 then
      break
    end
    out[#out + 1] = c
    used = used + cw
  end
  return table.concat(out) .. "…"
end

--- Word-wrap `text` to `width` display cells.
function M.wrap(text, width)
  local lines, cur = {}, ""
  for word in text:gmatch("%S+") do
    if cur == "" then
      cur = word
    elseif M.width(cur) + 1 + M.width(word) <= width then
      cur = cur .. " " .. word
    else
      lines[#lines + 1] = cur
      cur = word
    end
  end
  if cur ~= "" then
    lines[#lines + 1] = cur
  end
  return lines
end

return M
