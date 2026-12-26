# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 buntatoes

HLC ?= hlc
HVC ?= hvc
V   ?= v
CC  ?= cc

BUILD_DIR := build
LIB_SO    := $(BUILD_DIR)/libverglas.so
OBJ_FREE  := $(BUILD_DIR)/verglas.o
BENCH_BIN := $(BUILD_DIR)/verglas_bench
CLI_BIN   := $(BUILD_DIR)/verglas-cli
VERIFY_BIN := $(BUILD_DIR)/verglas-verify

.PHONY: all lib freestanding shaders bench v-tools hv-verify test test-h test-v check-c clean

all: lib freestanding shaders v-tools hv-verify

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

lib: $(BUILD_DIR)
	$(HLC) --shared --no-gc -O2 -I src src/verglas.hln -o $(LIB_SO)

freestanding: $(BUILD_DIR)
	$(HLC) --freestanding -c -O2 -I src src/verglas.hln -o $(OBJ_FREE)

shaders:
	./scripts/build_shaders.sh

bench: $(BUILD_DIR)
	$(HLC) -O3 --no-gc -I src tools/verglas_bench.hln -o $(BENCH_BIN)

v-tools: freestanding
	$(V) -prod tools/verglas_cli.v -o $(CLI_BIN)

hv-verify: $(BUILD_DIR)
	$(HVC) check --policy=strict tools/verglas_verify.hlv
	$(HVC) build --policy=strict tools/verglas_verify.hlv -o $(VERIFY_BIN)

check-c:
	printf '#include "verglas.h"\n' | $(CC) -std=c99 -Wall -Wextra -fsyntax-only -I include -x c -

test-h:
	$(HLC) test -I src tests

test-v: freestanding
	$(V) test bindings/v/verglas/

test: test-h check-c shaders test-v v-tools hv-verify
	./$(CLI_BIN) info
	./$(CLI_BIN) inspect-spv $(BUILD_DIR)/shaders
	./$(VERIFY_BIN)

clean:
	rm -rf $(BUILD_DIR)
