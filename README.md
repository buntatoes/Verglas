<p align="center">
  <img src="assets/verglas-logo.png" width="136" alt="Verglas Logo" />
</p>

<h1 align="center">Verglas</h1>

<p align="center">
  <a href="LICENSE"><img alt="License: Apache-2.0" src="https://img.shields.io/badge/License-Apache--2.0-blue.svg" /></a>
</p>

Real-time temporal upscaling, frame generation, and hybrid ray tracing written in H, V, HV, and GLSL/SPIR-V.

## Architecture

Verglas splits its runtime, tooling, and verification across four layers:

- **H core (`src/*.hln`, `include/verglas.h`):** Freestanding, `@[nogc]` upscaling and frame-generation library (`verglas_core.o`) with zero libc, libm, or GC dependencies. Handles quality presets, Halton(2, 3) jitter, dynamic resolution scaling, scene-cut detection, reactive masks, specular/volumetric denoising, optical flow, and frame pacing.
- **V Fast-RT core, bindings & CLI (`src/verglas_pt.v`, `bindings/v/verglas/`, `tools/verglas_cli.v`):** Freestanding zero-GC (`-gc none -no-builtin`) Fast-RT implementation (`verglas_pt.o`) covering 2-level SAH BVH construction, CPU reference tracing, cascaded L1 spherical-harmonics probe volumes, R2 sampling, and the 32-bit render-settings codec. Links with `verglas_core.o` into a unified C99 ABI (`libverglas.so`, `libverglas.a`, `verglas.o`), alongside native V bindings and `verglas-cli` for ABI inspection and shader builds.
- **HV verifier (`tools/verglas_verify.hlv`):** Sandboxed SPIR-V artifact verifier built with HV ("H Vigil") under `--policy=strict`. Runs inside a locked-down dual-plane Target process with `Cap.fs_read` scoped strictly to `build/shaders/`.
- **Vulkan compute shaders (`shaders/*.comp`):** 16 compute shaders covering spatial/temporal upscaling, sharpening, optical flow, frame interpolation, denoising, and Fast-RT path tracing (both `VK_KHR_ray_query` and software compute BVH paths).

## What It Includes

### Upscaling, Sharpening & Temporal Reconstruction

- Quality presets (`NativeAA` 1.0x through `UltraPerformance` 3.0x) with even-clamped render extents (`>= 64x64`) and an asymmetric dynamic resolution controller (`src/verglas_drs.hln`).
- Halton(2, 3) sub-pixel camera jitter with automatic phase-length scaling, column-major projection matrix helpers, and automatic scene-cut detection across teleports, FOV jumps, exposure shifts, and resizes (`src/verglas_cut_detect.hln`).
- Elliptical Lanczos-2 spatial upscaling in perceptual `sqrt` HDR space (`verglas_spatial_upscale.comp`), contrast-damped 5-tap Laplacian sharpening (`verglas_rcas.comp`), and temporal super-resolution with separable 4x4 Catmull-Rom history reprojection and YCoCg variance clipping (`verglas_temporal.comp`).
- 3-channel reactive/transparency/thin-edge masks (`src/verglas_masks.hln`, `verglas_reactive_mask.comp`), closest-depth motion-vector dilation (`verglas_depth_dilate.comp`), and half-resolution specular/volumetric temporal + cross-bilateral denoising (`src/verglas_denoise.hln`, `verglas_denoise_spec.comp`).

### Optical Flow & Frame Generation

- Multi-level pyramidal optical flow (`src/verglas_optflow.hln`, `verglas_optflow_pyr.comp`), luminance-pyramid bridge (`src/verglas_framegen_bridge.hln`, `verglas_luma_prep.comp`), frame pacing (`src/verglas_pacing.hln`), and bidirectional frame interpolation with depth-aware disocclusion handling (`verglas_framegen.comp`).

### Fast-RT Hybrid Path Tracing

- Freestanding 2-level SAH BVH builder (BLAS + TLAS), CPU reference ray tracer, R2 quasi-random sampling, and 32-bit render-settings codec implemented in zero-GC V (`src/verglas_pt.v`).
- Dual-backend GPU ray tracing: Vulkan 1.2 `VK_KHR_ray_query` (`verglas_pt_trace_rq.comp`, `verglas_pt_probes_rq.comp`) with an automatic Vulkan 1.0 software BVH compute fallback (`verglas_pt_trace.comp`, `verglas_pt_probes.comp`).
- Cascaded world-space L1 spherical-harmonics irradiance probe volume (two toroidal `32x10x32` cascades at `2.25m` and `6.75m` spacing, 20,480 probes total), screen-space Hi-Z first-hit reflection tracing, optional checkerboard scheduling, temporal reprojection (`verglas_pt_temporal.comp`), 3x3 edge-avoiding a-trous denoising (`verglas_pt_atrous.comp`), and physically based compositing (`verglas_pt_compose.comp`).

## Compute Shader Bindings & Push Constants

All image-space shaders use `local_size = (8, 8, 1)` and probe-update shaders use `local_size = (64, 1, 1)`, all on descriptor set `0`. Struct sizes in `src/` and `include/verglas.h` are checked at compile time with `static_assert`.

| Shader | Push / UBO Structs (Bytes) | Bindings (`set = 0`) |
| --- | --- | --- |
| `verglas_spatial_upscale.comp` | `VerglasSpatialPush` (32) | `0` input color, `1` out `rgba16f` |
| `verglas_rcas.comp` | `VerglasRcasPush` (32) | `0` input color, `1` out `rgba16f` |
| `verglas_temporal.comp` | `VerglasPushConstants` (80) | `0` curr color, `1` curr depth, `2` prev depth, `3` MV, `4` hist color, `5` hist meta, `6` reactive, `7` lock, `8` out color `rgba16f`, `9` out meta `rg16f` |
| `verglas_framegen.comp` | `VerglasFrameGenPush` (48) | `0` prev color, `1` curr color, `2` prev depth, `3` curr depth, `4` MV prev->curr, `5` MV curr->prev, `6` reactive/HUD, `7` out interp `rgba16f` |
| `verglas_luma_prep.comp` | `VerglasLumaPrepPush` (32) | `0` src color/pyramid, `1` MV, `2` dst pyramid `rg16f` |
| `verglas_reactive_mask.comp` | `VerglasReactiveMaskPush` (80), `VerglasReactiveMaskUbo` (96) | `0` curr color, `1` curr depth, `2` MV, `3` aux mask, `4` out reactive `rgba16f`, `5` params UBO |
| `verglas_denoise_spec.comp` | `VerglasDenoisePush` (80) | `0` curr sig, `1` curr depth, `2` prev depth, `3` MV, `4` curr norm/rough, `5` prev norm/rough, `6` hist sig, `7` hist meta, `8` out sig `rgba16f`, `9` out meta `rg16f` |
| `verglas_depth_dilate.comp` | `VerglasDepthDilatePush` (48) | `0` depth, `1` MV, `2` out dilated MV `rg16f`, `3` out stability `rg16f` |
| `verglas_optflow_pyr.comp` | `VerglasOptFlowPush` (48) | `0` prev luma, `1` curr luma, `2` coarse flow, `3` out flow `rgba16f` |
| `verglas_pt_probes.comp` | `VerglasPtSceneUbo` (304), `VerglasPtProbeUbo` (128) | `0` env cube, `1` scene UBO, `2` probe UBO, `3` TLAS nodes, `4` TLAS insts, `5` BLAS nodes, `6` BLAS tris, `7` point lights, `8` in probes, `9` out probes |
| `verglas_pt_probes_rq.comp` | `VerglasPtSceneUbo` (304), `VerglasPtProbeUbo` (128) | `0` env cube, `1` scene UBO, `2` probe UBO, `3` `accelerationStructureEXT` TLAS, `4` inst meta, `5` BLAS tris, `6` point lights, `7` in probes, `8` out probes |
| `verglas_pt_trace.comp` | `VerglasPtSceneUbo` (304), `VerglasPtProbeUbo` (128) | `0` HDR, `1` gbuf mat, `2` gbuf albedo, `3` depth, `4` env cube, `5` Hi-Z, `6` scene UBO, `7` probe UBO, `8` TLAS nodes, `9` TLAS insts, `10` BLAS nodes, `11` BLAS tris, `12` lights, `13` probes, `14` out diff `rgba16f`, `15` out spec `rgba16f` |
| `verglas_pt_trace_rq.comp` | `VerglasPtSceneUbo` (304), `VerglasPtProbeUbo` (128) | `0` HDR, `1` gbuf mat, `2` gbuf albedo, `3` depth, `4` env cube, `5` Hi-Z, `6` scene UBO, `7` probe UBO, `8` `accelerationStructureEXT` TLAS, `9` inst meta, `10` BLAS tris, `11` lights, `12` probes, `13` out diff `rgba16f`, `14` out spec `rgba16f` |
| `verglas_pt_temporal.comp` | `VerglasPtTemporalPush` (48) | `0` raw diff, `1` raw spec, `2` gbuf mat, `3` depth, `4` MV, `5` hist diff, `6` hist spec, `7` hist meta, `8` prev gbuf, `9` out diff, `10` out spec, `11` out meta `rg16f`, `12` out gbuf |
| `verglas_pt_atrous.comp` | `VerglasPtAtrousPush` (48) | `0` in diff, `1` in spec, `2` gbuf mat, `3` depth, `4` meta, `5` out diff `rgba16f`, `6` out spec `rgba16f` |
| `verglas_pt_compose.comp` | `VerglasPtComposePush` (48), `VerglasPtSceneUbo` (304) | `0` local HDR, `1` gbuf mat, `2` gbuf albedo, `3` depth, `4` pt diff, `5` pt spec, `6` BRDF LUT, `7` prefilter cube, `8` scene UBO, `9` out HDR `rgba16f` |

In `verglas_temporal.comp`, `reset_history` bit `0` resets history, bit `1` enables reversed-Z depth, bit `2` disables perceptual weighting, and bit `3` disables velocity-factor suppression. In `verglas_framegen.comp`, `flags` bit `0` resets on scene cut, bit `1` enables reversed-Z depth, bit `2` selects current-frame fallback, and bit `3` treats `u_curr_frame.a` as a UI exclusion mask.

## Building & Testing

Run the full H, C99, shader, V, and HV verification suite with `make`:

```sh
make test
```

Individual targets and commands:

```sh
# H core tests and freestanding object
hlc test -I src tests
hlc --freestanding --pic -c -O2 -I src src/verglas.hln -o build/verglas_core.o

# V Fast-RT core, combined H+V libraries, bindings, and CLI
v test src/
make lib static freestanding
v test bindings/v/verglas/
v -prod tools/verglas_cli.v -o build/verglas-cli
./build/verglas-cli info
./build/verglas-cli build-shaders
./build/verglas-cli inspect-spv build/shaders

# Compute shaders (Vulkan 1.2 enabled automatically for *_rq.comp)
./scripts/build_shaders.sh

# HV sandboxed SPIR-V artifact verifier
hvc check --policy=strict tools/verglas_verify.hlv
hvc build --policy=strict tools/verglas_verify.hlv -o build/verglas-verify
./build/verglas-verify
```

## License

Licensed under the [Apache License, Version 2.0](LICENSE) (`Apache-2.0`); see [NOTICE](NOTICE) and [CHANGELOG.md](CHANGELOG.md).
