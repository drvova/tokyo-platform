package shaders

import "core:fmt"
import "core:strings"

// The entry points around the kernels, which differ the most from language to language.

// What the first stage of `program` takes in from the buffers.
drawn_of :: proc(m: Module, program: Program) -> (vertex, fragment: Kernel, drawn: Struct) {
	vertex, _ = find_kernel(m, program.vertex)
	fragment, _ = find_kernel(m, program.fragment)
	for p in vertex.params {
		if p.type.kind == .Struct && p.type.name != UNIFORMS {
			drawn = find_struct(m, p.type.name)
		}
	}
	fmt.assertf(len(drawn.fields) > 0, "'%s' draws nothing", program.name)
	return
}

takes :: proc(k: Kernel, kind: Kind, name := "") -> bool {
	for p in k.params {
		if p.type.kind == kind && p.type.name == name {
			return true
		}
	}
	return false
}

// The arguments of a kernel, by the kind of each parameter.
write_arguments :: proc(w: ^Writer, k: Kernel, corner, item, view: string) {
	for p, i in k.params {
		if i > 0 {
			put(w, ", ")
		}
		put(w, "%s", corner if p.type.kind == .U32 else view if p.type.name == UNIFORMS else item)
	}
}

write_wgsl_program :: proc(w: ^Writer, program: Program) {
	vertex, fragment, drawn := drawn_of(w.module, program)
	put(w, "\n@group(0) @binding(0) var<uniform> uniforms: %s;\n\n@vertex\nfn vertex_main(", UNIFORMS)
	if takes(vertex, .U32) {
		put(w, "@builtin(vertex_index) corner: u32, ")
	}
	put(w, "item: %s) -> %s {{\n  return %s(", drawn.name, vertex.result.name, vertex.name)
	write_arguments(w, vertex, "corner", "item", "uniforms")
	put(w, ");\n}}\n\n@fragment\nfn fragment_main(item: %s) -> @location(0) vec4f {{\n  return %s(", vertex.result.name, fragment.name)
	write_arguments(w, fragment, "", "item", "uniforms")
	put(w, ");\n}}\n")
}

write_hlsl_program :: proc(w: ^Writer, program: Program) {
	vertex, fragment, drawn := drawn_of(w.module, program)
	put(w, "\ncbuffer Uniforms : register(b0) {{\n  %s uniforms;\n}};\n\n%s vertex_main(", UNIFORMS, vertex.result.name)
	if takes(vertex, .U32) {
		put(w, "uint corner : SV_VertexID, ")
	}
	put(w, "%s item) {{\n  return %s(", drawn.name, vertex.name)
	write_arguments(w, vertex, "corner", "item", "uniforms")
	put(w, ");\n}}\n\nfloat4 fragment_main(%s item) : SV_Target {{\n  return %s(", vertex.result.name, fragment.name)
	write_arguments(w, fragment, "", "item", "uniforms")
	put(w, ");\n}}\n")
}

write_msl_program :: proc(w: ^Writer, program: Program) {
	vertex, fragment, drawn := drawn_of(w.module, program)
	put(w, "\nvertex %s vertex_main(", vertex.result.name)
	if takes(vertex, .U32) {
		put(w, "uint corner [[vertex_id]], ")
	}
	put(w, "%s item [[stage_in]], constant %s& uniforms [[buffer(1)]]) {{\n  return %s(", drawn.name, UNIFORMS, vertex.name)
	write_arguments(w, vertex, "corner", "item", "uniforms")
	put(w, ");\n}}\n\nfragment float4 fragment_main(%s item [[stage_in]]", vertex.result.name)
	if takes(fragment, .Struct, UNIFORMS) {
		put(w, ", constant %s& uniforms [[buffer(1)]]", UNIFORMS)
	}
	put(w, ") {{\n  return %s(", fragment.name)
	write_arguments(w, fragment, "", "item", "uniforms")
	put(w, ");\n}}\n")
}

write_glsl_stage :: proc(w: ^Writer, program: Program, is_vertex: bool) {
	vertex, fragment, drawn := drawn_of(w.module, program)
	between := find_struct(w.module, vertex.result.name)
	if is_vertex || takes(fragment, .Struct, UNIFORMS) {
		put(w, "\nlayout(std140) uniform Uniforms {{\n  %s uniforms;\n}};\n", UNIFORMS)
	}
	put(w, "\n")
	if is_vertex {
		location := 0
		for f in drawn.fields {
			if f.name != "_" {
				put(w, "layout(location = %d) in %s in_%s;\n", location, type_name(w, f.type), f.name)
				location += 1
			}
		}
	}
	for f in between.fields[1:] {
		put(w, "%s %s between_%s;\n", "out" if is_vertex else "in", type_name(w, f.type), f.name)
	}
	if !is_vertex {
		put(w, "out vec4 out_color;\n")
	}
	item: strings.Builder
	fmt.sbprintf(&item, "%s(", drawn.name if is_vertex else between.name)
	count := 0
	for f in (drawn if is_vertex else between).fields {
		if f.name == "_" {
			continue
		}
		fmt.sbprintf(&item, "%s%s", ", " if count > 0 else "", "gl_FragCoord" if f.name == "clip" else fmt.tprintf("%s_%s", "in" if is_vertex else "between", f.name))
		count += 1
	}
	fmt.sbprint(&item, ")")
	put(w, "\nvoid main() {{\n  ")
	if !is_vertex {
		put(w, "out_color = %s(", fragment.name)
		write_arguments(w, fragment, "", strings.to_string(item), "uniforms")
		put(w, ");\n}}\n")
		return
	}
	put(w, "%s item = %s(", between.name, vertex.name)
	write_arguments(w, vertex, "uint(gl_VertexID)", strings.to_string(item), "uniforms")
	put(w, ");\n")
	for f in between.fields[1:] {
		put(w, "  between_%s = item.%s;\n", f.name, f.name)
	}
	put(w, "  // Depth runs from -1 here.\n")
	put(w, "  gl_Position = vec4(item.clip.xy, item.clip.z * 2.0 - item.clip.w, item.clip.w);\n}}\n")
}

// For a page to make attributes and uniforms from the same bytes.
write_tsl_layouts :: proc(w: ^Writer) {
	put(w, "\n// Where the fields of each struct are in a buffer, in units of four bytes.\nexport const layouts = {{\n")
	for s in w.module.structs {
		if is_between_stages(s) {
			continue
		}
		put(w, "  %s: {{\n", s.name)
		offset := 0
		for f in s.fields {
			size := 1
			#partial switch f.type.kind {
			case .Vec2, .Vec3, .Vec4:
				size = int(f.type.kind - .Vec2) + 2
			case .Mat4:
				size = 16
			}
			if f.name != "_" {
				put(w, "    %s: {{ type: '%s', offset: %d, size: %d }},\n", f.name, type_name(w, f.type), offset, size)
			}
			offset += size
		}
		put(w, "  }},\n")
	}
	put(w, "}};\n")
}
