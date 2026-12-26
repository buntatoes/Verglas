# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 buntatoes

HLC ?= hlc
HVC ?= hvc
V   ?= v
CC  ?= cc
LD  ?= ld
AR  ?= ar

BUILD_DIR  := build
CORE_OBJ   := $(BUILD_DIR)/verglas_core.o
PT_C       := $(BUILD_DIR)/verglas_pt.c
PT_OBJ     := $(BUILD_DIR)/verglas_pt.o
OBJ_FREE   := $(BUILD_DIR)/verglas.o
LIB_SO     := $(BUILD_DIR)/libverglas.so
LIB_A      := $(BUILD_DIR)/libverglas.a
BENCH_BIN  := $(BUILD_DIR)/verglas_bench
CLI_BIN    := $(BUILD_DIR)/verglas-cli
VERIFY_BIN := $(BUILD_DIR)/verglas-verify

V_PT_CFLAGS := -O2 -fPIC -ffunction-sections -fdata-sections \
	-D_vcleanup=_verglas_pt_vcleanup \
	-D_vcleanup_caller=_verglas_pt_vcleanup_caller \
	-D_vinit_caller=_verglas_pt_vinit_caller

.PHONY: all lib static freestanding core-obj pt-obj shaders bench v-tools hv-verify test test-h test-v check-c clean

all: lib static freestanding shaders v-tools hv-verify

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

core-obj: $(BUILD_DIR)
	$(HLC) --freestanding --pic -c -O2 -I src src/verglas.hln -o $(CORE_OBJ)

pt-obj: $(BUILD_DIR)
	$(V) -prod -gc none -shared -no-builtin -o $(PT_C) src/verglas_pt.v
	$(CC) $(V_PT_CFLAGS) -c $(PT_C) -o $(PT_OBJ)

freestanding: core-obj pt-obj
	$(LD) -r $(CORE_OBJ) $(PT_OBJ) -o $(OBJ_FREE)

lib: core-obj pt-obj
	$(CC) -shared -Wl,--gc-sections $(CORE_OBJ) $(PT_OBJ) -o $(LIB_SO)

static: core-obj pt-obj
	rm -f $(LIB_A)
	$(AR) rcs $(LIB_A) $(CORE_OBJ) $(PT_OBJ)

shaders:
	./scripts/build_shaders.sh

bench: $(BUILD_DIR)
	$(HLC) -O3 --no-gc -I src tools/verglas_bench.hln -o $(BENCH_BIN)

v-tools: freestanding
	$(V) -prod tools/verglas_cli.v -o $(CLI_BIN)

hv-verify: $(BUILD_DIR)
	$(HVC) check --policy=strict tools/verglas_verify.hlv
	$(HVC) build --policy=strict tools/verglas_verify.hlv -o $(VERIFY_BIN)

check-c: freestanding
	printf '#include "verglas.h"\nint main(void){return verglas_abi_version()==1 && verglas_pt_probe_count()==20480 ? 0 : 1;}\n' | $(CC) -std=c99 -Wall -Wextra -I include -x c - -x none $(OBJ_FREE) -o $(BUILD_DIR)/c99_abi_check
	./$(BUILD_DIR)/c99_abi_check

test-h:
	$(HLC) test -I src tests

test-v: freestanding
	$(V) test src/
	$(V) test bindings/v/verglas/

test: test-h lib static check-c shaders test-v v-tools hv-verify
	./$(CLI_BIN) info
	./$(CLI_BIN) inspect-spv $(BUILD_DIR)/shaders
	./$(VERIFY_BIN)

clean:
	rm -rf $(BUILD_DIR)
