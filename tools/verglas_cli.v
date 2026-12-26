// SPDX-License-Identifier: Apache-2.0
// Copyright 2026 buntatoes
//
// Cross-platform Verglas developer CLI written in V and linked directly against
// the freestanding H object (build/verglas.o) via include/verglas.h.
//
// Subcommands:
//   verglas-cli info                        Print live H ABI, upscaling & Fast-RT presets
//   verglas-cli build-shaders [src] [out]   Compile all compute shaders to SPIR-V
//   verglas-cli inspect-spv [dir]           Inspect compiled SPIR-V binary headers

module main

import os

#flag -I@DIR/../include
#flag @DIR/../build/verglas.o
#include "verglas.h"

@[typedef]
struct C.VerglasExtent {
	width  u32
	height u32
}

@[typedef]
struct C.VerglasPtQualityParams {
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

fn C.verglas_abi_version() u32
fn C.verglas_quality_scale_factor(quality u32) f32
fn C.verglas_scaled_extent(out_w u32, out_h u32, quality u32) C.VerglasExtent
fn C.verglas_pt_probe_count() u32
fn C.verglas_pt_probe_c0_spacing() f32
fn C.verglas_pt_probe_c1_spacing() f32
fn C.verglas_pt_quality_params(pt_mode u32) C.VerglasPtQualityParams

struct SpvHeader {
	magic      u32
	ver_major  u32
	ver_minor  u32
	generator  u32
	bound      u32
	reserved   u32
	word_count u32
}

fn read_u32_le(b []u8, off int) u32 {
	return u32(b[off]) | (u32(b[off + 1]) << 8) | (u32(b[off + 2]) << 16) | (u32(b[off + 3]) << 24)
}

fn parse_spv_header(data []u8) !SpvHeader {
	if data.len < 20 {
		return error('file smaller than 20-byte SPIR-V header (${data.len} bytes)')
	}
	if data.len % 4 != 0 {
		return error('file size ${data.len} is not 4-byte aligned')
	}
	magic := read_u32_le(data, 0)
	if magic != 0x07230203 {
		return error('invalid SPIR-V magic 0x${magic:08x}')
	}
	ver := read_u32_le(data, 4)
	major := (ver >> 16) & 0xff
	minor := (ver >> 8) & 0xff
	if major != 1 || minor > 6 {
		return error('unsupported SPIR-V version ${major}.${minor}')
	}
	gen := read_u32_le(data, 8)
	bound := read_u32_le(data, 12)
	reserved := read_u32_le(data, 16)
	if reserved != 0 {
		return error('non-zero SPIR-V reserved header word (${reserved})')
	}
	if bound == 0 {
		return error('SPIR-V ID bound must be non-zero')
	}
	return SpvHeader{
		magic:      magic
		ver_major:  major
		ver_minor:  minor
		generator:  gen
		bound:      bound
		reserved:   reserved
		word_count: u32(data.len / 4)
	}
}

fn cmd_info() {
	println('Verglas freestanding H ABI v${C.verglas_abi_version()}')
	println('')
	println('Upscaling Presets (for 1920x1080 / 2560x1440 / 3840x2160):')
	names := ['NativeAA', 'UltraQuality', 'Quality', 'Balanced', 'Performance', 'UltraPerformance']
	for i, name in names {
		sf := C.verglas_quality_scale_factor(u32(i))
		e1080 := C.verglas_scaled_extent(1920, 1080, u32(i))
		e1440 := C.verglas_scaled_extent(2560, 1440, u32(i))
		e4k := C.verglas_scaled_extent(3840, 2160, u32(i))
		println('  ${name:-16} (${sf:4.2f}x): ${e1080.width}x${e1080.height} | ${e1440.width}x${e1440.height} | ${e4k.width}x${e4k.height}')
	}
	println('')
	println('Fast-RT Presets (Cascaded L1 SH probes: ${C.verglas_pt_probe_count()} total, C0=${C.verglas_pt_probe_c0_spacing():.2f}m, C1=${C.verglas_pt_probe_c1_spacing():.2f}m):')
	rt_names := ['Low', 'Medium', 'High', 'Ultra']
	for i, name in rt_names {
		p := C.verglas_pt_quality_params(u32(i + 1))
		res_str := if p.full_res != 0 { 'full-res' } else { 'half-res' }
		cb_str := if p.checkerboard != 0 { 'checkerboard' } else { 'full-trace  ' }
		println('  ${name:-8}: spp=${p.spp} bounces=${p.max_bounces} ${res_str} ${cb_str} atrous=${p.atrous_iters} hist=${p.max_hist_frames:.0f}f')
	}
}

fn find_shader_compiler() (string, string) {
	if p := os.find_abs_path_of_executable('glslc') {
		return 'glslc', p
	}
	if p := os.find_abs_path_of_executable('glslangValidator') {
		return 'glslang', p
	}
	if p := os.find_abs_path_of_executable('glslang') {
		return 'glslang', p
	}
	return '', ''
}

fn cmd_build_shaders(src_dir string, out_dir string) int {
	kind, compiler := find_shader_compiler()
	if kind == '' {
		eprintln('error: neither glslc nor glslangValidator found on PATH')
		return 1
	}
	os.mkdir_all(out_dir) or {
		eprintln('error: cannot create ${out_dir}: ${err}')
		return 1
	}
	entries := os.ls(src_dir) or {
		eprintln('error: cannot list ${src_dir}: ${err}')
		return 1
	}
	mut shaders := entries.filter(it.ends_with('.comp'))
	shaders.sort()
	if shaders.len == 0 {
		eprintln('error: no .comp shaders found in ${src_dir}')
		return 1
	}

	val_path := os.find_abs_path_of_executable('spirv-val') or { '' }
	mut compiled := 0
	for name in shaders {
		src := os.join_path(src_dir, name)
		base := name.all_before_last('.comp')
		dst := os.join_path(out_dir, '${base}.spv')
		is_rq := name.ends_with('_rq.comp')
		mut args := []string{}
		if kind == 'glslc' {
			args << '-O'
			args << '-Werror'
			if is_rq {
				args << '--target-env=vulkan1.2'
			}
			args << src
			args << '-o'
			args << dst
		} else {
			args << '-V'
			if is_rq {
				args << '--target-env'
				args << 'vulkan1.2'
			}
			args << src
			args << '-o'
			args << dst
		}
		mut proc := os.new_process(compiler)
		proc.set_args(args)
		proc.set_redirect_stdio()
		proc.run()
		proc.wait()
		if proc.code != 0 {
			eprintln('FAIL ${name}:')
			eprintln(proc.stderr_slurp())
			return 1
		}
		data := os.read_bytes(dst) or {
			eprintln('FAIL ${name}: cannot read output ${dst}: ${err}')
			return 1
		}
		hdr := parse_spv_header(data) or {
			eprintln('FAIL ${name}: ${err}')
			return 1
		}
		if val_path != '' {
			mut vproc := os.new_process(val_path)
			mut vargs := []string{}
			if is_rq {
				vargs << '--target-env'
				vargs << 'vulkan1.2'
			}
			vargs << dst
			vproc.set_args(vargs)
			vproc.set_redirect_stdio()
			vproc.run()
			vproc.wait()
			if vproc.code != 0 {
				eprintln('FAIL spirv-val ${base}.spv:')
				eprintln(vproc.stderr_slurp())
				return 1
			}
		}
		println('SPV  ${name:-32} -> ${base}.spv (SPIR-V ${hdr.ver_major}.${hdr.ver_minor}, ${data.len} B, bound ${hdr.bound})')
		compiled++
	}
	println('OK   compiled and verified ${compiled} compute shaders into ${out_dir}')
	return 0
}

fn cmd_inspect_spv(dir string) int {
	entries := os.ls(dir) or {
		eprintln('error: cannot list ${dir}: ${err}')
		return 1
	}
	mut spvs := entries.filter(it.ends_with('.spv'))
	spvs.sort()
	if spvs.len == 0 {
		eprintln('error: no .spv files found in ${dir}')
		return 1
	}
	println('${'Shader':-32} ${'SPIR-V':-8} ${'Bytes':8} ${'Words':7} ${'Bound':7} ${'Gen':10}')
	mut failed := 0
	for name in spvs {
		path := os.join_path(dir, name)
		data := os.read_bytes(path) or {
			eprintln('FAIL ${name}: ${err}')
			failed++
			continue
		}
		hdr := parse_spv_header(data) or {
			eprintln('FAIL ${name}: ${err}')
			failed++
			continue
		}
		ver := '${hdr.ver_major}.${hdr.ver_minor}'
		println('${name:-32} ${ver:-8} ${data.len:8} ${hdr.word_count:7} ${hdr.bound:7} 0x${hdr.generator:08x}')
	}
	if failed > 0 {
		eprintln('FAILED: ${failed} shader(s) failed header verification')
		return 1
	}
	println('OK   verified ${spvs.len} SPIR-V module(s)')
	return 0
}

fn print_usage() {
	println('verglas-cli — Verglas ABI inspection and shader build utility')
	println('')
	println('Usage:')
	println('  verglas-cli info                        Print live libverglas ABI and presets')
	println('  verglas-cli build-shaders [src] [out]   Compile .comp shaders to SPIR-V (default: shaders build/shaders)')
	println('  verglas-cli inspect-spv [dir]           Verify and list SPIR-V headers (default: build/shaders)')
}

fn main() {
	if os.args.len < 2 {
		print_usage()
		exit(0)
	}
	match os.args[1] {
		'info' {
			cmd_info()
		}
		'build-shaders' {
			src := if os.args.len >= 3 { os.args[2] } else { 'shaders' }
			out := if os.args.len >= 4 { os.args[3] } else { 'build/shaders' }
			exit(cmd_build_shaders(src, out))
		}
		'inspect-spv' {
			dir := if os.args.len >= 3 { os.args[2] } else { 'build/shaders' }
			exit(cmd_inspect_spv(dir))
		}
		'-h', '--help', 'help' {
			print_usage()
		}
		else {
			eprintln('unknown command: ${os.args[1]}')
			print_usage()
			exit(2)
		}
	}
}
