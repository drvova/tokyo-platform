package render

import "cull"
import "vendor:wgpu"

@(private)
Paint :: struct {
	layout:        wgpu.BindGroupLayout,
	bindings:      wgpu.BindGroup,
	pipelines:     [2]wgpu.RenderPipeline, // By whether the mesh has two sides.
	stud_pipeline: wgpu.RenderPipeline,
	meshes:        [dynamic]Paint_Mesh,
	stud_indices:  wgpu.Buffer,
	studs:         [dynamic]Stud_Row,
}

@(private)
Paint_Vertex :: struct {
	position:         [3]f32,
	normal_metalness: [4]i16, // Signed normalized.
	color_roughness:  [4]u16, // Unsigned normalized, in linear light.
	glow:             f32, // Times the color. For what weathers instead, the number of its scan below zero.
}
#assert(size_of(Paint_Vertex) == 32)

@(private)
Paint_Mesh :: struct {
	vertices, indices: wgpu.Buffer,
	chunks:            []cull.Chunk,
	body:              Body,
	two_sided:         bool,
}

@(private)
paint_init :: proc(paint: ^Paint) {
	paint.layout = bind_group_layout({texture_entry(0, ._2D), texture_entry(1, ._2DArray)})
	attributes := [?]wgpu.VertexAttribute {
		{format = .Float32x3, offset = u64(offset_of(Paint_Vertex, position)), shaderLocation = 0},
		{format = .Snorm16x4, offset = u64(offset_of(Paint_Vertex, normal_metalness)), shaderLocation = 5},
		{format = .Unorm16x4, offset = u64(offset_of(Paint_Vertex, color_roughness)), shaderLocation = 6},
		{format = .Float32, offset = u64(offset_of(Paint_Vertex, glow)), shaderLocation = 7},
	}
	buffers := [?]wgpu.VertexBufferLayout {
		{
			stepMode       = .Vertex,
			arrayStride    = size_of(Paint_Vertex),
			attributeCount = len(attributes),
			attributes     = raw_data(&attributes),
		},
		instance_layout(),
	}
	SHADER :: STATION_SHADER + RUIN_SHADER + #load("instance.wgsl", string) + #load("scans.wgsl", string) + #load("paint.wgsl", string)
	layouts := [?]wgpu.BindGroupLayout{r.frame_layout, paint.layout}
	for &pipeline, two_sided in paint.pipelines {
		pipeline = create_pipeline(SHADER, layouts[:], buffers[:1], SCENE_FORMAT, true, cull = .None if two_sided == 1 else .Back)
	}
	paint.stud_pipeline = create_pipeline(SHADER, layouts[:], buffers[:], SCENE_FORMAT, true, vertex = "stud")
	paint.stud_indices = create_stud_indices()
}

@(private)
paint_bind :: proc(paint: ^Paint) {
	paint.bindings = bind_group(paint.layout, {{textureView = r.scuffs}, {textureView = r.textures[.Scans]}})
}

@(private)
paint_draw :: proc(paint: ^Paint, pass: wgpu.RenderPassEncoder, views: Views) {
	wgpu.RenderPassEncoderSetBindGroup(pass, 1, paint.bindings)
	for mesh in paint.meshes {
		view := views[mesh.body].? or_continue
		if !cull.sees_any(view, mesh.chunks) {
			continue
		}
		wgpu.RenderPassEncoderSetPipeline(pass, paint.pipelines[int(mesh.two_sided)])
		wgpu.RenderPassEncoderSetBindGroup(pass, 0, r.frame_bindings[mesh.body])
		wgpu.RenderPassEncoderSetVertexBuffer(pass, 0, mesh.vertices, 0, wgpu.BufferGetSize(mesh.vertices))
		wgpu.RenderPassEncoderSetIndexBuffer(pass, mesh.indices, .Uint32, 0, wgpu.BufferGetSize(mesh.indices))
		draw_chunks(pass, view, mesh.chunks)
	}
}

// Add a painted mesh to every later frame with `body` in it. Takes ownership of the
// arrays. The train's meshes stand relative to its nose.
@(private)
paint_add :: proc(paint: ^Paint, vertices: []Paint_Vertex, indices: []u32, body: Body, two_sided: bool) {
	one_sided_station := !two_sided && body != .Train
	chunks := cull.chop(vertices, indices, 0, can_turn_away = one_sided_station)
	if one_sided_station {
		occluders_add(&r.occluders, body, vertices, indices)
	}
	append(&paint.meshes, Paint_Mesh{
		vertices  = upload_buffer({.Vertex}, vertices),
		indices   = upload_buffer({.Index}, indices),
		chunks    = chunks,
		body      = body,
		two_sided = two_sided,
	})
}
