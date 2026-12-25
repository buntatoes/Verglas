<p align="center">
  <img src="assets/verglas-logo.png" width="136" alt="Verglas Logo" />
</p>

<h1 align="center">Verglas</h1>

<p align="center">
  <a href="LICENSE"><img alt="License: Apache-2.0" src="https://img.shields.io/badge/License-Apache--2.0-blue.svg" /></a>
</p>

Temporal upscaling, spatial sharpening, and frame-generation library written in H with GLSL/SPIR-V compute shaders.

## Overview

`verglas` provides a freestanding, `@[nogc]` H core library and C ABI (`libverglas`, `include/verglas.h`) alongside Vulkan-ready compute shaders for real-time image reconstruction:

- **Quality presets, scaling & DRS:** `NativeAA` (1.0x), `UltraQuality` (1.3x), `Quality` (1.5x), `Balanced` (1.7x), `Performance` (2.0x), and `UltraPerformance` (3.0x) with even-clamped render extents (`>= 64x64`), plus an asymmetric dynamic resolution scaling controller (`src/verglas_drs.hln`).
- **Sub-pixel camera jitter & cut detection:** Halton(2, 3) sequences with automatic cycle-length scaling proportional to `(output_width / render_width)^2`, column-major projection matrix jitter helpers, and automatic camera-cut/teleport/FOV/exposure/resize state detection (`src/verglas_cut_detect.hln`).
- **Depth, motion & reactive masks:** Linearized depth helpers (standard and reversed-Z), UV velocity reprojection, 4x4 clip-to-previous-clip unprojection, YCoCg variance clipping, disocclusion rejection, 3-channel reactive and thin-geometry stability masks (`src/verglas_masks.hln`), and half-resolution specular/volumetric temporal + cross-bilateral denoising (`src/verglas_denoise.hln`).
- **Optical flow & frame-generation pacing:** Pyramidal optical flow and depth-dilation push/dispatch helpers (`src/verglas_optflow.hln`), explicit frame-generation state machine (`Disabled`, `Ready`, `Interpolated`, `ResetOnCut`), luminance-pyramid bridge (`src/verglas_framegen_bridge.hln`), and frame pacing (`src/verglas_pacing.hln`).
- **Compute shaders (`shaders/`):**
  - `verglas_spatial_upscale.comp` — 2x2 structure-tensor elliptical Lanczos-2 upscaling in perceptual `sqrt` HDR space with 2x2 anti-ringing clamping.
  - `verglas_rcas.comp` — Contrast-damped 5-tap perceptual Laplacian sharpening in `sqrt` HDR space with anti-halo clamping.
  - `verglas_temporal.comp` — Temporal super-resolution with Halton unjittering, pre-exposure normalization, depth-dilated closest-pixel velocity fetch, separable 4x4 Catmull-Rom history reprojection, YCoCg variance clamping, disocclusion rejection, reactive mask blending, and lock mask stability.
  - `verglas_framegen.comp` — Bidirectional motion-vector frame interpolation with forward-backward consistency, depth-aware occlusion weighting, and reactive/HUD exclusion.
  - `verglas_luma_prep.comp` — Log-luminance and motion-energy downsample pyramid for scene-cut and confidence estimation.
  - `verglas_reactive_mask.comp` — 3-channel reactive, transparency, water, and thin-geometry stability mask generator.
  - `verglas_denoise_spec.comp` — Dual-mode half-resolution temporal and cross-bilateral denoiser for specular/SSR and volumetric light shafts.
  - `verglas_depth_dilate.comp` — Closest-depth motion-vector dilation and thin-edge stability pass.
  - `verglas_optflow_pyr.comp` — Multi-level pyramidal optical flow estimation with optional ST 2084 PQ luma encoding.

## Compute Shader Bindings & Push Constants

All shaders use `local_size = (8, 8, 1)` and descriptor set `0`. Push-constant structs in `src/` match the GLSL blocks byte-for-byte (verified with `static_assert`).

| Shader | Push Struct (Bytes) | Bindings (`set = 0`) |
| --- | --- | --- |
| `verglas_spatial_upscale.comp` | `VerglasSpatialPush` (32) | `0` input color, `1` output `rgba16f` image |
| `verglas_rcas.comp` | `VerglasRcasPush` (32) | `0` input color, `1` output `rgba16f` image |
| `verglas_temporal.comp` | `VerglasPushConstants` (80) | `0` curr color, `1` curr depth, `2` prev depth, `3` motion vec, `4` history color, `5` history meta, `6` reactive mask, `7` lock mask, `8` out color `rgba16f`, `9` out meta `rg16f` |
| `verglas_framegen.comp` | `VerglasFrameGenPush` / `VfgFrameGenPush` (48) | `0` prev frame, `1` curr frame, `2` prev depth, `3` curr depth, `4` mv prev->curr, `5` mv curr->prev, `6` reactive/HUD mask (`RG`), `7` out interp `rgba16f` |
| `verglas_luma_prep.comp` | `VerglasLumaPrepPush` / `VfgLumaPrepPush` (32) | `0` src color/pyramid, `1` motion vec, `2` dst pyramid `rg16f` |
| `verglas_reactive_mask.comp` | `VerglasReactiveMaskPush` (80) + `VerglasReactiveMaskUbo` (96) | `0` curr color, `1` curr depth, `2` motion vec, `3` aux mask, `4` out reactive mask `rgba16f`, `5` params UBO (`std140`) |
| `verglas_denoise_spec.comp` | `VerglasDenoisePush` (80) | `0` curr signal, `1` curr depth, `2` prev depth, `3` motion vec, `4` normal/roughness, `5` prev normal/roughness, `6` history signal, `7` history meta, `8` out signal `rgba16f`, `9` out meta `rg16f` |
| `verglas_depth_dilate.comp` | `VerglasDepthDilatePush` (48) | `0` depth, `1` motion vec, `2` out dilated MV `rg16f`, `3` out stability `rg16f` |
| `verglas_optflow_pyr.comp` | `VerglasOptFlowPush` (48) | `0` prev luma, `1` curr luma, `2` coarse flow, `3` out flow `rgba16f` |

In `verglas_temporal.comp`, `reset_history` bit `0` resets temporal history, bit `1` selects reversed-Z depth, bit `2` disables perceptual weighting, and bit `3` disables velocity-factor suppression. In `verglas_framegen.comp`, `flags` bit `0` resets on scene cut, bit `1` selects reversed-Z depth, bit `2` selects legacy current-frame fallback, and bit `3` treats `u_curr_frame.a` as an additional UI exclusion mask.

## Building & Testing

```sh
hlc test -I src tests/
hlc --shared --no-gc -O2 --emit-c-header build/verglas.h src/verglas.hln -o build/libverglas.so
hlc --freestanding -c -O2 src/verglas.hln -o build/verglas.o
hlc -O3 --no-gc -I src tools/verglas_bench.hln -o build/verglas_bench
```

Compile all compute shaders to SPIR-V (and validate with `spirv-val` or cross-compile to HLSL/MSL/WGSL when `spirv-cross` or `naga` are installed):

```sh
./scripts/build_shaders.sh
```

## License

Licensed under the [Apache License, Version 2.0](LICENSE) (`Apache-2.0`); see [NOTICE](NOTICE) and [CHANGELOG.md](CHANGELOG.md).
