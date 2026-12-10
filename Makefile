ROOT_DIR := $(CURDIR)
CORE_DIR := $(ROOT_DIR)/core
BUILD    := $(ROOT_DIR)/build

# Every .sv under core/ is a module, except packages and the shared defines
RTL_FILES := $(shell find core -name '*.sv' ! -name '*_pkg.sv' ! -name 'global_defines.sv' | sort)
MODULES   := $(basename $(notdir $(RTL_FILES)))
RTL_DIRS  := $(sort $(dir $(shell find core -name '*.sv')))

LINT_FLAGS := --lint-only -Wall $(addprefix -I,$(RTL_DIRS))

NODE        ?= $(shell command -v node || command -v node.exe)
TEROS       := tools/docs/node_modules/teroshdl/bin/teroshdl-hdl-documenter
TEROS_FLAGS := --symbol_verilog '!' -s only_commented -c only_commented -p only_commented

VENV   := compiler/.venv
PYTHON := $(VENV)/bin/python

all: generate_all run_all

# ==============================================================================
# Simulation
# ==============================================================================
generate_all:
	@for m in $(MODULES); do \
		if [ ! -d test/$$m ]; then \
			echo "=== Generating verilator test for $$m ==="; \
			python3 autogen -t testbench -o test -n $$m; \
		fi; \
	done

run_all: generate_all
	@echo "=== Running all simulations ==="
	@for m in $(MODULES); do \
		$(MAKE) -C test/$$m -f $$m.mk || exit 1; \
	done
	@echo "All tests passed"

run_one:
	@if [ -z "$(TEST)" ]; then \
		echo "Usage: make run_one TEST=<module_name>"; \
		exit 1; \
	fi
	@echo "=== Running test for $(TEST) ==="
	$(MAKE) -C test/$(TEST) -f $(TEST).mk || exit 1

lint:
	@for f in $(RTL_FILES); do \
		m=$$(basename $$f .sv); \
		echo "lint $$m"; \
		verilator $(LINT_FLAGS) --top-module $$m $$f || exit 1; \
	done
	@echo "Lint clean"

list:
	@echo "Modules:"
	@for m in $(MODULES); do echo "  - $$m"; done

# ==============================================================================
# Docs
# ==============================================================================
docs: tools/docs/node_modules
	rm -rf $(BUILD)/docs
	mkdir -p $(BUILD)/docs/rtl
	@# TerosHDL reads "library,path" rows, with paths relative to the list file
	printf ',../../%s\n' $(RTL_FILES) > build/docs/rtl_files.csv
	"$(NODE)" -r ./tools/docs/nofetch.js $(TEROS) -i build/docs/rtl_files.csv -o markdown \
		--outpath build/docs/rtl $(TEROS_FLAGS) > /dev/null
	sed 's/^# Documentation for: */# RTL modules/' build/docs/rtl/README.md > build/docs/rtl/rtl_modules.md
	rm build/docs/rtl/README.md
	@# Macro backticks in port types would open Doxygen code spans
	sed -i 's/`/\\`/g' build/docs/rtl/doc_internal/*.md
	doxygen Doxyfile
	@echo "Docs: build/docs/html/index.html"

tools/docs/node_modules: tools/docs/package.json
	cd tools/docs && npm install --no-fund --no-audit
	touch $@

# ==============================================================================
# Python compiler
# ==============================================================================
$(VENV)/.installed: compiler/pyproject.toml
	python3 -m venv $(VENV)
	$(PYTHON) -m pip install -q -e "compiler[dev]"
	touch $@

pytest: $(VENV)/.installed
	$(PYTHON) -m pytest -q compiler/tests

# ==============================================================================
# Housekeeping
# ==============================================================================
clean:
	rm -rf test/*/build_* $(BUILD)

format:
	@echo "Formatting files..."
	@find . -path ./compiler/.venv -prune -o -type f \( -name "*.cc" -o -name "*.h" -o -name "*.c" \) -exec clang-format -i -style=file {} +

.PHONY: all generate_all run_all run_one lint list docs pytest clean format
