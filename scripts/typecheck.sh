#!/bin/sh
# Type check the plugin with lua-language-server against the running Neovim's
# runtime, so vim.* calls are checked against the real API. Fails on any
# warning.
set -eu

NVIM="${NVIM:-nvim}"
VIMRUNTIME="$("$NVIM" --headless -c 'lua io.write(vim.env.VIMRUNTIME)' -c q 2>&1)"
export VIMRUNTIME

out="$(lua-language-server --check=. --checklevel=Warning --logpath=.tests/luals 2>&1 | tr '\r' '\n')"
echo "$out" | tail -n 1
if echo "$out" | grep -qE "[0-9]+ problems? found"; then
  cat .tests/luals/check.json 2>/dev/null || true
  exit 1
fi
