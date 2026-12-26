package render

import "core:math"
import "vendor:wgpu"

@(private)
Floor :: struct {
	layout:            wgpu.BindGroupLayout,
	bindings:          wgpu.BindGroup,
	pipeline:          wgpu.RenderPipeline,
	vertices, indices: wgpu.Buffer,
}

// Matches `Finish` in floor.wgsl.
@(private)
Finish :: struct {
	tint:            [3]f32,
	roughness:       f32,
	normal_strength: f32,
	_:               [3]f32,
}

@(private)
Slab :: struct {
	x, z, width, depth: f32,
}

// Two full-width runs, joined by strips either side of the stairwell.
@(private, rodata)
floor_slabs := [?]Slab {
	{0, 21, 5.94, 66},
	{0, -36.84, 5.94, 34.32},
	{1.985, -15.84, 1.97, 7.68},
	{-1.985, -15.84, 1.97, 7.68},
}

// Metres covered by one repeat of the concrete texture.
@(private)
FLOOR_REPEAT :: 3.54

@(private)
floor_init :: proc(floor: ^Floor) {
	vertices: [len(floor_slabs) * 4]Vertex
	indices: [len(floor_slabs) * 6]u16
	for slab, i in floor_slabs {
		// Positions in metres give separate slabs one continuous surface.
		for corner in 0 ..< 4 {
			x := slab.x + slab.width * (f32(corner % 2) - .5)
			z := slab.z + slab.depth * (f32(corner / 2) - .5)
			vertices[i * 4 + corner] = {{x, 0, z}, {0, 1, 0}, [2]f32{x, -z} / FLOOR_REPEAT}
		}
		for corner, j in ([6]u16{0, 2, 1, 2, 3, 1}) {
			indices[i * 6 + j] = u16(i * 4) + corner
		}
	}
	floor.vertices = wgpu.DeviceCreateBufferWithData(r.device, &{usage = {.Vertex}}, vertices[:])
	floor.indices = wgpu.DeviceCreateBufferWithData(r.device, &{usage = {.Index}}, indices[:])

	floor.layout = bind_group_layout({
		uniform_entry(0),
		texture_entry(1, ._2D),
		texture_entry(2, ._2D),
		texture_entry(3, ._2D),
		texture_entry(4, ._2D),
		sampler_entry(5),
	})
	attributes := [?]wgpu.VertexAttribute {
		{format = .Float32x3, offset = u64(offset_of(Vertex, position)), shaderLocation = 0},
		{format = .Float32x3, offset = u64(offset_of(Vertex, normal)), shaderLocation = 1},
		{format = .Float32x2, offset = u64(offset_of(Vertex, uv)), shaderLocation = 2},
	}
	floor.pipeline = create_pipeline(
		#load("station.wgsl", string) + #load("floor.wgsl", string),
		{r.frame_layout, floor.layout},
		{{
			stepMode       = .Vertex,
			arrayStride    = size_of(Vertex),
			attributeCount = len(attributes),
			attributes     = raw_data(&attributes),
		}},
		SCENE_FORMAT,
		true,
	)
}

@(private)
floor_bind :: proc(floor: ^Floor) {
	finish := Finish {
		tint            = {linear(0xbc), linear(0xd8), linear(0xff)},
		roughness       = .68,
		normal_strength = .6,
	}
	floor.bindings = bind_group(floor.layout, {
		{
			buffer = wgpu.DeviceCreateBufferWithData(r.device, &{usage = {.Uniform}}, finish),
			size   = size_of(Finish),
		},
		{textureView = r.textures[.Floor_Color]},
		{textureView = r.textures[.Floor_Normal]},
		{textureView = r.textures[.Asphalt]},
		{textureView = r.textures[.Scuffs]},
		{sampler = wgpu.DeviceCreateSampler(r.device, &{
			addressModeU  = .Repeat,
			addressModeV  = .Repeat,
			magFilter     = .Linear,
			minFilter     = .Linear,
			mipmapFilter  = .Linear,
			lodMaxClamp   = 32,
			maxAnisotropy = 8,
		})},
	})
}

@(private)
floor_draw :: proc(floor: ^Floor, pass: wgpu.RenderPassEncoder) {
	wgpu.RenderPassEncoderSetPipeline(pass, floor.pipeline)
	wgpu.RenderPassEncoderSetBindGroup(pass, 1, floor.bindings)
	wgpu.RenderPassEncoderSetVertexBuffer(pass, 0, floor.vertices, 0, wgpu.BufferGetSize(floor.vertices))
	wgpu.RenderPassEncoderSetIndexBuffer(pass, floor.indices, .Uint16, 0, wgpu.BufferGetSize(floor.indices))
	wgpu.RenderPassEncoderDrawIndexed(pass, len(floor_slabs) * 6, 1, 0, 0, 0)
}

// Linear light from an sRGB byte.
@(private, require_results)
linear :: proc "contextless" (channel: u8) -> f32 {
	c := f32(channel) / 255
	return c / 12.92 if c <= .04045 else math.pow((c + .055) / 1.055, 2.4)
}
