-- Print a lua-language-server JSON report as file:line: code: message.
--   nvim --headless -l scripts/luals_report.lua .tests/luals/check.json
local report = vim.json.decode(table.concat(vim.fn.readfile(arg[1]), "\n"))
local root = vim.uv.cwd() .. "/"
for uri, problems in pairs(report) do
  local file = vim.uri_to_fname(uri):gsub("^" .. vim.pesc(root), "")
  for _, p in ipairs(problems) do
    io.stdout:write(
      string.format("%s:%d: %s: %s\n", file, p.range.start.line + 1, p.code, (p.message:gsub("\n.*", "")))
    )
  end
end
