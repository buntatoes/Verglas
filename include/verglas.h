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

/* ---------------------------------------------------------------------------
 * Verglas Fast-RT: 2-level SAH BVH, Cascaded L1 SH Probe Volume & RT Presets
 * --------------------------------------------------------------------------- */

typedef struct VerglasPtTri {
  float v0[4];
  float e1[4];
  float e2[4];
  float nrm_area[4];
} VerglasPtTri;

typedef struct VerglasPtBvhNode {
  float bmin_x;
  float bmin_y;
  float bmin_z;
  uint32_t left_first;
  float bmax_x;
  float bmax_y;
  float bmax_z;
  uint32_t prim_count;
} VerglasPtBvhNode;

typedef struct VerglasPtInstance {
  float inv_r0[4];
  float inv_r1[4];
  float inv_r2[4];
  float nrm_r0[4];
  float nrm_r1[4];
  float nrm_r2[4];
  float albedo_rough[4];
  float emissive_metal[4];
  float aabb_min_id[4];
  float aabb_max_pad[4];
} VerglasPtInstance;

typedef struct VerglasPtInstanceMeta {
  float albedo_rough[4];
  float emissive_metal[4];
  uint32_t tri_base;
  uint32_t flags;
  uint32_t entity_tag;
  uint32_t pad0;
} VerglasPtInstanceMeta;

typedef struct VerglasPtSceneUbo {
  float inv_view_proj[16];
  float view_proj[16];
  float cam_world_time[4];
  float sun_dir_int[4];
  float sun_col_ang[4];
  float amb_col_fog[4];
  float fog_col_wet[4];
  float sky_zen_ambw[4];
  float sky_hor_fogs[4];
  uint32_t dims[4];
  uint32_t counts[4];
  float pt_cfg[4];
  uint32_t pt_flags[4];
} VerglasPtSceneUbo;

typedef struct VerglasPtProbe {
  float sh_r[4];
  float sh_g[4];
  float sh_b[4];
  float meta[4];
} VerglasPtProbe;

typedef struct VerglasPtProbeUbo {
  int32_t c0_origin[4];
  int32_t c1_origin[4];
  int32_t c0_prev_origin[4];
  int32_t c1_prev_origin[4];
  uint32_t grid_dims[4];
  float spacings[4];
  uint32_t slice_cfg[4];
  float hyst_cfg[4];
} VerglasPtProbeUbo;

typedef struct VerglasPtTemporalPush {
  uint32_t pt_w;
  uint32_t pt_h;
  uint32_t ren_w;
  uint32_t ren_h;
  float near_z;
  float far_z;
  float max_hist_frames;
  uint32_t reset_history;
  uint32_t frame_index;
  uint32_t pt_mode;
  uint32_t rt_flags;
  uint32_t checkerboard;
} VerglasPtTemporalPush;

typedef struct VerglasPtAtrousPush {
  uint32_t pt_w;
  uint32_t pt_h;
  uint32_t ren_w;
  uint32_t ren_h;
  int32_t step_size;
  int32_t iter_index;
  float near_z;
  float far_z;
  float phi_depth;
  float phi_normal;
  float phi_rough;
  uint32_t rt_flags;
} VerglasPtAtrousPush;

typedef struct VerglasPtComposePush {
  uint32_t ren_w;
  uint32_t ren_h;
  uint32_t pt_w;
  uint32_t pt_h;
  float near_z;
  float far_z;
  float ibl_gain;
  uint32_t pt_mode;
  float rain_wetness;
  float dusk_fac;
  float night_fac;
  uint32_t has_ibl;
} VerglasPtComposePush;

typedef struct VerglasPtQualityParams {
  uint32_t mode;
  uint32_t spp;
  uint32_t max_bounces;
  uint8_t full_res;
  uint8_t checkerboard;
  uint8_t pad0;
  uint8_t pad1;
  uint32_t atrous_iters;
  float max_hist_frames;
  float sun_ang_rad;
} VerglasPtQualityParams;

typedef struct VerglasRenderSettingsDecoded {
  uint32_t scale_qual;
  uint32_t aa_backend;
  uint32_t gfx_preset;
  uint32_t rt_quality;
  uint32_t rt_flags;
  uint32_t rcas_sharpness_pct;
  uint32_t drs_fps_code;
  uint32_t drs_target_fps;
  uint8_t drs_enabled;
  uint8_t rt_flags_explicit;
  uint8_t pad0;
  uint8_t pad1;
} VerglasRenderSettingsDecoded;

typedef struct VerglasPtPrimInfo {
  float bmin_x;
  float bmin_y;
  float bmin_z;
  float cx;
  float bmax_x;
  float bmax_y;
  float bmax_z;
  float cy;
  float cz;
  uint32_t orig_idx;
} VerglasPtPrimInfo;

typedef struct VerglasPtHitCpu {
  uint32_t inst_idx;
  uint32_t tri_idx;
  float t;
  float nx;
  float ny;
  float nz;
  uint8_t hit;
  uint8_t pad0;
  uint8_t pad1;
  uint8_t pad2;
} VerglasPtHitCpu;

VERGLAS_STATIC_ASSERT(sizeof(VerglasPtTri) == 64u, "VerglasPtTri must be 64 bytes");
VERGLAS_STATIC_ASSERT(sizeof(VerglasPtBvhNode) == 32u, "VerglasPtBvhNode must be 32 bytes");
VERGLAS_STATIC_ASSERT(sizeof(VerglasPtInstance) == 160u, "VerglasPtInstance must be 160 bytes");
VERGLAS_STATIC_ASSERT(sizeof(VerglasPtInstanceMeta) == 48u, "VerglasPtInstanceMeta must be 48 bytes");
VERGLAS_STATIC_ASSERT(sizeof(VerglasPtSceneUbo) == 304u, "VerglasPtSceneUbo must be 304 bytes");
VERGLAS_STATIC_ASSERT(sizeof(VerglasPtProbe) == 64u, "VerglasPtProbe must be 64 bytes");
VERGLAS_STATIC_ASSERT(sizeof(VerglasPtProbeUbo) == 128u, "VerglasPtProbeUbo must be 128 bytes");
VERGLAS_STATIC_ASSERT(sizeof(VerglasPtTemporalPush) == 48u, "VerglasPtTemporalPush must be 48 bytes");
VERGLAS_STATIC_ASSERT(sizeof(VerglasPtAtrousPush) == 48u, "VerglasPtAtrousPush must be 48 bytes");
VERGLAS_STATIC_ASSERT(sizeof(VerglasPtComposePush) == 48u, "VerglasPtComposePush must be 48 bytes");
VERGLAS_STATIC_ASSERT(sizeof(VerglasPtQualityParams) == 28u, "VerglasPtQualityParams must be 28 bytes");
VERGLAS_STATIC_ASSERT(sizeof(VerglasRenderSettingsDecoded) == 36u, "VerglasRenderSettingsDecoded must be 36 bytes");
VERGLAS_STATIC_ASSERT(sizeof(VerglasPtPrimInfo) == 40u, "VerglasPtPrimInfo must be 40 bytes");
VERGLAS_STATIC_ASSERT(sizeof(VerglasPtHitCpu) == 28u, "VerglasPtHitCpu must be 28 bytes");

uint32_t verglas_pt_flag_double_sided(void);
uint32_t verglas_pt_flag_cast_shadow(void);
uint32_t verglas_pt_flag_emissive(void);
uint32_t verglas_pt_rt_shadows(void);
uint32_t verglas_pt_rt_reflections(void);
uint32_t verglas_pt_rt_gi(void);
uint32_t verglas_pt_rt_all(void);
uint32_t verglas_pt_probe_count(void);
float verglas_pt_probe_c0_spacing(void);
float verglas_pt_probe_c1_spacing(void);

VerglasPtQualityParams verglas_pt_quality_params(uint32_t pt_mode);
uint32_t verglas_pt_drs_target_fps_for_code(uint32_t code);
uint32_t verglas_pt_pack_render_settings(
  uint32_t scale_qual,
  uint32_t aa_backend,
  uint32_t rcas_pct,
  uint32_t drs_enabled,
  uint32_t drs_fps_code,
  uint32_t gfx_preset,
  uint32_t rt_quality,
  uint32_t rt_flags,
  uint32_t rt_explicit
);
VerglasRenderSettingsDecoded verglas_pt_decode_render_settings(uint32_t reserved);
float verglas_pt_u32_to_f32_bits(uint32_t u);
uint32_t verglas_pt_f32_to_u32_bits(float f);
void verglas_pt_r2_sample(uint32_t index, float *out_x, float *out_y);

uint32_t verglas_pt_build_blas(
  const uint8_t *verts_bytes,
  uint32_t vert_count,
  uintptr_t vert_stride,
  const uint32_t *indices,
  uint32_t index_count,
  VerglasPtBvhNode *out_nodes,
  uint32_t max_nodes,
  VerglasPtTri *out_tris,
  uint32_t max_tris,
  uint32_t *out_tri_count,
  VerglasPtPrimInfo *scratch_prims,
  VerglasPtTri *scratch_tris
);
uint32_t verglas_pt_build_tlas(
  const VerglasPtInstance *in_insts,
  uint32_t inst_count,
  VerglasPtBvhNode *out_nodes,
  uint32_t max_nodes,
  VerglasPtInstance *out_insts,
  VerglasPtPrimInfo *scratch_prims
);
uint32_t verglas_pt_fill_instance_xform(
  const float *model_m,
  float lmin_x, float lmin_y, float lmin_z,
  float lmax_x, float lmax_y, float lmax_z,
  VerglasPtInstance *dst
);
VerglasPtHitCpu verglas_pt_trace_tlas_cpu(
  float ox, float oy, float oz,
  float dx, float dy, float dz,
  float tmin, float tmax_in,
  const VerglasPtBvhNode *tlas_nodes,
  uint32_t tlas_node_cnt,
  const VerglasPtInstance *tlas_insts,
  const VerglasPtBvhNode *blas_nodes,
  const VerglasPtTri *blas_tris,
  uint32_t any_hit
);

uint32_t verglas_pt_probe_toroidal_idx(uint32_t cascade, int32_t gx, int32_t gy, int32_t gz);
void verglas_pt_probe_snap_origin(float cam_x, float cam_y, float cam_z, float spacing, int32_t *out_origin);
uint32_t verglas_pt_update_probe_cascades(
  float cam_x, float cam_y, float cam_z,
  int32_t *io_c0_origin,
  int32_t *io_c1_origin,
  int32_t *out_c0_prev,
  int32_t *out_c1_prev,
  uint32_t reset_all
);
void verglas_pt_sh_accum_dir(
  VerglasPtProbe *probe,
  float dx, float dy, float dz,
  float rad_r, float rad_g, float rad_b,
  float solid_angle_w
);
void verglas_pt_sh_eval_irradiance(
  const VerglasPtProbe *probe,
  float nx, float ny, float nz,
  float *out_rgb
);

#ifdef __cplusplus
}
#endif

#endif /* VERGLAS_H */
