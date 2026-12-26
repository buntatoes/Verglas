#!/usr/bin/env sh
# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 buntatoes
#
# Cross-API shader build and validation script for Verglas.
# Compiles all shaders/*.comp to SPIR-V with glslc -O -Werror and optionally
# validates with spirv-val or cross-compiles to HLSL, MSL, and WGSL when
# spirv-cross / naga are installed.

set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -- "${SCRIPT_DIR}/.." && pwd)
SHADER_DIR="${REPO_ROOT}/shaders"
OUT_DIR="${1:-${REPO_ROOT}/build/shaders}"

if ! command -v glslc >/dev/null 2>&1; then
  printf "ERROR: glslc not found in PATH\n" >&2
  exit 1
fi

HAS_SPIRV_VAL=0
if command -v spirv-val >/dev/null 2>&1; then
  HAS_SPIRV_VAL=1
fi

HAS_SPIRV_CROSS=0
if command -v spirv-cross >/dev/null 2>&1; then
  HAS_SPIRV_CROSS=1
fi

HAS_NAGA=0
if command -v naga >/dev/null 2>&1; then
  HAS_NAGA=1
fi

mkdir -p "${OUT_DIR}"

count=0
for src in "${SHADER_DIR}"/*.comp; do
  if [ ! -f "${src}" ]; then
    continue
  fi
  base=$(basename -- "${src}" .comp)
  spv="${OUT_DIR}/${base}.spv"

  printf "SPV  %s -> %s\n" "${base}.comp" "${base}.spv"
  case "${base}" in
    *_rq)
      glslc --target-env=vulkan1.2 -O -Werror "${src}" -o "${spv}"
      ;;
    *)
      glslc -O -Werror "${src}" -o "${spv}"
      ;;
  esac
  count=$((count + 1))

  if [ "${HAS_SPIRV_VAL}" -eq 1 ]; then
    printf "VAL  %s\n" "${base}.spv"
    case "${base}" in
      *_rq)
        spirv-val --target-env vulkan1.2 "${spv}"
        ;;
      *)
        spirv-val "${spv}"
        ;;
    esac
  fi

  if [ "${HAS_SPIRV_CROSS}" -eq 1 ]; then
    printf "HLSL %s -> %s\n" "${base}.spv" "${base}.hlsl"
    spirv-cross --hlsl --shader-model 60 "${spv}" --output "${OUT_DIR}/${base}.hlsl"
    printf "MSL  %s -> %s\n" "${base}.spv" "${base}.metal"
    spirv-cross --msl --msl-version 20300 "${spv}" --output "${OUT_DIR}/${base}.metal"
  fi

  if [ "${HAS_NAGA}" -eq 1 ]; then
    printf "WGSL %s -> %s\n" "${base}.spv" "${base}.wgsl"
    naga "${spv}" "${OUT_DIR}/${base}.wgsl"
  fi
done

if [ "${count}" -eq 0 ]; then
  printf "ERROR: no .comp shaders found in %s\n" "${SHADER_DIR}" >&2
  exit 1
fi

if [ "${HAS_SPIRV_VAL}" -eq 0 ]; then
  printf "SKIP spirv-val (not installed)\n"
fi
if [ "${HAS_SPIRV_CROSS}" -eq 0 ]; then
  printf "SKIP HLSL/MSL emit via spirv-cross (not installed)\n"
fi
if [ "${HAS_NAGA}" -eq 0 ]; then
  printf "SKIP WGSL emit via naga (not installed)\n"
fi

printf "OK   compiled %d compute shaders into %s\n" "${count}" "${OUT_DIR}"
