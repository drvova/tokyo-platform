package render

import "base:runtime"
import "core:math/linalg"
import "vendor:wgpu"

@(private)
SHADOW_SIZE :: wgpu.Extent3D{8192, 4096, 1}

// Metres from the platform's centre to the sun camera, and its orthographic
// volume, which holds the whole platform and what shades it.
@(private)
SUN_DISTANCE :: 128
@(private)
SUN_LEFT, SUN_RIGHT, SUN_BOTTOM, SUN_TOP :: -46, 46, -22, 24
@(private)
SUN_NEAR, SUN_FAR :: 2, 223

@(private)
Shadows :: struct {
	view:           wgpu.TextureView,
	bindings:       wgpu.BindGroup,
	cut_out_layout: wgpu.BindGroupLayout,
	// By whether the mesh is cut out, then whether it has two sides.
	pipelines:      [2][2]wgpu.RenderPipeline,
	// Waiting for `render_shadows`.
	casters:        [dynamic]Caster,
}

@(private)
Caster :: struct {
	positions, indices, instances: wgpu.Buffer,
	count, copies:                 u32,
	two_sided:                     bool,
	// Nil for a solid mesh.
	uvs:                           wgpu.Buffer,
	cutoff:                        wgpu.Buffer,
	alpha:                         wgpu.Texture,
	cut_out:                       wgpu.BindGroup,
}

@(private)
shadows_init :: proc(s: ^Shadows) {
	map_texture := create_texture(DEPTH_FORMAT, SHADOW_SIZE, usage = {.RenderAttachment, .TextureBinding})
	s.view = wgpu.TextureCreateView(map_texture)
	sun_layout := bind_group_layout({uniform_entry(0)})
	s.bindings = bind_group(sun_layout, {{buffer = r.sun, size = size_of(matrix[4, 4]f32)}})
	s.cut_out_layout = bind_group_layout({uniform_entry(0), texture_entry(1, ._2D), sampler_entry(2)})

	module := shader_module(#load("shadow.wgsl", string))
	defer wgpu.ShaderModuleRelease(module)
	position := wgpu.VertexAttribute{format = .Float32x3, shaderLocation = 0}
	columns: [4]wgpu.VertexAttribute
	for &column, i in columns {
		column = {format = .Float32x4, offset = u64(i * size_of([4]f32)), shaderLocation = u32(i + 1)}
	}
	uv := wgpu.VertexAttribute{format = .Float32x2, shaderLocation = 5}
	buffers := [?]wgpu.VertexBufferLayout {
		{stepMode = .Vertex, arrayStride = size_of([3]f32), attributeCount = 1, attributes = &position},
		{stepMode = .Instance, arrayStride = size_of(matrix[4, 4]f32), attributeCount = 4, attributes = raw_data(&columns)},
		{stepMode = .Vertex, arrayStride = size_of([2]f32), attributeCount = 1, attributes = &uv},
	}
	for &kind, cut_out in s.pipelines {
		layouts := [?]wgpu.BindGroupLayout{sun_layout, s.cut_out_layout}
		layout := pipeline_layout(layouts[:1 + cut_out])
		defer wgpu.PipelineLayoutRelease(layout)
		mask := wgpu.FragmentState{module = module, entryPoint = "cut_out_mask"}
		for &pipeline, two_sided in kind {
			pipeline = wgpu.DeviceCreateRenderPipeline(r.device, &{
				layout = layout,
				vertex = {
					module      = module,
					entryPoint  = "cut_out" if cut_out == 1 else "solid",
					bufferCount = uint(2 + cut_out),
					buffers     = raw_data(&buffers),
				},
				// Back faces cast, which keeps lit front faces clear of their own shadow.
				primitive = {
					topology  = .TriangleList,
					frontFace = .CCW,
					cullMode  = .None if two_sided == 1 else .Front,
				},
				depthStencil = &{
					format            = DEPTH_FORMAT,
					depthWriteEnabled = .True,
					depthCompare      = .GreaterEqual,
				},
				multisample = {count = 1, mask = max(u32)},
				fragment = &mask if cut_out == 1 else nil,
			})
		}
	}
}

// Add a mesh to the shadow map. Takes ownership of the arrays, which come from
// `render_alloc`.
@(export)
render_cast :: proc "c" (
	positions: [^][3]f32, vertices: i32,
	indices: [^]u32, count: i32,
	instances: [^]matrix[4, 4]f32, copies: i32,
	two_sided: b32,
) {
	context = runtime.default_context()
	append(&r.shadows.casters, Caster{
		positions = upload_buffer({.Vertex}, positions[:vertices]),
		indices   = upload_buffer({.Index}, indices[:count]),
		instances = upload_buffer({.Vertex}, instances[:copies]),
		count     = u32(count),
		copies    = u32(copies),
		two_sided = bool(two_sided),
	})
}

// Let light through the latest caster wherever its texture's alpha is at or
// below `cutoff`. Takes ownership of the arrays like `render_cast`.
@(export)
render_cut_out :: proc "c" (uvs: [^][2]f32, rgba: [^]byte, width, height: i32, cutoff: f32) {
	context = runtime.default_context()
	caster := &r.shadows.casters[len(r.shadows.casters) - 1]
	vertices := int(wgpu.BufferGetSize(caster.positions) / size_of([3]f32))
	pixels := rgba[:width * height * 4]
	defer delete(pixels)
	caster.uvs = upload_buffer({.Vertex}, uvs[:vertices])
	caster.cutoff = wgpu.DeviceCreateBufferWithData(r.device, &{usage = {.Uniform}}, cutoff)
	caster.alpha = upload_channel(pixels, int(width), int(height), 3)
	view := wgpu.TextureCreateView(caster.alpha)
	defer wgpu.TextureViewRelease(view)
	sampler := surface_sampler(.ClampToEdge)
	defer wgpu.SamplerRelease(sampler)
	caster.cut_out = bind_group(r.shadows.cut_out_layout, {
		{buffer = caster.cutoff, size = size_of(f32)},
		{textureView = view},
		{sampler = sampler},
	})
}

// Draw the casters into the map and release them. Until this runs, everything
// is lit.
@(export)
render_shadows :: proc "c" () {
	context = runtime.default_context()
	s := &r.shadows
	encoder := wgpu.DeviceCreateCommandEncoder(r.device)
	defer wgpu.CommandEncoderRelease(encoder)
	pass := wgpu.CommandEncoderBeginRenderPass(encoder, &{
		depthStencilAttachment = &{
			view            = s.view,
			depthLoadOp     = .Clear,
			depthStoreOp    = .Store,
			depthClearValue = 0,
		},
	})
	defer wgpu.RenderPassEncoderRelease(pass)
	wgpu.RenderPassEncoderSetBindGroup(pass, 0, s.bindings)
	for c in s.casters {
		wgpu.RenderPassEncoderSetPipeline(pass, s.pipelines[int(c.uvs != nil)][int(c.two_sided)])
		wgpu.RenderPassEncoderSetVertexBuffer(pass, 0, c.positions, 0, wgpu.BufferGetSize(c.positions))
		wgpu.RenderPassEncoderSetVertexBuffer(pass, 1, c.instances, 0, wgpu.BufferGetSize(c.instances))
		if c.uvs != nil {
			wgpu.RenderPassEncoderSetVertexBuffer(pass, 2, c.uvs, 0, wgpu.BufferGetSize(c.uvs))
			wgpu.RenderPassEncoderSetBindGroup(pass, 1, c.cut_out)
		}
		wgpu.RenderPassEncoderSetIndexBuffer(pass, c.indices, .Uint32, 0, wgpu.BufferGetSize(c.indices))
		wgpu.RenderPassEncoderDrawIndexed(pass, c.count, c.copies, 0, 0, 0)
	}
	wgpu.RenderPassEncoderEnd(pass)
	commands := wgpu.CommandEncoderFinish(encoder)
	defer wgpu.CommandBufferRelease(commands)
	wgpu.QueueSubmit(r.queue, {commands})

	for c in s.casters {
		for buffer in ([?]wgpu.Buffer{c.positions, c.indices, c.instances, c.uvs, c.cutoff}) {
			if buffer != nil {
				wgpu.BufferDestroy(buffer)
				wgpu.BufferRelease(buffer)
			}
		}
		if c.uvs != nil {
			wgpu.BindGroupRelease(c.cut_out)
			wgpu.TextureDestroy(c.alpha)
			wgpu.TextureRelease(c.alpha)
		}
	}
	delete(s.casters)
	s.casters = nil
}

@(private, require_results)
upload_buffer :: proc(usage: wgpu.BufferUsageFlags, data: []$T) -> wgpu.Buffer {
	defer delete(data)
	return wgpu.DeviceCreateBufferWithData(r.device, &{usage = usage}, data)
}

// World to the shadow map's clip space, with depth 1 nearest the sun.
@(private, require_results)
sun_projection_matrix :: proc "contextless" () -> matrix[4, 4]f32 {
	DEPTH :: f32(SUN_FAR - SUN_NEAR)
	WIDTH :: f32(SUN_RIGHT - SUN_LEFT)
	HEIGHT :: f32(SUN_TOP - SUN_BOTTOM)
	projection := matrix[4, 4]f32{
		2 / WIDTH, 0, 0, -f32(SUN_RIGHT + SUN_LEFT) / WIDTH,
		0, 2 / HEIGHT, 0, -f32(SUN_TOP + SUN_BOTTOM) / HEIGHT,
		0, 0, 1 / DEPTH, SUN_FAR / DEPTH,
		0, 0, 0, 1,
	}
	eye := linalg.normalize(SUN_DIRECTION) * SUN_DISTANCE
	return projection * linalg.matrix4_look_at_f32(eye, {}, {0, 1, 0})
}
