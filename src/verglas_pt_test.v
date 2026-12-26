// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 buntatoes
//
// Native V unit tests for freestanding src/verglas_pt.v (2-level SAH BVH,
// Cascaded L1 SH Probe Volume, R2 sampling, presets, settings codec, and CPU tracer).

module verglas_pt

import math

fn near_f(a f32, b f32, eps f32) bool {
	return math.abs(f64(a) - f64(b)) <= f64(eps)
}

fn make_trs_mat(tx f32, ty f32, tz f32, sx f32, sy f32, sz f32, rot_y_45 bool) [16]f32 {
	c := if rot_y_45 { f32(0.70710678) } else { f32(1.0) }
	s := if rot_y_45 { f32(0.70710678) } else { f32(0.0) }
	return [
		c * sx, 0.0, -s * sx, 0.0,
		0.0, sy, 0.0, 0.0,
		s * sz, 0.0, c * sz, 0.0,
		tx, ty, tz, 1.0,
	]!
}

fn test_verglas_pt_abi_and_presets() {
	assert sizeof(VerglasPtTri) == 64
	assert sizeof(VerglasPtBvhNode) == 32
	assert sizeof(VerglasPtInstance) == 160
	assert sizeof(VerglasPtInstanceMeta) == 48
	assert sizeof(VerglasPtSceneUbo) == 304
	assert sizeof(VerglasPtProbe) == 64
	assert sizeof(VerglasPtProbeUbo) == 128
	assert sizeof(VerglasPtTemporalPush) == 48
	assert sizeof(VerglasPtAtrousPush) == 48
	assert sizeof(VerglasPtComposePush) == 48
	assert sizeof(VerglasPtQualityParams) == 28
	assert sizeof(VerglasRenderSettingsDecoded) == 36
	assert sizeof(VerglasPtPrimInfo) == 40
	assert sizeof(VerglasPtHitCpu) == 28

	assert verglas_pt_rt_all() == (verglas_pt_rt_shadows() | verglas_pt_rt_reflections() | verglas_pt_rt_gi())
	assert verglas_pt_probe_count() == 20480
	assert near_f(verglas_pt_probe_c0_spacing(), 2.25, 0.0001)
	assert near_f(verglas_pt_probe_c1_spacing(), 6.75, 0.0001)

	q0 := verglas_pt_quality_params(0)
	assert q0.spp == 0 && q0.max_bounces == 0 && q0.checkerboard == 0

	q1 := verglas_pt_quality_params(1)
	assert q1.spp == 1 && q1.full_res == 0 && q1.checkerboard == 1 && q1.atrous_iters == 2

	q2 := verglas_pt_quality_params(2)
	assert q2.spp == 1 && q2.full_res == 0 && q2.checkerboard == 0 && q2.atrous_iters == 3

	q3 := verglas_pt_quality_params(3)
	assert q3.spp == 1 && q3.full_res == 1 && q3.checkerboard == 1 && q3.atrous_iters == 3

	q4 := verglas_pt_quality_params(4)
	assert q4.spp == 1 && q4.full_res == 1 && q4.checkerboard == 0 && q4.atrous_iters == 3
}

fn test_verglas_pt_r2_and_settings_codec() {
	mut q00 := u32(0)
	mut q10 := u32(0)
	mut q01 := u32(0)
	mut q11 := u32(0)
	for i := u32(0); i < 128; i++ {
		mut rx := f32(0.0)
		mut ry := f32(0.0)
		verglas_pt_r2_sample(i, &rx, &ry)
		assert rx >= 0.0 && rx < 1.0
		assert ry >= 0.0 && ry < 1.0
		if rx < 0.5 && ry < 0.5 {
			q00++
		} else if rx >= 0.5 && ry < 0.5 {
			q10++
		} else if rx < 0.5 && ry >= 0.5 {
			q01++
		} else {
			q11++
		}
	}
	assert q00 >= 28 && q10 >= 28 && q01 >= 28 && q11 >= 28

	packed := verglas_pt_pack_render_settings(2, 3, 80, 1, 5, 4, 3, verglas_pt_rt_shadows() | verglas_pt_rt_reflections(),
		1)
	dec := verglas_pt_decode_render_settings(packed)
	assert dec.scale_qual == 2
	assert dec.aa_backend == 3
	assert dec.rcas_sharpness_pct == 80
	assert dec.drs_enabled == 1
	assert dec.drs_target_fps == 120
	assert dec.gfx_preset == 4
	assert dec.rt_quality == 3
	assert dec.rt_flags == 3
	assert dec.rt_flags_explicit == 1

	// Legacy implicit RT flags (bit 19 == 0)
	leg_pt := (u32(4) << 24) | (u32(4) << 20) | (u32(3) << 16) | (u32(80) << 8) | u32(5)
	d_leg := verglas_pt_decode_render_settings(leg_pt)
	assert d_leg.rt_quality == 4
	assert d_leg.rt_flags == verglas_pt_rt_all()
}

fn test_verglas_pt_bvh_and_cpu_tracer() {
	mut verts := [
		f32(-0.5), -0.5, -0.5, 0.5, -0.5, -0.5, 0.5, 0.5, -0.5, -0.5, 0.5, -0.5,
		-0.5, -0.5, 0.5, 0.5, -0.5, 0.5, 0.5, 0.5, 0.5, -0.5, 0.5, 0.5,
	]!
	mut indices := [
		u32(4), 5, 6, 4, 6, 7, 1, 0, 3, 1, 3, 2,
		5, 1, 2, 5, 2, 6, 0, 4, 7, 0, 7, 3,
		7, 6, 2, 7, 2, 3, 0, 1, 5, 0, 5, 4,
	]!

	mut bnodes := [32]VerglasPtBvhNode{}
	mut btris := [16]VerglasPtTri{}
	mut built_tris := u32(0)
	bn := verglas_pt_build_blas(unsafe { &u8(&verts[0]) }, 8, 12, unsafe { &indices[0] }, 36,
		unsafe { &bnodes[0] }, 32, unsafe { &btris[0] }, 16, &built_tris, unsafe { nil },
		unsafe { nil })
	assert bn >= 3 && built_tris == 12

	mut in_insts := [3]VerglasPtInstance{}
	mut out_insts := [3]VerglasPtInstance{}
	mut tnodes := [16]VerglasPtBvhNode{}

	mut m0 := make_trs_mat(0.0, 0.0, -4.0, 1.0, 1.0, 1.0, false)
	assert verglas_pt_fill_instance_xform(unsafe { &m0[0] }, -0.5, -0.5, -0.5, 0.5, 0.5, 0.5,
		unsafe { &in_insts[0] }) == 1
	in_insts[0].nrm_r2[3] = verglas_pt_u32_to_f32_bits(verglas_pt_flag_cast_shadow())
	in_insts[0].aabb_min_id[3] = verglas_pt_u32_to_f32_bits(100)

	mut m1 := make_trs_mat(5.0, 0.0, -4.0, 1.0, 2.0, 1.0, true)
	assert verglas_pt_fill_instance_xform(unsafe { &m1[0] }, -0.5, -0.5, -0.5, 0.5, 0.5, 0.5,
		unsafe { &in_insts[1] }) == 1
	in_insts[1].nrm_r2[3] = verglas_pt_u32_to_f32_bits(0)
	in_insts[1].aabb_min_id[3] = verglas_pt_u32_to_f32_bits(200)

	tn := verglas_pt_build_tlas(unsafe { &in_insts[0] }, 2, unsafe { &tnodes[0] }, 16,
		unsafe { &out_insts[0] }, unsafe { nil })
	assert tn >= 1

	h0 := verglas_pt_trace_tlas_cpu(0.0, 0.0, 0.0, 0.0, 0.0, -1.0, 0.001, 100.0,
		unsafe { &tnodes[0] }, tn, unsafe { &out_insts[0] }, unsafe { &bnodes[0] },
		unsafe { &btris[0] }, 0)
	assert h0.hit == 1
	assert near_f(h0.t, 3.5, 0.002)
	assert near_f(h0.nz, 1.0, 0.01)

	h_rot := verglas_pt_trace_tlas_cpu(5.0, 0.0, 0.0, 0.0, 0.0, -1.0, 0.001, 100.0,
		unsafe { &tnodes[0] }, tn, unsafe { &out_insts[0] }, unsafe { &bnodes[0] },
		unsafe { &btris[0] }, 0)
	assert h_rot.hit == 1
	assert near_f(h_rot.t, 3.2929, 0.01)

	h_skip := verglas_pt_trace_tlas_cpu(5.0, 0.0, 0.0, 0.0, 0.0, -1.0, 0.001, 100.0,
		unsafe { &tnodes[0] }, tn, unsafe { &out_insts[0] }, unsafe { &bnodes[0] },
		unsafe { &btris[0] }, 1)
	assert h_skip.hit == 0

	h_occ := verglas_pt_trace_tlas_cpu(0.0, 0.0, 0.0, 0.0, 0.0, -1.0, 0.001, 100.0,
		unsafe { &tnodes[0] }, tn, unsafe { &out_insts[0] }, unsafe { &bnodes[0] },
		unsafe { &btris[0] }, 1)
	assert h_occ.hit == 1

	// Nil safety & degenerate triangle filtering
	assert verglas_pt_build_blas(unsafe { nil }, 0, 12, unsafe { nil }, 0, unsafe { nil }, 0,
		unsafe { nil }, 0, unsafe { nil }, unsafe { nil }, unsafe { nil }) == 0
	assert verglas_pt_build_tlas(unsafe { nil }, 0, unsafe { nil }, 0, unsafe { nil },
		unsafe { nil }) == 0
}

fn test_verglas_pt_64_instance_tlas() {
	mut dv := [
		f32(0.0), 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0,
		-1.0, -1.0, 0.0, 1.0, -1.0, 0.0, 0.0, 1.0, 0.0,
	]!
	mut di := [u32(0), 1, 2, 3, 4, 5]!
	mut dn := [8]VerglasPtBvhNode{}
	mut dt := [4]VerglasPtTri{}
	mut dt_cnt := u32(0)
	dnc := verglas_pt_build_blas(unsafe { &u8(&dv[0]) }, 6, 12, unsafe { &di[0] }, 6,
		unsafe { &dn[0] }, 8, unsafe { &dt[0] }, 4, &dt_cnt, unsafe { nil }, unsafe { nil })
	assert dnc == 1 && dt_cnt == 1

	mut in64 := [64]VerglasPtInstance{}
	mut out64 := [64]VerglasPtInstance{}
	mut nodes64 := [128]VerglasPtBvhNode{}
	for gx := u32(0); gx < 8; gx++ {
		for gz := u32(0); gz < 8; gz++ {
			idx := gx * 8 + gz
			mut m := make_trs_mat(f32(gx) * 4.0, 0.0, -4.0 - f32(gz) * 4.0, 1.0, 1.0, 1.0, false)
			_ = verglas_pt_fill_instance_xform(unsafe { &m[0] }, -1.0, -1.0, -0.1, 1.0, 1.0, 0.1,
				unsafe { &in64[idx] })
			in64[idx].nrm_r2[3] = verglas_pt_u32_to_f32_bits(verglas_pt_flag_cast_shadow())
			in64[idx].aabb_min_id[3] = verglas_pt_u32_to_f32_bits(idx)
		}
	}
	tn64 := verglas_pt_build_tlas(unsafe { &in64[0] }, 64, unsafe { &nodes64[0] }, 128,
		unsafe { &out64[0] }, unsafe { nil })
	assert tn64 >= 31

	h50 := verglas_pt_trace_tlas_cpu(20.0, 0.0, 0.0, 0.0, 0.0, -1.0, 0.001, 200.0,
		unsafe { &nodes64[0] }, tn64, unsafe { &out64[0] }, unsafe { &dn[0] }, unsafe { &dt[0] },
		0)
	assert h50.hit == 1
	assert near_f(h50.t, 4.0, 0.01)
	assert verglas_pt_f32_to_u32_bits(out64[h50.inst_idx].aabb_min_id[3]) == 40
}

fn test_verglas_pt_l1_sh_probes() {
	idx_neg := verglas_pt_probe_toroidal_idx(0, -1, -1, -1)
	assert idx_neg == (9 * 32 + 31) * 32 + 31

	mut c0 := [4]i32{}
	mut c1 := [4]i32{}
	mut c0p := [4]i32{}
	mut c1p := [4]i32{}
	assert verglas_pt_update_probe_cascades(0.0, 2.0, 0.0, unsafe { &c0[0] }, unsafe { &c1[0] },
		unsafe { &c0p[0] }, unsafe { &c1p[0] }, 1) == 20480
	assert verglas_pt_update_probe_cascades(0.4, 2.0, 0.4, unsafe { &c0[0] }, unsafe { &c1[0] },
		unsafe { &c0p[0] }, unsafe { &c1p[0] }, 0) == 0
	assert verglas_pt_update_probe_cascades(2.75, 2.0, 0.4, unsafe { &c0[0] }, unsafe { &c1[0] },
		unsafe { &c0p[0] }, unsafe { &c1p[0] }, 0) == 320

	mut pr := VerglasPtProbe{
		meta: [f32(1.0), 10.0, 1.0, 0.0]!
	}
	n_dirs := u32(512)
	sw := f32((4.0 * 3.14159265) / f64(n_dirs))
	ga := f64(2.39996323)
	for di := u32(0); di < n_dirs; di++ {
		u := (f64(di) + 0.5) / f64(n_dirs)
		y := 1.0 - 2.0 * u
		r_xz := math.sqrt(1.0 - y * y)
		phi := ga * f64(di)
		if y > 0.0 {
			verglas_pt_sh_accum_dir(&pr, f32(r_xz * math.cos(phi)), f32(y),
				f32(r_xz * math.sin(phi)), 1.0, 1.0, 1.0, sw)
		}
	}
	mut rgb := [3]f32{}
	verglas_pt_sh_eval_irradiance(&pr, 0.0, 1.0, 0.0, unsafe { &rgb[0] })
	assert near_f(rgb[0], 1.0, 0.03)
	verglas_pt_sh_eval_irradiance(&pr, 1.0, 0.0, 0.0, unsafe { &rgb[0] })
	assert near_f(rgb[0], 0.5, 0.03)
	verglas_pt_sh_eval_irradiance(&pr, 0.0, -1.0, 0.0, unsafe { &rgb[0] })
	assert rgb[0] >= 0.0 && rgb[0] < 0.04
}
