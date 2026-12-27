package render

import "../model"
import "core:math"
import "vendor:wgpu"

@(private)
Pavings :: struct {
	layout:            wgpu.BindGroupLayout,
	bindings:          [Paving]wgpu.BindGroup,
	pipeline:          wgpu.RenderPipeline,
	vertices, indices: wgpu.Buffer,
	// Where each paving starts in `indices`. The last entry is the total.
	starts:            [len(Paving) + 1]u32,
}

@(private)
Paving_Vertex :: struct {
	position, normal: [3]f32,
	uv:               [2]f32,
}

// Matches `Finish` in paving.wgsl.
@(private)
Paving_Finish :: struct {
	tint:            [3]f32,
	roughness:       f32,
	tile:            [2]f32, // Metres.
	normal_strength: f32,
	// The scans that its tiles have.
	first_scan:      u32,
	scan_count:      u32,
	_:               [3]u32,
}

@(private)
Slab :: struct {
	x, z, width, depth: f32,
}

@(private)
Paving :: enum {
	Platform,
	Edge,
	Far_Platform,
}

@(private)
paving_finishes := [Paving]Paving_Finish {
	.Platform     = {{linear(0xbc), linear(0xd8), linear(0xff)}, .68, {.295, .59}, .6, 0, 0, 0},
	.Edge         = {2.35, 1.18, {.32, .45}, .74, 0, 0, 0},
	.Far_Platform = {{linear(0xe4), linear(0xe2), linear(0xd4)}, .98, {.32, .45}, .74, 0, 0, 0},
}

@(private, rodata)
paving_maps := [Paving][2]Asset {
	.Platform     = {.Concrete, .Concrete_Normal},
	.Edge         = {.Worn_Concrete, .Worn_Concrete_Normal},
	.Far_Platform = {.Worn_Concrete, .Worn_Concrete_Normal},
}

// Unused slabs have no width.
@(private, rodata)
paving_slabs := [Paving][4]Slab {
	// Two full-width runs, joined by strips either side of the stairwell.
	.Platform     = {{0, 21, 5.94, 66}, {0, -36.84, 5.94, 34.32}, {1.985, -15.84, 1.97, 7.68}, {-1.985, -15.84, 1.97, 7.68}},
	.Edge         = {{-3.61, 0, 1.28, 108}, {3.61, 0, 1.28, 108}, {}, {}},
	.Far_Platform = {{-12.075, 0, 7.45, 112}, {}, {}, {}},
}

// Metres covered by one repeat of the photograph, and the x it is centred on.
@(private, rodata)
paving_repeats := [Paving][2]f32 {
	.Platform     = {3.54, 0},
	.Edge         = {2.32, 0},
	.Far_Platform = {2.94, -12.075},
}

@(private)
pavings_init :: proc(p: ^Pavings) {
	vertices: [len(Paving) * 4 * 4]Paving_Vertex
	indices: [len(Paving) * 4 * 6]u16
	count := 0
	for slabs, paving in paving_slabs {
		p.starts[paving] = u32(count * 6)
		repeat, center := paving_repeats[paving][0], paving_repeats[paving][1]
		for slab in slabs {
			if slab.width == 0 {
				continue
			}
			// Positions in metres give separate slabs one continuous surface.
			for corner in 0 ..< 4 {
				x := slab.x + slab.width * (f32(corner % 2) - .5)
				z := slab.z + slab.depth * (f32(corner / 2) - .5)
				vertices[count * 4 + corner] = {{x, 0, z}, {0, 1, 0}, [2]f32{x - center, -z} / repeat}
			}
			for corner, j in ([6]u16{0, 2, 1, 2, 3, 1}) {
				indices[count * 6 + j] = u16(count * 4) + corner
			}
			count += 1
		}
	}
	p.starts[len(Paving)] = u32(count * 6)
	p.vertices = wgpu.DeviceCreateBufferWithData(r.device, &{usage = {.Vertex}}, vertices[:count * 4])
	p.indices = wgpu.DeviceCreateBufferWithData(r.device, &{usage = {.Index}}, indices[:count * 6])

	p.layout = bind_group_layout({
		uniform_entry(0),
		texture_entry(1, ._2D),
		texture_entry(2, ._2D),
		texture_entry(3, ._2D),
		texture_entry(4, ._2DArray),
	})
	attributes := [?]wgpu.VertexAttribute {
		{format = .Float32x3, offset = u64(offset_of(Paving_Vertex, position)), shaderLocation = 0},
		{format = .Float32x3, offset = u64(offset_of(Paving_Vertex, normal)), shaderLocation = 1},
		{format = .Float32x2, offset = u64(offset_of(Paving_Vertex, uv)), shaderLocation = 2},
	}
	p.pipeline = create_pipeline(
		STATION_SHADER + RUIN_SHADER + #load("scans.wgsl", string) + #load("paving.wgsl", string),
		{r.frame_layout, p.layout},
		{{
			stepMode       = .Vertex,
			arrayStride    = size_of(Paving_Vertex),
			attributeCount = len(attributes),
			attributes     = raw_data(&attributes),
		}},
		SCENE_FORMAT,
		true,
	)
}

@(private)
pavings_bind :: proc(p: ^Pavings) {
	for &bindings, paving in p.bindings {
		finish := paving_finishes[paving]
		finish.first_scan = u32(model.scan(.Mineral, 0))
		finish.scan_count = u32(model.scan_counts[.Mineral])
		bindings = bind_group(p.layout, {
			{
				buffer = wgpu.DeviceCreateBufferWithData(r.device, &{usage = {.Uniform}}, finish),
				size   = size_of(Paving_Finish),
			},
			{textureView = r.textures[paving_maps[paving][0]]},
			{textureView = r.textures[paving_maps[paving][1]]},
			{textureView = r.scuffs},
			{textureView = r.textures[.Scans]},
		})
	}
}

@(private)
pavings_draw :: proc(p: ^Pavings, pass: wgpu.RenderPassEncoder) {
	wgpu.RenderPassEncoderSetPipeline(pass, p.pipeline)
	wgpu.RenderPassEncoderSetVertexBuffer(pass, 0, p.vertices, 0, wgpu.BufferGetSize(p.vertices))
	wgpu.RenderPassEncoderSetIndexBuffer(pass, p.indices, .Uint16, 0, wgpu.BufferGetSize(p.indices))
	for bindings, paving in p.bindings {
		start, end := p.starts[int(paving)], p.starts[int(paving) + 1]
		wgpu.RenderPassEncoderSetBindGroup(pass, 1, bindings)
		draw_indexed(pass, end - start, 1, start)
	}
}

// Linear light from an sRGB byte.
@(private, require_results)
linear :: proc "contextless" (channel: u8) -> f32 {
	c := f32(channel) / 255
	return c / 12.92 if c <= .04045 else math.pow((c + .055) / 1.055, 2.4)
}

// Linear light from an sRGB color, 0xRRGGBB.
@(private, require_results)
linear_color :: proc "contextless" (hex: u32) -> [3]f32 {
	return {linear(u8(hex >> 16)), linear(u8(hex >> 8)), linear(u8(hex))}
}
