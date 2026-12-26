// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 buntatoes
//
// V unit tests verifying live V <-> freestanding H ABI interoperability.

module verglas

import math

fn approx(a f32, b f32, eps f32) bool {
	return math.abs(f64(a) - f64(b)) <= f64(eps)
}

fn test_abi_and_upscaling_presets() {
	assert abi_version() == 1
	assert approx(quality_scale_factor(.native_aa), 1.0, 0.0001)
	assert approx(quality_scale_factor(.quality), 1.5, 0.0001)
	assert approx(quality_scale_factor(.performance), 2.0, 0.0001)

	q1080 := scaled_extent(1920, 1080, .quality)
	assert q1080.width == 1280
	assert q1080.height == 720
	assert q1080.width % 2 == 0 && q1080.height % 2 == 0

	jit, phase := jitter_offset_scaled(3, 1280, 720, 1920, 1080)
	assert phase == jitter_phase_count(1280, 1920)
	assert jit.x >= -0.5 && jit.x <= 0.5
	assert jit.y >= -0.5 && jit.y <= 0.5

	ycocg := rgb_to_ycocg(0.75, 0.40, 0.20)
	rgb := ycocg_to_rgb(ycocg.x, ycocg.y, ycocg.z)
	assert approx(rgb.x, 0.75, 0.001)
	assert approx(rgb.y, 0.40, 0.001)
	assert approx(rgb.z, 0.20, 0.001)
}

fn test_framegen_and_push_constants() {
	mut fg := fg_init(true, 0.35, 0.25)
	s0 := fg_step(mut fg, 0.50, 0.05, 8.33, 0.92)
	s1 := fg_step(mut fg, 0.51, 0.05, 8.33, 0.92)
	s2 := fg_step(mut fg, 0.51, 0.05, 8.33, 0.92)
	assert s0 == .ready
	assert s1 == .interpolated
	assert s2 == .interpolated

	pc := build_push_constants(1280, 720, 1920, 1080, 7, 0.6, 8.33, 0, 0.1, 1000.0)
	assert pc.render_width == 1280
	assert pc.output_width == 1920
	assert pc.frame_index == 7
}

fn test_fast_rt_presets_settings_and_probes() {
	assert pt_rt_all() == (pt_rt_shadows() | pt_rt_reflections() | pt_rt_gi())
	assert pt_probe_count() == 20480
	assert approx(pt_probe_c0_spacing(), 2.25, 0.001)
	assert approx(pt_probe_c1_spacing(), 6.75, 0.001)

	high := pt_quality_preset(.high)
	assert high.mode == .high
	assert high.full_res
	assert high.checkerboard
	assert high.atrous_iters == 3

	ultra := pt_quality_preset(.ultra)
	assert ultra.mode == .ultra
	assert ultra.full_res
	assert !ultra.checkerboard
	assert ultra.atrous_iters == 3

	packed := pt_pack_render_settings(2, 1, 65, true, 5, 3, 4, pt_rt_shadows() | pt_rt_gi(), true)
	dec := pt_decode_render_settings(packed)
	assert dec.scale_qual == 2
	assert dec.aa_backend == 1
	assert dec.rcas_sharpness_pct == 65
	assert dec.drs_enabled
	assert dec.drs_target_fps == 120
	assert dec.gfx_preset == 3
	assert dec.rt_quality == 4
	assert dec.rt_flags == (pt_rt_shadows() | pt_rt_gi())
	assert dec.rt_flags_explicit

	r2 := pt_r2_sample(17)
	assert r2.x >= 0.0 && r2.x < 1.0
	assert r2.y >= 0.0 && r2.y < 1.0

	// Constant radiance L = (1, 1, 1) over sphere -> normalized Lambertian E(n)/pi = 1.0.
	mut probe := C.VerglasPtProbe{}
	w := f32((4.0 * math.pi) / 6.0)
	pt_sh_accum_dir(mut probe, 1, 0, 0, 1, 1, 1, w)
	pt_sh_accum_dir(mut probe, -1, 0, 0, 1, 1, 1, w)
	pt_sh_accum_dir(mut probe, 0, 1, 0, 1, 1, 1, w)
	pt_sh_accum_dir(mut probe, 0, -1, 0, 1, 1, 1, w)
	pt_sh_accum_dir(mut probe, 0, 0, 1, 1, 1, 1, w)
	pt_sh_accum_dir(mut probe, 0, 0, -1, 1, 1, 1, w)
	irr := pt_sh_eval_irradiance(&probe, 0, 1, 0)
	assert approx(irr.x, 1.0, 0.02)
	assert approx(irr.y, 1.0, 0.02)
	assert approx(irr.z, 1.0, 0.02)
}
