// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 buntatoes
//
// Idiomatic V bindings for the freestanding H libverglas C ABI.

module verglas

#flag -I@VMODROOT/../../../include
#flag @VMODROOT/../../../build/verglas.o
#include "verglas.h"

pub enum Quality as u32 {
	native_aa         = 0
	ultra_quality     = 1
	quality           = 2
	balanced          = 3
	performance       = 4
	ultra_performance = 5
}

pub enum FrameGenState as u32 {
	disabled     = 0
	ready        = 1
	interpolated = 2
	reset_on_cut = 3
}

pub enum PtMode as u32 {
	off    = 0
	low    = 1
	medium = 2
	high   = 3
	ultra  = 4
}

@[typedef]
pub struct C.VerglasExtent {
pub mut:
	width  u32
	height u32
}

@[typedef]
pub struct C.VerglasVec2 {
pub mut:
	x f32
	y f32
}

@[typedef]
pub struct C.VerglasVec3 {
pub mut:
	x f32
	y f32
	z f32
}

@[typedef]
pub struct C.VerglasMat4 {
pub mut:
	m [16]f32
}

@[typedef]
pub struct C.VerglasReprojectResult {
pub mut:
	prev_uv_x           f32
	prev_uv_y           f32
	velocity_x          f32
	velocity_y          f32
	expected_prev_depth f32
	valid               u32
}

@[typedef]
pub struct C.VerglasFrameGenContext {
pub mut:
	state                u32
	frame_index          u32
	prev_avg_luma        f32
	prev_motion_energy   f32
	cut_threshold_luma   f32
	cut_threshold_motion f32
	confidence           f32
	warmup_frames        u32
	interpolated_count   u32
	cut_count            u32
	pacing_interval_ms   f32
	enabled              u32
}

@[typedef]
pub struct C.VerglasColorClampResult {
pub mut:
	r            f32
	g            f32
	b            f32
	blend_weight f32
	disoccluded  u32
}

@[typedef]
pub struct C.VerglasPushConstants {
pub mut:
	render_width      u32
	render_height     u32
	output_width      u32
	output_height     u32
	jitter_x          f32
	jitter_y          f32
	prev_jitter_x     f32
	prev_jitter_y     f32
	rcas_attenuation  f32
	delta_time_ms     f32
	reset_history     u32
	frame_index       u32
	motion_scale_x    f32
	motion_scale_y    f32
	near_plane        f32
	far_plane         f32
	pre_exposure      f32
	prev_pre_exposure f32
	velocity_factor   f32
	min_disocc_accum  f32
}

@[typedef]
pub struct C.VerglasPtQualityParams {
pub mut:
	mode            u32
	spp             u32
	max_bounces     u32
	full_res        u8
	checkerboard    u8
	pad0            u8
	pad1            u8
	atrous_iters    u32
	max_hist_frames f32
	sun_ang_rad     f32
}

@[typedef]
pub struct C.VerglasRenderSettingsDecoded {
pub mut:
	scale_qual         u32
	aa_backend         u32
	gfx_preset         u32
	rt_quality         u32
	rt_flags           u32
	rcas_sharpness_pct u32
	drs_fps_code       u32
	drs_target_fps     u32
	drs_enabled        u8
	rt_flags_explicit  u8
	pad0               u8
	pad1               u8
}

@[typedef]
pub struct C.VerglasPtProbe {
pub mut:
	sh_r [4]f32
	sh_g [4]f32
	sh_b [4]f32
	meta [4]f32
}

fn C.verglas_abi_version() u32
fn C.verglas_quality_scale_factor(quality u32) f32
fn C.verglas_scaled_extent(out_w u32, out_h u32, quality u32) C.VerglasExtent
fn C.verglas_halton(index u32, base u32) f32
fn C.verglas_jitter_phase_count(render_w u32, out_w u32) u32
fn C.verglas_jitter_offset_scaled(frame_idx u32, render_w u32, render_h u32, out_w u32, out_h u32, out_jx &f32, out_jy &f32) u32
fn C.verglas_rcas_sharpness_stop(sharpness_norm f32) f32
fn C.verglas_linearize_depth(depth f32, near_plane f32, far_plane f32, reversed_z u32) f32
fn C.verglas_rgb_to_ycocg(r f32, g f32, b f32) C.VerglasVec3
fn C.verglas_ycocg_to_rgb(y f32, co f32, cg f32) C.VerglasVec3
fn C.verglas_fg_init(ctx &C.VerglasFrameGenContext, enabled u32, cut_luma_thresh f32, cut_motion_thresh f32)
fn C.verglas_fg_step(ctx &C.VerglasFrameGenContext, curr_avg_luma f32, motion_energy f32, base_frame_time_ms f32, optical_flow_confidence f32) u32
fn C.verglas_build_push_constants(render_w u32, render_h u32, output_w u32, output_h u32, frame_idx u32, sharpness_norm f32, delta_time_ms f32, reset_history u32, near_plane f32, far_plane f32) C.VerglasPushConstants

fn C.verglas_pt_rt_shadows() u32
fn C.verglas_pt_rt_reflections() u32
fn C.verglas_pt_rt_gi() u32
fn C.verglas_pt_rt_all() u32
fn C.verglas_pt_probe_count() u32
fn C.verglas_pt_probe_c0_spacing() f32
fn C.verglas_pt_probe_c1_spacing() f32
fn C.verglas_pt_quality_params(pt_mode u32) C.VerglasPtQualityParams
fn C.verglas_pt_drs_target_fps_for_code(code u32) u32
fn C.verglas_pt_pack_render_settings(scale_qual u32, aa_backend u32, rcas_pct u32, drs_enabled u32, drs_fps_code u32, gfx_preset u32, rt_quality u32, rt_flags u32, rt_explicit u32) u32
fn C.verglas_pt_decode_render_settings(reserved u32) C.VerglasRenderSettingsDecoded
fn C.verglas_pt_r2_sample(index u32, out_x &f32, out_y &f32)
fn C.verglas_pt_probe_toroidal_idx(cascade u32, gx i32, gy i32, gz i32) u32
fn C.verglas_pt_update_probe_cascades(cam_x f32, cam_y f32, cam_z f32, io_c0_origin &i32, io_c1_origin &i32, out_c0_prev &i32, out_c1_prev &i32, reset_all u32) u32
fn C.verglas_pt_sh_accum_dir(probe &C.VerglasPtProbe, dx f32, dy f32, dz f32, rad_r f32, rad_g f32, rad_b f32, solid_angle_w f32)
fn C.verglas_pt_sh_eval_irradiance(probe &C.VerglasPtProbe, nx f32, ny f32, nz f32, out_rgb &f32)

pub struct Extent {
pub:
	width  u32
	height u32
}

pub struct Vec2 {
pub:
	x f32
	y f32
}

pub struct Vec3 {
pub:
	x f32
	y f32
	z f32
}

pub struct PtPreset {
pub:
	mode            PtMode
	spp             u32
	max_bounces     u32
	full_res        bool
	checkerboard    bool
	atrous_iters    u32
	max_hist_frames f32
	sun_ang_rad     f32
}

pub struct RenderSettings {
pub:
	scale_qual         u32
	aa_backend         u32
	gfx_preset         u32
	rt_quality         u32
	rt_flags           u32
	rcas_sharpness_pct u32
	drs_fps_code       u32
	drs_target_fps     u32
	drs_enabled        bool
	rt_flags_explicit  bool
}

pub fn abi_version() u32 {
	return C.verglas_abi_version()
}

pub fn quality_scale_factor(q Quality) f32 {
	return C.verglas_quality_scale_factor(u32(q))
}

pub fn scaled_extent(out_w u32, out_h u32, q Quality) Extent {
	ext := C.verglas_scaled_extent(out_w, out_h, u32(q))
	return Extent{
		width:  ext.width
		height: ext.height
	}
}

pub fn halton(index u32, base u32) f32 {
	return C.verglas_halton(index, base)
}

pub fn jitter_phase_count(render_w u32, out_w u32) u32 {
	return C.verglas_jitter_phase_count(render_w, out_w)
}

pub fn jitter_offset_scaled(frame_idx u32, render_w u32, render_h u32, out_w u32, out_h u32) (Vec2, u32) {
	mut jx := f32(0)
	mut jy := f32(0)
	phase := C.verglas_jitter_offset_scaled(frame_idx, render_w, render_h, out_w, out_h, &jx, &jy)
	return Vec2{
		x: jx
		y: jy
	}, phase
}

pub fn rcas_sharpness_stop(sharpness_norm f32) f32 {
	return C.verglas_rcas_sharpness_stop(sharpness_norm)
}

pub fn linearize_depth(depth f32, near_plane f32, far_plane f32, reversed_z bool) f32 {
	rz := if reversed_z { u32(1) } else { u32(0) }
	return C.verglas_linearize_depth(depth, near_plane, far_plane, rz)
}

pub fn rgb_to_ycocg(r f32, g f32, b f32) Vec3 {
	v := C.verglas_rgb_to_ycocg(r, g, b)
	return Vec3{
		x: v.x
		y: v.y
		z: v.z
	}
}

pub fn ycocg_to_rgb(y f32, co f32, cg f32) Vec3 {
	v := C.verglas_ycocg_to_rgb(y, co, cg)
	return Vec3{
		x: v.x
		y: v.y
		z: v.z
	}
}

pub fn fg_init(enabled bool, cut_luma_thresh f32, cut_motion_thresh f32) C.VerglasFrameGenContext {
	mut ctx := C.VerglasFrameGenContext{}
	en := if enabled { u32(1) } else { u32(0) }
	C.verglas_fg_init(&ctx, en, cut_luma_thresh, cut_motion_thresh)
	return ctx
}

pub fn fg_step(mut ctx C.VerglasFrameGenContext, curr_avg_luma f32, motion_energy f32, base_frame_time_ms f32, optical_flow_confidence f32) FrameGenState {
	st := C.verglas_fg_step(ctx, curr_avg_luma, motion_energy, base_frame_time_ms, optical_flow_confidence)
	return unsafe { FrameGenState(st) }
}

pub fn build_push_constants(render_w u32, render_h u32, output_w u32, output_h u32, frame_idx u32, sharpness_norm f32, delta_time_ms f32, reset_history u32, near_plane f32, far_plane f32) C.VerglasPushConstants {
	return C.verglas_build_push_constants(render_w, render_h, output_w, output_h, frame_idx,
		sharpness_norm, delta_time_ms, reset_history, near_plane, far_plane)
}

pub fn pt_rt_shadows() u32 {
	return C.verglas_pt_rt_shadows()
}

pub fn pt_rt_reflections() u32 {
	return C.verglas_pt_rt_reflections()
}

pub fn pt_rt_gi() u32 {
	return C.verglas_pt_rt_gi()
}

pub fn pt_rt_all() u32 {
	return C.verglas_pt_rt_all()
}

pub fn pt_probe_count() u32 {
	return C.verglas_pt_probe_count()
}

pub fn pt_probe_c0_spacing() f32 {
	return C.verglas_pt_probe_c0_spacing()
}

pub fn pt_probe_c1_spacing() f32 {
	return C.verglas_pt_probe_c1_spacing()
}

pub fn pt_quality_preset(mode PtMode) PtPreset {
	p := C.verglas_pt_quality_params(u32(mode))
	return PtPreset{
		mode:            unsafe { PtMode(p.mode) }
		spp:             p.spp
		max_bounces:     p.max_bounces
		full_res:        p.full_res != 0
		checkerboard:    p.checkerboard != 0
		atrous_iters:    p.atrous_iters
		max_hist_frames: p.max_hist_frames
		sun_ang_rad:     p.sun_ang_rad
	}
}

pub fn pt_drs_target_fps(code u32) u32 {
	return C.verglas_pt_drs_target_fps_for_code(code)
}

pub fn pt_pack_render_settings(scale_qual u32, aa_backend u32, rcas_pct u32, drs_enabled bool, drs_fps_code u32, gfx_preset u32, rt_quality u32, rt_flags u32, rt_explicit bool) u32 {
	drs := if drs_enabled { u32(1) } else { u32(0) }
	exp := if rt_explicit { u32(1) } else { u32(0) }
	return C.verglas_pt_pack_render_settings(scale_qual, aa_backend, rcas_pct, drs, drs_fps_code,
		gfx_preset, rt_quality, rt_flags, exp)
}

pub fn pt_decode_render_settings(reserved u32) RenderSettings {
	d := C.verglas_pt_decode_render_settings(reserved)
	return RenderSettings{
		scale_qual:         d.scale_qual
		aa_backend:         d.aa_backend
		gfx_preset:         d.gfx_preset
		rt_quality:         d.rt_quality
		rt_flags:           d.rt_flags
		rcas_sharpness_pct: d.rcas_sharpness_pct
		drs_fps_code:       d.drs_fps_code
		drs_target_fps:     d.drs_target_fps
		drs_enabled:        d.drs_enabled != 0
		rt_flags_explicit:  d.rt_flags_explicit != 0
	}
}

pub fn pt_r2_sample(index u32) Vec2 {
	mut x := f32(0)
	mut y := f32(0)
	C.verglas_pt_r2_sample(index, &x, &y)
	return Vec2{
		x: x
		y: y
	}
}

pub fn pt_probe_toroidal_idx(cascade u32, gx i32, gy i32, gz i32) u32 {
	return C.verglas_pt_probe_toroidal_idx(cascade, gx, gy, gz)
}

pub fn pt_sh_accum_dir(mut probe C.VerglasPtProbe, dx f32, dy f32, dz f32, rad_r f32, rad_g f32, rad_b f32, solid_angle_w f32) {
	C.verglas_pt_sh_accum_dir(probe, dx, dy, dz, rad_r, rad_g, rad_b, solid_angle_w)
}

pub fn pt_sh_eval_irradiance(probe &C.VerglasPtProbe, nx f32, ny f32, nz f32) Vec3 {
	mut rgb := [3]f32{}
	C.verglas_pt_sh_eval_irradiance(probe, nx, ny, nz, &rgb[0])
	return Vec3{
		x: rgb[0]
		y: rgb[1]
		z: rgb[2]
	}
}
