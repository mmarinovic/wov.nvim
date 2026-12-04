local T = require("helpers")
local util = require("wov.util")
local scoring = require("wov.progression.scoring")
local dsl = require("wov.authoring.dsl")

T.describe("util.tokenize", function()
  T.it("counts plain keys and <...> notation as one key each", function()
    T.eq(util.tokenize("3wciw<Esc>"), { "3", "w", "c", "i", "w", "<Esc>" })
    T.eq(util.count_keys("qa<C-r>x<CR>q"), 6)
    T.eq(util.count_keys({ "jj", "4k" }), 4)
  end)
  T.it("treats a lone < as a key", function()
    T.eq(util.count_keys("V<"), 2)
    T.eq(util.count_keys("<lt>"), 1)
  end)
end)

T.describe("dsl.parse", function()
  T.it("strips markers and reports byte positions", function()
    local lines, cur, targets = dsl.parse("a▮b\n  ◎c", "text")
    T.eq(lines, { "ab", "  c" })
    T.eq(cur, { 1, 1 })
    T.eq(targets, { { 2, 2 } })
  end)
  T.it("converts 4-space indents to tabs for Go", function()
    local lines = dsl.parse("▮x\n        y", "go")
    T.eq(lines, { "x", "\t\ty" })
  end)
end)

T.describe("scoring.stars", function()
  local ch = { par = 5 }
  T.it("gives 0 for a failure", function()
    T.eq(scoring.stars(ch, { success = false, keys = 1, time = 1 }), 0)
  end)
  T.it("gives 1 over par, 2 at par, 3 at par and fast", function()
    T.eq(scoring.stars(ch, { success = true, keys = 9, time = 1 }), 1)
    T.eq(scoring.stars(ch, { success = true, keys = 5, time = 60 }), 2)
    T.eq(scoring.stars(ch, { success = true, keys = 4, time = 2 }), 3)
  end)
end)

T.describe("strict", function()
  T.it("suggests counts for j/k and word motions for h/l", function()
    local strict = require("wov.strict")
    T.ok(strict.suggest("j", 5):find("5j", 1, true))
    T.ok(strict.suggest("l", 4):find("w", 1, true))
  end)
  T.it("nags after three repeats outside game buffers", function()
    local strict = require("wov.strict")
    T.reset_windows()
    vim.api.nvim_buf_set_lines(0, 0, -1, false, vim.fn.map(vim.fn.range(20), "'line'"))
    vim.bo.modified = false
    strict.enable({ block = true })
    vim.api.nvim_feedkeys("jjjjjj", "xt", false)
    strict.disable()
    -- With blocking, only the first three j presses move the cursor. Neovim
    -- 0.10's on_key can't swallow keys, so there it only nags.
    T.eq(vim.api.nvim_win_get_cursor(0)[1], vim.fn.has("nvim-0.11") == 1 and 4 or 7)
  end)
end)

T.describe("glossary", function()
  local glossary = require("wov.content.glossary")
  T.it("describes every key a zone lists, short enough for the quest panel", function()
    local content = require("wov.content")
    for _, id in ipairs(content.order) do
      local zone = content.get(id)
      for _, key in ipairs(zone and glossary.split(zone.skills) or {}) do
        local desc = glossary.describe(key)
        T.ok(desc, id .. ": no description for " .. key)
        T.ok(vim.api.nvim_strwidth(desc or "") <= 23, key .. ": description too long for the panel")
      end
    end
  end)
end)

T.describe("quest panel keys", function()
  T.it("leaves out keys the challenge blocks", function()
    local runner = require("wov.game.runner")
    local g = runner.new({
      id = "x",
      kind = "move",
      ft = "text",
      solution = "",
      start = { "a" },
      target = { 1, 0 },
      cursor = { 1, 0 },
      par = 1,
      forbid = { "F", "d" },
    }, { skills = "0 ^ $  f F  dw 3w" })
    T.eq(g:allowed_skills(), { "0", "^", "$", "f", "3w" })
  end)
end)
