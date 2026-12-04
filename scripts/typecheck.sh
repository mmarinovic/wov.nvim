#!/bin/sh
# Type check the plugin with lua-language-server against the running Neovim's
# runtime, so vim.* calls are checked against the real API. Fails on any
# warning and lists the problems.
set -eu

NVIM="${NVIM:-nvim}"
VIMRUNTIME="$("$NVIM" --headless -c 'lua io.write(vim.env.VIMRUNTIME)' -c q 2>&1)"
export VIMRUNTIME

report=.tests/luals/check.json
mkdir -p .tests/luals
: >"$report"
lua-language-server --check=. --checklevel=Warning --logpath=.tests/luals \
  --check_format=json --check_out_path="$report" >/dev/null 2>&1 || true # non-zero on problems; the report decides

if [ -s "$report" ] && [ "$(cat "$report")" != "[]" ]; then
  "$NVIM" --headless -l scripts/luals_report.lua "$report"
  exit 1
fi
echo "Type check: no problems found"
