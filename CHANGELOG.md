# Changelog

All notable changes to `verglas` are documented in this file.

## [Unreleased]

### Changed
- Relicensed `verglas` under the Apache License, Version 2.0 (`Apache-2.0`).
- Replaced `shaders/verglas_spatial_upscale.comp` with a clean-room 2x2 structure-tensor elliptical Lanczos-2 upscaler in `sqrt` HDR space (3x3 Sobel gradients, closed-form structure-tensor eigenvalues/coherence, 4x4 tangent/normal elliptical Lanczos-2 reconstruction, and 2x2 anti-ringing clamp), preserving the existing descriptor and `VerglasSpatialPush` ABI.
- Replaced `shaders/verglas_rcas.comp` and matching `verglas_rcas_*` helpers in `src/verglas.hln` with a clean-room contrast-damped 5-tap perceptual Laplacian sharpener in `sqrt` HDR space (`gain = clamp(sharpness, 0.0, 1.0) * 1.15`, smooth noise gate, halo damping, and 5-tap min/max clamping), preserving all existing exported C-ABI signatures and `VerglasRcasPush`.
- Replaced `sample_history_catmull_rom` in `shaders/verglas_temporal.comp` with a direct separable 4x4 Catmull-Rom evaluator using the classical 1974 cubic basis functions and 2x2 anti-ringing clamping.
- Added `SPDX-License-Identifier: Apache-2.0` headers across all seven compute shaders in `shaders/` and added `NOTICE` documenting original Apache-2.0 authorship and published computer graphics references.

### Added
- Standalone `@[nogc]` H core (`src/verglas.hln`) with C ABI exports (`--shared --no-gc --emit-c-header` and `--freestanding` object builds) and zero external runtime or libm dependencies.
- Quality preset definitions (`VerglasQuality`) and even-clamped extent computation (`verglas_scaled_extent`).
- Halton(2, 3) sub-pixel jitter generator with resolution-ratio cycle scaling and column-major projection matrix jitter helper (`verglas_apply_jitter_mat4`).
- Standard/reversed-Z depth linearization, velocity and matrix reprojection helpers, RCAS sharpness attenuation math, and YCoCg variance clamping / disocclusion rejection routines.
- Frame-generation pacing and optical-flow confidence state machine (`VerglasFrameGenState`) with scene-cut detection (`verglas_detect_scene_cut`).
- Five GLSL 450 compute shaders (`shaders/`): spatial edge-adaptive Lanczos-2 upscaler, RCAS sharpener, temporal super-resolution, bidirectional frame interpolation, and luminance/motion downsample prep.
- Unit test suite (`tests/verglas_test.hln`) covering presets, extents, Halton distribution, jitter matrices, RCAS math, depth reprojection, frame-generation transitions, and YCoCg clamping.
- Byte-for-byte push-constant structs (`VerglasSpatialPush`, `VerglasRcasPush`, `VerglasPushConstants`, `VerglasFrameGenPush`, `VerglasLumaPrepPush`) with compile-time `static_assert` size checks aligned directly with `shaders/*.comp`.
- Upgraded temporal super-resolution (`verglas_temporal.comp`, 80-byte `VerglasPushConstants`): pre-exposure ratio normalization, Karis luminance weighting, cross-5 + variance YCoCg ray-box clipping, 5-tap Catmull-Rom anti-ringing clamp, velocity divergence tightening, velocity-factor instability suppression, configurable `min_disocc_accum` edge floor, dual-channel reactive/transparency mask support, and shading-change lock release.
- Upgraded `verglas_spatial_upscale.comp` (diagonal corner damping + `[1.0, 2.0]` stretch clamp), `verglas_rcas.comp` (perceptual `sqrt` HDR space + hard-edge halo taper), `verglas_framegen.comp` (background-biased disocclusion hole fill + luma-similarity confidence), and `verglas_luma_prep.comp` (fp16-safe HDR clamping).
- Fixed compute sampling gridlines and bilinear softening across `verglas_luma_prep.comp`, `verglas_rcas.comp`, `verglas_spatial_upscale.comp`, and `verglas_temporal.comp` (`texelFetch` when dimensions match exact texels, `aniso = 0` on flat luma regions, 4x4 Catmull-Rom reconstruction, and unjittered MV sampling).
- Added `@[nogc]` exported helpers: `verglas_pre_exposure_ratio`, `verglas_karis_weight`, `verglas_velocity_factor_weight`, `verglas_disocclusion_accum`, and `verglas_build_temporal_push_ex`.
- Added 3-channel reactive and thin-geometry stability mask module (`src/verglas_masks.hln`) and compute shader (`shaders/verglas_reactive_mask.comp`, 80-byte `VerglasReactiveMaskPush`, 96-byte `VerglasReactiveMaskUbo`, preset builders including `vmask_push_calm_water`, and reference channel evaluators) with unit tests (`tests/verglas_masks_test.hln`).
- Added dual-mode half-resolution temporal + cross-bilateral denoiser module (`src/verglas_denoise.hln`) and compute shader (`shaders/verglas_denoise_spec.comp`, 80-byte `VerglasDenoisePush`, specular/SSR and volumetric light-shaft modes, roughness-scaled history cap, and depth/normal/roughness disocclusion rejection) with unit tests (`tests/verglas_denoise_test.hln`).
- Added automatic camera-cut, teleport, FOV, exposure, time-of-day wrap, resize, and non-finite state detector (`src/verglas_cut_detect.hln`) with cooldown deferral, bypass masks, and unit tests (`tests/verglas_cut_detect_test.hln`).
- Added asymmetric dynamic resolution scaling controller (`src/verglas_drs.hln`) with trimmed-mean/EMA hitch rejection, even-clamped extent sizing, Halton phase length scaling, and RCAS sharpness guidance, plus unit tests (`tests/verglas_drs_test.hln`).
- Added frame-generation pacing and luminance-pyramid bridge (`src/verglas_framegen_bridge.hln`) matching `verglas_framegen.comp` (48-byte `VfgFrameGenPush`) and `verglas_luma_prep.comp` (32-byte `VfgLumaPrepPush`), with hysteresis gates and unit tests (`tests/verglas_framegen_bridge_test.hln`).
