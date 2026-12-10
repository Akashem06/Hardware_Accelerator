## @file   verilator.mk
#
#  @brief  Shared Verilator build rules included by every test/<module>/<module>.mk
#
#  @date   2026-12-10
#  @author Aryan Kashem
#
#  @details The including makefile sets MODULE_NAME and optionally PKGS (package files to compile first).
#           The module source is found anywhere under core/, and every core/ subfolder is a search path.

ROOT_DIR ?= $(abspath $(CURDIR)/../..)
CORE_DIR := $(ROOT_DIR)/core
TEST_DIR := $(ROOT_DIR)/test

RTL_DIRS := $(sort $(dir $(shell find $(CORE_DIR) -name '*.sv')))
RTL_SRC  := $(shell find $(CORE_DIR) -name '$(MODULE_NAME).sv')
PKG_SRCS := $(foreach p,$(PKGS),$(shell find $(CORE_DIR) -name '$(p).sv'))

VERILATOR ?= verilator
BUILD_DIR  = build_$(MODULE_NAME)
BIN_NAME   = test_$(MODULE_NAME)

VERILATOR_FLAGS = --cc --exe --build --trace \
                  $(addprefix -I,$(RTL_DIRS)) \
                  -I$(TEST_DIR) \
                  --top-module $(MODULE_NAME) \
                  -DVM_SC=0

SRC = $(MODULE_NAME)_main.cc

all: build run

build:
	$(VERILATOR) $(VERILATOR_FLAGS) $(SRC) $(PKG_SRCS) $(RTL_SRC) -o $(BIN_NAME) --Mdir $(BUILD_DIR)

run: build
	./$(BUILD_DIR)/$(BIN_NAME)

clean:
	rm -rf $(BUILD_DIR) $(BIN_NAME) *.vcd

.PHONY: all build run clean
