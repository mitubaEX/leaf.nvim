.PHONY: test
test:
	@echo "Running tests with plenary..."
	nvim --headless --noplugin -u tests/minimal_init.lua \
		-c "PlenaryBustedDirectory tests/ { minimal_init = 'tests/minimal_init.lua' }"

.PHONY: lint
lint:
	@echo "Running stylua..."
	stylua --check lua/ tests/ plugin/

.PHONY: format
format:
	@echo "Formatting code with stylua..."
	stylua lua/ tests/ plugin/
