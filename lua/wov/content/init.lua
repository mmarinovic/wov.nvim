-- Zone registry.

local M = {}

M.order = { "meadows", "wordwood" }

-- Zones not built yet, shown on the map as "coming soon".
M.planned = {
  { num = 3, name = "Findfar Cliffs" },
  { num = 4, name = "Insertia" },
  { num = 5, name = "Typo Marshes" },
  { num = 6, name = "Bracket Caverns" },
  { num = 7, name = "Leaping Peaks" },
  { num = 8, name = "Searchlight Harbor" },
  { num = 9, name = "Dot Foundry" },
  { num = 10, name = "Macro Citadel" },
}

local cache = {}

---@class wov.Quest
---@field name string
---@field intro string
---@field challenges wov.Challenge[]

---@class wov.Zone
---@field id string
---@field num integer
---@field name string
---@field tagline string
---@field skills string
---@field goal? string
---@field glyph? string
---@field glyph_next? string
---@field forbid? string[]
---@field quests wov.Quest[]
---@field boss { name: string, intro: string, challenge: wov.Challenge }

---@return wov.Zone?
function M.get(id)
  if cache[id] == nil then
    local ok, zone = pcall(require, "wov.content." .. id)
    if not ok then
      return nil
    end
    zone.num = vim.fn.index(M.order, id) + 1
    cache[id] = zone
  end
  return cache[id]
end

---@return wov.Zone[]
function M.zones()
  local out = {}
  for _, id in ipairs(M.order) do
    out[#out + 1] = M.get(id)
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
  for _, e in ipairs(M.all()) do
    if e.challenge.id == id then
      return e
    end
  end
end

return M
