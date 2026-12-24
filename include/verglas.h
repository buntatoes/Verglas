/* SPDX-License-Identifier: Apache-2.0
 * Copyright 2026 buntatoes
 *
 * Public C99 ABI header for libverglas (temporal upscaling, sharpening,
 * motion-vector reprojection, and frame-generation pacing core).
 */

#ifndef VERGLAS_H
#define VERGLAS_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define VERGLAS_ABI_VERSION 1u

#if defined(__STDC_VERSION__) && __STDC_VERSION__ >= 201112L
#define VERGLAS_STATIC_ASSERT(cond, msg) _Static_assert((cond), msg)
#elif defined(__cplusplus) && __cplusplus >= 201103L
#define VERGLAS_STATIC_ASSERT(cond, msg) static_assert((cond), msg)
#else
#define VERGLAS_STATIC_ASSERT_JOIN_(a, b) a##b
#define VERGLAS_STATIC_ASSERT_JOIN(a, b) VERGLAS_STATIC_ASSERT_JOIN_(a, b)
#define VERGLAS_STATIC_ASSERT(cond, msg) \
  typedef char VERGLAS_STATIC_ASSERT_JOIN(verglas_static_assert_line_, __LINE__)[(cond) ? 1 : -1]
#endif

/* Quality preset identifiers (exact uint32_t ABI representation). */
typedef uint32_t VerglasQuality;
enum {
  VERGLAS_QUALITY_NATIVE_AA         = 0u,
  VERGLAS_QUALITY_ULTRA_QUALITY     = 1u,
  VERGLAS_QUALITY_QUALITY           = 2u,
  VERGLAS_QUALITY_BALANCED          = 3u,
  VERGLAS_QUALITY_PERFORMANCE       = 4u,
  VERGLAS_QUALITY_ULTRA_PERFORMANCE = 5u
};

/* Frame-generation state machine values (exact uint32_t ABI representation). */
typedef uint32_t VerglasFrameGenState;
enum {
  VERGLAS_FG_STATE_DISABLED     = 0u,
  VERGLAS_FG_STATE_READY        = 1u,
  VERGLAS_FG_STATE_INTERPOLATED = 2u,
  VERGLAS_FG_STATE_RESET_ON_CUT = 3u
};

typedef struct VerglasExtent {
  uint32_t width;
  uint32_t height;
} VerglasExtent;

typedef struct VerglasVec2 {
  float x;
  float y;
} VerglasVec2;

typedef struct VerglasVec3 {
  float x;
  float y;
  float z;
} VerglasVec3;

typedef struct VerglasMat4 {
  float m[16];
} VerglasMat4;

typedef struct VerglasReprojectResult {
  float prev_uv_x;
  float prev_uv_y;
  float velocity_x;
  float velocity_y;
  float expected_prev_depth;
  uint32_t valid;
} VerglasReprojectResult;

typedef struct VerglasFrameGenContext {
  VerglasFrameGenState state;
  uint32_t frame_index;
  float prev_avg_luma;
  float prev_motion_energy;
  float cut_threshold_luma;
  float cut_threshold_motion;
  float confidence;
  uint32_t warmup_frames;
  uint32_t interpolated_count;
  uint32_t cut_count;
  float pacing_interval_ms;
  uint32_t enabled;
} VerglasFrameGenContext;

typedef struct VerglasColorClampResult {
  float r;
  float g;
  float b;
  float blend_weight;
  uint32_t disoccluded;
} VerglasColorClampResult;

typedef struct VerglasPushConstants {
  uint32_t render_width;
  uint32_t render_height;
  uint32_t output_width;
  uint32_t output_height;
  float jitter_x;
  float jitter_y;
  float prev_jitter_x;
  float prev_jitter_y;
  float rcas_attenuation;
  float delta_time_ms;
  uint32_t reset_history;
  uint32_t frame_index;
  float motion_scale_x;
  float motion_scale_y;
  float near_plane;
  float far_plane;
  float pre_exposure;
  float prev_pre_exposure;
  float velocity_factor;
  float min_disocc_accum;
} VerglasPushConstants;

typedef struct VerglasSpatialPush {
  uint32_t render_width;
  uint32_t render_height;
  uint32_t output_width;
  uint32_t output_height;
  float uv_max_x;
  float uv_max_y;
  float lobe_strength;
  float hdr_scale;
} VerglasSpatialPush;

typedef struct VerglasRcasPush {
  uint32_t output_width;
  uint32_t output_height;
  float inv_output_width;
  float inv_output_height;
  float sharpness_norm;
  float peak_limit;
  float noise_floor;
  float pad0;
} VerglasRcasPush;

typedef struct VerglasFrameGenPush {
  uint32_t output_width;
  uint32_t output_height;
  float inv_output_width;
  float inv_output_height;
  float motion_scale_x;
  float motion_scale_y;
  float interp_t;
  float near_plane;
  float far_plane;
  float global_confidence;
  uint32_t flags;
  uint32_t pad0;
} VerglasFrameGenPush;

typedef struct VerglasLumaPrepPush {
  uint32_t src_width;
  uint32_t src_height;
  uint32_t dst_width;
  uint32_t dst_height;
  float motion_scale_x;
  float motion_scale_y;
  uint32_t level;
  float exposure_bias;
} VerglasLumaPrepPush;

VERGLAS_STATIC_ASSERT(sizeof(VerglasExtent) == 8u, "VerglasExtent must be 8 bytes");
VERGLAS_STATIC_ASSERT(sizeof(VerglasMat4) == 64u, "VerglasMat4 must be 64 bytes");
VERGLAS_STATIC_ASSERT(sizeof(VerglasPushConstants) == 80u, "VerglasPushConstants must be 80 bytes");
VERGLAS_STATIC_ASSERT(sizeof(VerglasSpatialPush) == 32u, "VerglasSpatialPush must be 32 bytes");
VERGLAS_STATIC_ASSERT(sizeof(VerglasRcasPush) == 32u, "VerglasRcasPush must be 32 bytes");
VERGLAS_STATIC_ASSERT(sizeof(VerglasFrameGenPush) == 48u, "VerglasFrameGenPush must be 48 bytes");
VERGLAS_STATIC_ASSERT(sizeof(VerglasLumaPrepPush) == 32u, "VerglasLumaPrepPush must be 32 bytes");

/* ABI & quality preset scaling */
uint32_t verglas_abi_version(void);
float verglas_quality_scale_factor(uint32_t quality);
VerglasExtent verglas_scaled_extent(uint32_t out_w, uint32_t out_h, uint32_t quality);

/* Halton(2, 3) camera jitter sequence & projection matrix offset */
float verglas_halton(uint32_t index, uint32_t base);
uint32_t verglas_jitter_phase_count(uint32_t render_w, uint32_t out_w);
uint32_t verglas_jitter_offset_scaled(
  uint32_t frame_idx,
  uint32_t render_w,
  uint32_t render_h,
  uint32_t out_w,
  uint32_t out_h,
  float *out_jx,
  float *out_jy
);
uint32_t verglas_jitter_offset(
  uint32_t frame_idx,
  uint32_t render_w,
  uint32_t render_h,
  float *out_jx,
  float *out_jy
);
VerglasVec2 verglas_jitter_ndc(
  uint32_t frame_idx,
  uint32_t render_w,
  uint32_t render_h,
  uint32_t out_w,
  uint32_t out_h
);
void verglas_apply_jitter_mat4_ndc(VerglasMat4 *proj, float jx_ndc, float jy_ndc);
void verglas_apply_jitter_mat4(
  VerglasMat4 *proj,
  float jitter_px_x,
  float jitter_px_y,
  uint32_t render_w,
  uint32_t render_h
);

/* Perceptual Laplacian sharpening gain helpers */
float verglas_rcas_sharpness_stop(float sharpness_norm);
float verglas_rcas_stops_from_percent(float percent);
float verglas_rcas_peak_limit(void);

/* Depth linearization, motion-vector reprojection & YCoCg variance clamping */
float verglas_linearize_depth(
  float depth,
  float near_plane,
  float far_plane,
  uint32_t reversed_z
);
float verglas_depth_delta_confidence(
  float curr_lin_depth,
  float prev_lin_depth,
  float threshold_rel
);
VerglasReprojectResult verglas_reproject_uv(
  float uv_x,
  float uv_y,
  float vel_x,
  float vel_y,
  float motion_scale_x,
  float motion_scale_y,
  float curr_depth,
  float prev_depth
);
VerglasReprojectResult verglas_unproject_reproject(
  float uv_x,
  float uv_y,
  float depth,
  VerglasMat4 *inv_curr_vp,
  VerglasMat4 *prev_vp
);
VerglasVec3 verglas_rgb_to_ycocg(float r, float g, float b);
VerglasVec3 verglas_ycocg_to_rgb(float y, float co, float cg);
VerglasColorClampResult verglas_temporal_clamp_ycocg(
  float hist_r,
  float hist_g,
  float hist_b,
  float *curr_samples,
  uint32_t sample_count,
  float gamma,
  float curr_lin_depth,
  float prev_lin_depth,
  float reactive,
  float lock_val
);

/* Frame-generation pacing & optical-flow confidence state machine */
uint32_t verglas_detect_scene_cut(
  float prev_luma,
  float curr_luma,
  float motion_energy,
  float luma_thresh,
  float motion_thresh
);
void verglas_fg_init(
  VerglasFrameGenContext *ctx,
  uint32_t enabled,
  float cut_luma_thresh,
  float cut_motion_thresh
);
void verglas_fg_set_enabled(VerglasFrameGenContext *ctx, uint32_t enabled);
void verglas_fg_force_reset(VerglasFrameGenContext *ctx);
VerglasFrameGenState verglas_fg_step(
  VerglasFrameGenContext *ctx,
  float curr_avg_luma,
  float motion_energy,
  float base_frame_time_ms,
  float optical_flow_confidence
);

/* Temporal stability helpers */
float verglas_pre_exposure_ratio(float curr_pre_exp, float prev_pre_exp);
float verglas_karis_weight(float r, float g, float b);
float verglas_velocity_factor_weight(
  float vel_px,
  float velocity_factor,
  float luma_diff_norm
);
float verglas_disocclusion_accum(
  float rel_depth_delta,
  float min_disocc_accum,
  float base_hist_weight
);

/* GPU push-constant builders */
VerglasPushConstants verglas_build_temporal_push_ex(
  uint32_t render_w,
  uint32_t render_h,
  uint32_t output_w,
  uint32_t output_h,
  uint32_t frame_idx,
  float sharpness_norm,
  float delta_time_ms,
  uint32_t flags,
  float near_plane,
  float far_plane,
  float pre_exposure,
  float prev_pre_exposure,
  float velocity_factor,
  float min_disocc_accum
);
VerglasPushConstants verglas_build_push_constants(
  uint32_t render_w,
  uint32_t render_h,
  uint32_t output_w,
  uint32_t output_h,
  uint32_t frame_idx,
  float sharpness_norm,
  float delta_time_ms,
  uint32_t reset_history,
  float near_plane,
  float far_plane
);

#ifdef __cplusplus
}
#endif

#endif /* VERGLAS_H */
