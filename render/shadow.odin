package render

import "base:runtime"
import "core:math/linalg"
import "vendor:wgpu"

@(private)
SHADOW_SIZE :: [2]u32{8192, 4096}

// Metres from the platform's centre to the sun camera, and its orthographic
// volume, which holds the whole platform and what shades it in either year.
@(private)
SUN_DISTANCE :: 128
@(private)
SUN_NEAR, SUN_FAR :: 2, 223

@(private)
Shadows :: struct {
	views:          [Era]wgpu.TextureView,
	bindings:       [Era]wgpu.BindGroup,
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
	outline:                       wgpu.Buffer, // An `Outline`.
	alpha:                         wgpu.Texture,
	cut_out:                       wgpu.BindGroup,
}

// Matches `Outline` in shadow.wgsl.
@(private)
Outline :: struct {
	cutoff: f32,
	sways:  b32,
}

@(private)
shadows_init :: proc(s: ^Shadows) {
	sun_layout := bind_group_layout({uniform_entry(0)})
	size := SHADOW_SIZE / 2 if .Memory in r.limits else SHADOW_SIZE
	for &view, era in s.views {
		view = wgpu.TextureCreateView(create_texture(DEPTH_FORMAT, {size.x, size.y, 1}, usage = {.RenderAttachment, .TextureBinding}))
		s.bindings[era] = bind_group(sun_layout, {{buffer = r.suns[era], size = size_of(matrix[4, 4]f32)}})
	}
	s.cut_out_layout = bind_group_layout({uniform_entry(0), texture_entry(1, ._2D), sampler_entry(2)})

	module := shader_module(#load("instance.wgsl", string) + #load("sway.wgsl", string) + #load("shadow.wgsl", string))
	defer wgpu.ShaderModuleRelease(module)
	position := wgpu.VertexAttribute{format = .Float32x3, shaderLocation = 0}
	uv := wgpu.VertexAttribute{format = .Float32x2, shaderLocation = 5}
	buffers := [?]wgpu.VertexBufferLayout {
		{stepMode = .Vertex, arrayStride = size_of([3]f32), attributeCount = 1, attributes = &position},
		instance_layout(),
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

// Add a mesh to the next shadow map. Takes ownership of the arrays, which come from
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
// below `cutoff`, and bend it as the breeze does at the start if it `sways`. Takes
// ownership of the arrays like `render_cast`.
@(export)
render_cut_out :: proc "c" (uvs: [^][2]f32, rgba: [^]byte, width, height: i32, cutoff: f32, sways: b32) {
	context = runtime.default_context()
	caster := &r.shadows.casters[len(r.shadows.casters) - 1]
	vertices := int(wgpu.BufferGetSize(caster.positions) / size_of([3]f32))
	pixels := rgba[:width * height * 4]
	defer delete(pixels)
	caster.uvs = upload_buffer({.Vertex}, uvs[:vertices])
	caster.outline = wgpu.DeviceCreateBufferWithData(r.device, &{usage = {.Uniform}}, Outline{cutoff, sways})
	caster.alpha = upload_channel(pixels, int(width), int(height), 3)
	view := wgpu.TextureCreateView(caster.alpha)
	defer wgpu.TextureViewRelease(view)
	sampler := surface_sampler(.ClampToEdge)
	defer wgpu.SamplerRelease(sampler)
	caster.cut_out = bind_group(r.shadows.cut_out_layout, {
		{buffer = caster.outline, size = size_of(Outline)},
		{textureView = view},
		{sampler = sampler},
	})
}

// Draw the casters into the map for `era` and release them. Until this runs,
// everything is lit.
@(export)
render_shadows :: proc "c" (era: Era) {
	context = runtime.default_context()
	s := &r.shadows
	encoder := wgpu.DeviceCreateCommandEncoder(r.device)
	defer wgpu.CommandEncoderRelease(encoder)
	pass := wgpu.CommandEncoderBeginRenderPass(encoder, &{
		depthStencilAttachment = &{
			view            = s.views[era],
			depthLoadOp     = .Clear,
			depthStoreOp    = .Store,
			depthClearValue = 0,
		},
	})
	defer wgpu.RenderPassEncoderRelease(pass)
	wgpu.RenderPassEncoderSetBindGroup(pass, 0, s.bindings[era])
	for c in s.casters {
		wgpu.RenderPassEncoderSetPipeline(pass, s.pipelines[int(c.uvs != nil)][int(c.two_sided)])
		wgpu.RenderPassEncoderSetVertexBuffer(pass, 0, c.positions, 0, wgpu.BufferGetSize(c.positions))
		wgpu.RenderPassEncoderSetVertexBuffer(pass, 1, c.instances, 0, wgpu.BufferGetSize(c.instances))
		if c.uvs != nil {
			wgpu.RenderPassEncoderSetVertexBuffer(pass, 2, c.uvs, 0, wgpu.BufferGetSize(c.uvs))
			wgpu.RenderPassEncoderSetBindGroup(pass, 1, c.cut_out)
		}
		wgpu.RenderPassEncoderSetIndexBuffer(pass, c.indices, .Uint32, 0, wgpu.BufferGetSize(c.indices))
		draw_indexed(pass, c.count, c.copies)
	}
	wgpu.RenderPassEncoderEnd(pass)
	commands := wgpu.CommandEncoderFinish(encoder)
	defer wgpu.CommandBufferRelease(commands)
	wgpu.QueueSubmit(r.queue, {commands})

	for c in s.casters {
		for buffer in ([?]wgpu.Buffer{c.positions, c.indices, c.instances, c.uvs, c.outline}) {
			if buffer != nil {
				wgpu.BufferDestroy(buffer)
				wgpu.BufferRelease(buffer)
			}
		}
		if c.uvs != nil {
			wgpu.BindGroupRelease(c.cut_out)
			destroy_texture(c.alpha)
		}
	}
	delete(s.casters)
	s.casters = nil
}

// World to the shadow map's clip space, with depth 1 nearest the sun.
@(private, require_results)
sun_projection_matrix :: proc "contextless" (era: Era) -> matrix[4, 4]f32 {
	light := daylights[era]
	eye := linalg.normalize(light.direction) * SUN_DISTANCE
	projection := parallel_projection(light.half_width, light.bottom, light.top, SUN_NEAR, SUN_FAR)
	return projection * linalg.matrix4_look_at_f32(eye, {}, {0, 1, 0})
}

// Depth runs from 1 at the near plane to 0 at the far one.
@(private, require_results)
parallel_projection :: proc "contextless" (half_width, bottom, top, near, far: f32) -> matrix[4, 4]f32 {
	height, depth := top - bottom, far - near
	return {
		1 / half_width, 0, 0, 0,
		0, 2 / height, 0, -(top + bottom) / height,
		0, 0, 1 / depth, far / depth,
		0, 0, 0, 1,
	}
}

// From clip space to texture coordinates, whose rows run downwards. Keeps the depth.
@(private)
TO_TEXTURE :: matrix[4, 4]f32{
	.5, 0, 0, .5,
	0, -.5, 0, .5,
	0, 0, 1, 0,
	0, 0, 0, 1,
}
