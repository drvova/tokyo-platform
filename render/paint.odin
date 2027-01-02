package render

import "core:math/linalg"
import "cull"
import "vendor:wgpu"

@(private)
Paint :: struct {
	layout:        wgpu.BindGroupLayout,
	bindings:      wgpu.BindGroup,
	pipelines:     [2]wgpu.RenderPipeline, // By whether the mesh has two sides.
	stud_pipeline: wgpu.RenderPipeline,
	hide_pipeline: wgpu.RenderPipeline, // Only for the depth.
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
	SHADER :: STATION_SHADER + RUIN_SHADER + #load("generated/relief.wgsl", string) + #load("instance.wgsl", string) + #load("scans.wgsl", string) + #load("paint.wgsl", string)
	layouts := [?]wgpu.BindGroupLayout{r.frame_layout, paint.layout}
	for &pipeline, two_sided in paint.pipelines {
		pipeline = create_pipeline(SHADER, layouts[:], buffers[:1], SCENE_FORMAT, true, cull = .None if two_sided == 1 else .Back)
	}
	paint.hide_pipeline = create_pipeline(
		SHADER, layouts[:], buffers[:1], SCENE_FORMAT, true, "hide",
		// Farther than the same triangle in full, however that rounds.
		depth_bias = -16,
		colors = false,
	)
	paint.stud_pipeline = create_pipeline(SHADER, layouts[:], buffers[:], SCENE_FORMAT, true, vertex = "stud")
	paint.stud_indices = create_stud_indices()
}

@(private)
paint_bind :: proc(paint: ^Paint) {
	paint.bindings = bind_group(paint.layout, {{textureView = r.scuffs}, {textureView = r.textures[.Scans]}})
}

// Draw what hides much of the rest before anything else, so that what is behind it is never
// shaded. These are the clusters that `paint_draw` goes on to draw, as nothing would cover
// the difference between two levels of detail.
@(private)
paint_hide :: proc(paint: ^Paint, pass: wgpu.RenderPassEncoder, views: Views) {
	wgpu.RenderPassEncoderSetPipeline(pass, paint.hide_pipeline)
	wgpu.RenderPassEncoderSetBindGroup(pass, 1, paint.bindings)
	for mesh in paint.meshes {
		view := views[mesh.body].? or_continue
		if mesh.body == .Train || mesh.two_sided || !cull.sees_any(view, mesh.chunks) {
			continue
		}
		wgpu.RenderPassEncoderSetBindGroup(pass, 0, r.frame_bindings[mesh.body])
		wgpu.RenderPassEncoderSetVertexBuffer(pass, 0, mesh.vertices, 0, wgpu.BufferGetSize(mesh.vertices))
		wgpu.RenderPassEncoderSetIndexBuffer(pass, mesh.indices, .Uint32, 0, wgpu.BufferGetSize(mesh.indices))
		draw_chunks(pass, view, mesh.chunks, only_hiding = true)
	}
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

@(private, require_results)
paint_clusters :: proc(vertices: []Paint_Vertex, indices: []u32, body: Body, two_sided: bool) -> ([]cull.Chunk, []u32) {
	// Paint does not run into other paint.
	alike :: proc(a, b: Paint_Vertex) -> f32 {
		if a.color_roughness != b.color_roughness || a.normal_metalness.w != b.normal_metalness.w || a.glow != b.glow {
			return 0
		}
		n, m := linalg.array_cast(a.normal_metalness.xyz, f32), linalg.array_cast(b.normal_metalness.xyz, f32)
		return 2 + linalg.dot(n, m) / (32767 * 32767)
	}
	return cull.clusters(vertices, indices, alike, can_turn_away = !two_sided && body != .Train)
}

// Add a painted mesh to every later frame with `body` in it. Takes ownership of the
// arrays. The train's meshes stand relative to its nose.
@(private)
paint_add :: proc(paint: ^Paint, vertices: []Paint_Vertex, indices: []u32, body: Body, two_sided: bool) {
	chunks, sorted := paint_clusters(vertices, indices, body, two_sided)
	delete(indices)
	append(&paint.meshes, Paint_Mesh{
		vertices  = upload_buffer({.Vertex}, vertices),
		indices   = upload_buffer({.Index}, sorted),
		chunks    = chunks,
		body      = body,
		two_sided = two_sided,
	})
}
