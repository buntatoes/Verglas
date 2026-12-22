<p align="center">
  <img src="assets/verglas-logo.png" width="136" alt="Verglas Logo" />
</p>

<h1 align="center">Verglas</h1>

<p align="center">
  <a href="LICENSE"><img alt="License: Apache-2.0" src="https://img.shields.io/badge/License-Apache--2.0-blue.svg" /></a>
</p>

Temporal upscaling, spatial sharpening, and frame-generation library written in H with GLSL/SPIR-V compute shaders.

## Overview

`verglas` provides a freestanding, `@[nogc]` H core library and C ABI (`libverglas`) alongside Vulkan-ready compute shaders for real-time image reconstruction:

- **Quality presets & scaling:** `NativeAA` (1.0x), `UltraQuality` (1.3x), `Quality` (1.5x), `Balanced` (1.7x), `Performance` (2.0x), and `UltraPerformance` (3.0x) with even-clamped render extents (`>= 64x64`).
- **Sub-pixel camera jitter:** Halton(2, 3) sequences with automatic cycle-length scaling proportional to `(output_width / render_width)^2`, plus column-major projection matrix jitter helpers.
- **Depth & motion math:** Linearized depth helpers (standard and reversed-Z), UV velocity reprojection, 4x4 clip-to-previous-clip unprojection, YCoCg variance clipping, disocclusion rejection, and RCAS attenuation curves.
- **Frame-generation pacing:** Explicit state machine (`Disabled`, `Ready`, `Interpolated`, `ResetOnCut`) with scene-cut detection and optical-flow confidence gating.
- **Compute shaders (`shaders/`):**
  - `verglas_spatial_upscale.comp` — Directional edge-adaptive Lanczos-2 upscaling in perceptual `sqrt` HDR space with 2x2 deringing.
  - `verglas_rcas.comp` — 5-tap contrast-adaptive sharpening with anti-halo clamping.
  - `verglas_temporal.comp` — Temporal super-resolution with Halton unjittering, depth-dilated closest-pixel velocity fetch, Catmull-Rom 5-tap history reprojection, YCoCg variance clamping, disocclusion rejection, reactive mask blending, and lock mask stability.
  - `verglas_framegen.comp` — Bidirectional motion-vector frame interpolation with forward-backward consistency, depth-aware occlusion weighting, and reactive/HUD exclusion.
  - `verglas_luma_prep.comp` — Log-luminance and motion-energy downsample pyramid for scene-cut and confidence estimation.

## Compute Shader Bindings & Push Constants

All shaders use `local_size = (8, 8, 1)` and descriptor set `0`. Push-constant structs in `src/verglas.hln` match the GLSL blocks byte-for-byte.

| Shader | Push Struct (Bytes) | Bindings (`set = 0`) |
| --- | --- | --- |
| `verglas_spatial_upscale.comp` | `VerglasSpatialPush` (32) | `0` input color, `1` output `rgba16f` image |
| `verglas_rcas.comp` | `VerglasRcasPush` (32) | `0` input color, `1` output `rgba16f` image |
| `verglas_temporal.comp` | `VerglasPushConstants` (80) | `0` curr color, `1` curr depth, `2` prev depth, `3` motion vec, `4` history color, `5` history meta, `6` reactive mask, `7` lock mask, `8` out color `rgba16f`, `9` out meta `rg16f` |
| `verglas_framegen.comp` | `VerglasFrameGenPush` (48) | `0` prev frame, `1` curr frame, `2` prev depth, `3` curr depth, `4` mv prev->curr, `5` mv curr->prev, `6` reactive/HUD mask (`RG`), `7` out interp `rgba16f` |
| `verglas_luma_prep.comp` | `VerglasLumaPrepPush` (32) | `0` src color/pyramid, `1` motion vec, `2` dst pyramid `rg16f` |

In `verglas_temporal.comp`, `reset_history` bit `0` resets temporal history, bit `1` selects reversed-Z depth, bit `2` disables Karis luminance weighting, and bit `3` disables velocity-factor suppression. In `verglas_framegen.comp`, `flags` bit `0` resets on scene cut and bit `1` selects reversed-Z depth.

## Building & Testing

```sh
hlc test -I src tests/verglas_test.hln
hlc --shared --no-gc -O2 --emit-c-header build/verglas.h src/verglas.hln -o build/libverglas.so
hlc --freestanding -c -O2 src/verglas.hln -o build/verglas.o
```

Compile all compute shaders to SPIR-V:

```sh
for s in shaders/*.comp; do
  glslc -Werror -O "$s" -o "build/$(basename "$s").spv"
done
```

## License

Licensed under the [Apache License, Version 2.0](LICENSE) (`Apache-2.0`).
