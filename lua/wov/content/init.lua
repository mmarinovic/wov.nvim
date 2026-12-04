-- Zone registry.

local M = {}

M.order = {
  "meadows", "wordwood", "findfar", "insertia", "typo", "brackets", "market", "peaks", "harbor", "foundry", "citadel",
}

local cache = {}
local id_index = nil

---@class wov.Teach what a quest giver says you'll learn
---@field keys {[1]: string, [2]: string}[] key and what it does
---@field hands string
---@field job string

---@class wov.Giver
---@field name string
---@field portrait string[]

---@class wov.Quest
---@field name string
---@field challenges wov.Challenge[]
---@field talk? string[] the quest giver's lines
---@field teach? wov.Teach
---@field kind? string "practice", "mixed"…
---@field optional? boolean does not gate the boss
---@field motions? string[] keys the solver may use to check par
---@field counts? boolean the solver may use counts
---@field fresh? fun(rng: fun(a?: integer, b?: integer): number): wov.Challenge[] new challenges each visit

---@class wov.Boss
---@field name string
---@field challenge wov.Challenge
---@field talk? string[]
---@field teach? wov.Teach
---@field motions? string[]
---@field counts? boolean
---@field fresh? fun(rng: fun(a?: integer, b?: integer): number): wov.Challenge

---@class wov.Zone
---@field id string
---@field num integer
---@field name string
---@field tagline string
---@field story? string
---@field learn? string
---@field skills string
---@field goal? string
---@field giver? wov.Giver
---@field glyph? string
---@field glyph_next? string
---@field scenery? string
---@field forbid? string[]
---@field forbid_notes? table<string, string>
---@field motions? string[]
---@field quests wov.Quest[]
---@field boss wov.Boss
---@field side? fun(rng: fun(a?: integer, b?: integer): number): wov.Challenge[] side quests after the boss
---@field side_talk? string
---@field side_teach? wov.Teach

---@return wov.Zone?
function M.get(id)
  if cache[id] == nil then
    local path = vim.api.nvim_get_runtime_file("lua/wov/content/" .. id .. ".lua", false)[1]
    if not path then
      cache[id] = false
      return nil
    end
    local zone = require("wov.content." .. id)
    zone.num = vim.fn.index(M.order, id) + 1
    cache[id] = zone
  end
  return cache[id] or nil
end

---@return wov.Zone[]
function M.zones()
  local out = {}
  for _, id in ipairs(M.order) do
    local z = M.get(id)
    if z then
      out[#out + 1] = z
    end
  end
  return out
end

--- Find a zone by id, name prefix or number.
function M.find(q)
  if not q or q == "" then
    return nil
  end
  local n = tonumber(q)
  if n then
    return M.order[n] and M.get(M.order[n])
  end
  q = q:lower()
  for _, z in ipairs(M.zones()) do
    if z.id == q or z.name:lower():gsub("%s", "") == q:gsub("%s", "") or z.name:lower():find(q, 1, true) == 1 then
      return z
    end
  end
end

--- Every challenge with its location: { zone, quest (index or "boss"), challenge }.
function M.all()
  local out = {}
  for _, z in ipairs(M.zones()) do
    for qi, q in ipairs(z.quests) do
      for _, ch in ipairs(q.challenges) do
        out[#out + 1] = { zone = z, quest = qi, challenge = ch }
      end
    end
    out[#out + 1] = { zone = z, quest = "boss", challenge = z.boss.challenge }
  end
  return out
end

function M.by_id(id)
  if not id_index then
    id_index = {}
    for _, e in ipairs(M.all()) do
      id_index[e.challenge.id] = e
    end
  end
  return id_index[id]
end

return M
