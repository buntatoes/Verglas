# Changelog

All notable changes to `verglas` are documented in this file.

## [Unreleased]

### Changed
- Relicensed `verglas` under the Apache License, Version 2.0 (`Apache-2.0`).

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
