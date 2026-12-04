local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h")
vim.opt.runtimepath:prepend(root)
vim.opt.swapfile = false
vim.opt.shadafile = "NONE"
vim.opt.more = false
vim.o.columns = 120
vim.o.lines = 40
vim.env.XDG_DATA_HOME = root .. "/.tests/data"
-- Test helpers live in tests/, outside the plugin's runtime files.
package.path = root .. "/tests/?.lua;" .. package.path
