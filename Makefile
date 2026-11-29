NVIM ?= nvim

.PHONY: test lint fmt check

test:
	$(NVIM) --headless -u tests/minimal_init.lua -c "lua require('wov.test').run()"

# Run a subset: make test-only F=wordwood
test-only:
	WOV_TEST_FILTER="$(F)" $(NVIM) --headless -u tests/minimal_init.lua -c "lua require('wov.test').run()"

lint:
	@command -v luacheck >/dev/null && luacheck lua tests plugin || echo "luacheck not installed, skipping"
	@command -v stylua >/dev/null && stylua --check lua tests plugin || echo "stylua not installed, skipping"

fmt:
	stylua lua tests plugin

check: lint test
