NVIM ?= nvim
LUA_DIRS := lua tests plugin scripts

.PHONY: test test-only lint format typecheck check

# All tests, headless.
test:
	$(NVIM) --headless -u tests/minimal_init.lua -c "lua require('helpers').run()"

# A subset: make test-only F=wordwood
test-only:
	WOV_TEST_FILTER="$(F)" $(NVIM) --headless -u tests/minimal_init.lua -c "lua require('helpers').run()"

# Style and static checks. The tools are required:
#   brew install stylua luacheck lua-language-server
lint:
	stylua --check $(LUA_DIRS)
	luacheck -q $(LUA_DIRS)

format:
	stylua $(LUA_DIRS)

# Type check against Neovim's own Lua API (scripts/typecheck.sh finds $VIMRUNTIME).
typecheck:
	NVIM=$(NVIM) sh scripts/typecheck.sh

check: lint typecheck test
