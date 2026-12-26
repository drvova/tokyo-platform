package render

import "cull"
import "vendor:wgpu"

@(private)
Plants :: struct {
	layout:   wgpu.BindGroupLayout,
	pipeline: wgpu.RenderPipeline,
	meshes:   [dynamic]Plant_Mesh,
}

// Matches the constants in plants.wgsl.
@(private)
Plant_Kind :: enum u32 {
	Ground_Cover,
	Branch,
	Pondweed,
	Pond,
}

@(private)
Plant_Vertex :: struct {
	position: [3]f32,
	normal:   [4]i16, // Signed normalized. The last is unused.
	uv:       [2]f32,
	color:    [3]f32, // Can be brighter than one.
}
#assert(size_of(Plant_Vertex) == 40)

// Matches `Finish` in plants.wgsl.
@(private)
Plant_Finish :: struct {
	kind:      Plant_Kind,
	roughness: f32,
	cutoff:    f32,
	_:         f32,
}

@(private)
Plant_Mesh :: struct {
	vertices, indices: wgpu.Buffer,
	chunks:            []cull.Chunk,
	bindings:          wgpu.BindGroup,
}

@(private)
plants_init :: proc(p: ^Plants) {
	p.layout = bind_group_layout({uniform_entry(0), texture_entry(1, ._2D), sampler_entry(2)})
	attributes := [?]wgpu.VertexAttribute {
		{format = .Float32x3, offset = u64(offset_of(Plant_Vertex, position)), shaderLocation = 0},
		{format = .Snorm16x4, offset = u64(offset_of(Plant_Vertex, normal)), shaderLocation = 1},
		{format = .Float32x2, offset = u64(offset_of(Plant_Vertex, uv)), shaderLocation = 2},
		{format = .Float32x3, offset = u64(offset_of(Plant_Vertex, color)), shaderLocation = 3},
	}
	p.pipeline = create_pipeline(
		STATION_SHADER + #load("leaves.wgsl", string) + #load("sway.wgsl", string) + #load("plants.wgsl", string),
		{r.frame_layout, p.layout},
		{{
			stepMode       = .Vertex,
			arrayStride    = size_of(Plant_Vertex),
			attributeCount = len(attributes),
			attributes     = raw_data(&attributes),
		}},
		SCENE_FORMAT,
		true,
		cull = .None,
	)
}

@(private)
plants_draw :: proc(p: ^Plants, pass: wgpu.RenderPassEncoder, view: cull.View) {
	wgpu.RenderPassEncoderSetPipeline(pass, p.pipeline)
	for mesh in p.meshes {
		if !cull.sees_any(view, mesh.chunks) {
			continue
		}
		wgpu.RenderPassEncoderSetBindGroup(pass, 1, mesh.bindings)
		wgpu.RenderPassEncoderSetVertexBuffer(pass, 0, mesh.vertices, 0, wgpu.BufferGetSize(mesh.vertices))
		wgpu.RenderPassEncoderSetIndexBuffer(pass, mesh.indices, .Uint32, 0, wgpu.BufferGetSize(mesh.indices))
		draw_chunks(pass, view, mesh.chunks)
	}
}

// Grow a mesh in every later frame of 2126. Takes ownership of the arrays. A mesh without
// a picture has a negative cutoff.
@(private)
plants_add :: proc(
	p: ^Plants,
	vertices: []Plant_Vertex,
	indices: []u32,
	finish: Plant_Finish,
	picture: Texture_Id,
	anisotropy: i32,
) {
	SWAY :: .07 // Meters, farther than sway.wgsl bends anything.
	chunks := cull.chop(vertices, indices, SWAY, can_turn_away = false)
	uniform := wgpu.DeviceCreateBufferWithData(r.device, &{usage = {.Uniform}}, finish)
	append(&p.meshes, Plant_Mesh{
		vertices = upload_buffer({.Vertex}, vertices),
		indices  = upload_buffer({.Index}, indices),
		chunks   = chunks,
		bindings = bind_group(p.layout, {
			{buffer = uniform, size = size_of(Plant_Finish)},
			{textureView = texture_view(picture)},
			{sampler = surface_sampler(.ClampToEdge, u16(anisotropy))},
		}),
	})
}
