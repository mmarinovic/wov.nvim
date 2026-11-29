if vim.g.loaded_wov then
  return
end
vim.g.loaded_wov = true

vim.api.nvim_create_user_command("WoV", function(opts)
  require("wov").command(opts)
end, {
  nargs = "*",
  desc = "World of Vim",
  complete = function(arglead, line)
    return require("wov").complete(arglead, line)
  end,
})
