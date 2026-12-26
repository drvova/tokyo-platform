package render

import "base:runtime"
import "core:math/bits"
import "core:slice"
import "vendor:wgpu"

@(private)
Textured :: struct {
	layout:      wgpu.BindGroupLayout,
	pipelines:   [Variant]wgpu.RenderPipeline,
	white:       wgpu.TextureView,
	opaque:      [dynamic]Textured_Mesh,
	transparent: [dynamic]Textured_Mesh,
}

// Matches `variant` in src/render.ts.
@(private)
Variant :: enum i32 {
	Solid,
	Decal, // Lies on another surface and wins against it.
	Cut_Out,
	Leaves,
	Glass,
	Two_Sided_Glass,
}

// Matches `texturedVertices` in src/render.ts. The train's stand relative to its
// nose, and everything else's in world space.
@(private)
Textured_Vertex :: struct {
	position: [3]f32,
	normal:   [4]i16, // Signed normalized. The last is unused.
	uv:       [2]f32,
	glow:     f32, // Times the glow map.
}
#assert(size_of(Textured_Vertex) == 32)

// Matches `Finish` in textured.wgsl.
@(private)
Textured_Finish :: struct {
	tint:             [3]f32,
	opacity:          f32,
	roughness:        f32,
	metalness:        f32,
	normal_strength:  f32,
	cutoff:           f32,
	packed_roughness: f32,
	_:                [3]f32,
}

// An `Asset`, or a picture from `render_picture`. Negative for none.
@(private)
Texture_Id :: distinct i32

// Matches `texturedMaterial` in src/render.ts.
@(private)
Textured_Material :: struct {
	using finish:                 Textured_Finish,
	color, normal, rough, glow:   Texture_Id,
	variant:                      Variant,
	repeats:                      b32,
	anisotropy:                   i32,
	_:                            i32,
}
#assert(size_of(Textured_Material) == 80)

@(private)
Textured_Mesh :: struct {
	vertices, indices: wgpu.Buffer,
	count:             u32,
	bindings:          wgpu.BindGroup,
	variant:           Variant,
	center:            [3]f32,
	body:              Body,
	depth:             f32, // In view space, set by `sort_transparent`.
}

@(private)
textured_init :: proc(t: ^Textured) {
	t.layout = bind_group_layout({
		uniform_entry(0),
		texture_entry(1, ._2D),
		texture_entry(2, ._2D),
		texture_entry(3, ._2D),
		texture_entry(4, ._2D),
		sampler_entry(5),
	})
	attributes := [?]wgpu.VertexAttribute {
		{format = .Float32x3, offset = u64(offset_of(Textured_Vertex, position)), shaderLocation = 0},
		{format = .Snorm16x4, offset = u64(offset_of(Textured_Vertex, normal)), shaderLocation = 1},
		{format = .Float32x2, offset = u64(offset_of(Textured_Vertex, uv)), shaderLocation = 2},
		{format = .Float32, offset = u64(offset_of(Textured_Vertex, glow)), shaderLocation = 3},
	}
	for &pipeline, variant in t.pipelines {
		fragment := "solid"
		#partial switch variant {
		case .Cut_Out: fragment = "cut_out"
		case .Leaves:  fragment = "leaves"
		}
		pipeline = create_pipeline(
			#load("station.wgsl", string) + #load("textured.wgsl", string),
			{r.frame_layout, t.layout},
			{{
				stepMode       = .Vertex,
				arrayStride    = size_of(Textured_Vertex),
				attributeCount = len(attributes),
				attributes     = raw_data(&attributes),
			}},
			SCENE_FORMAT,
			true,
			fragment,
			cull = .None if variant == .Leaves || variant == .Two_Sided_Glass else .Back,
			depth_bias = 4 if variant == .Decal else 0,
			blend = variant == .Glass || variant == .Two_Sided_Glass,
		)
	}
	white := create_texture(.RGBA8Unorm, {1, 1, 1})
	write_texture(white, 0, {255, 255, 255, 255}, 4, 1, {1, 1, 1})
	t.white = wgpu.TextureCreateView(white)
}

@(private)
textured_draw :: proc(t: ^Textured, meshes: []Textured_Mesh, pass: wgpu.RenderPassEncoder, bodies: bit_set[Body]) {
	for mesh in meshes {
		if mesh.body not_in bodies {
			continue
		}
		wgpu.RenderPassEncoderSetBindGroup(pass, 0, r.frame_bindings[mesh.body])
		wgpu.RenderPassEncoderSetPipeline(pass, t.pipelines[mesh.variant])
		wgpu.RenderPassEncoderSetBindGroup(pass, 1, mesh.bindings)
		wgpu.RenderPassEncoderSetVertexBuffer(pass, 0, mesh.vertices, 0, wgpu.BufferGetSize(mesh.vertices))
		wgpu.RenderPassEncoderSetIndexBuffer(pass, mesh.indices, .Uint32, 0, wgpu.BufferGetSize(mesh.indices))
		wgpu.RenderPassEncoderDrawIndexed(pass, mesh.count, 1, 0, 0, 0)
	}
}

// Glass blends over what is behind it, so the farthest is drawn first.
@(private)
sort_transparent :: proc(t: ^Textured, view: matrix[4, 4]f32, train: [3]f32) {
	for &mesh in t.transparent {
		center := mesh.center + (train if mesh.body == .Train else 0)
		mesh.depth = view[2, 0] * center.x + view[2, 1] * center.y + view[2, 2] * center.z
	}
	slice.stable_sort_by(t.transparent[:], proc(a, b: Textured_Mesh) -> bool {
		return a.depth < b.depth
	})
}

// Add a textured mesh to every later frame. Takes ownership of the memory, which
// comes from `render_alloc`.
@(export)
render_textured :: proc "c" (
	vertices: [^]Textured_Vertex, vertex_count: i32,
	indices: [^]u32, count: i32,
	material: ^Textured_Material,
	is_train: b32,
) {
	context = runtime.default_context()
	defer free(material)
	t := &r.textured
	low, high := vertices[0].position, vertices[0].position
	for v in vertices[1:vertex_count] {
		low = {min(low.x, v.position.x), min(low.y, v.position.y), min(low.z, v.position.z)}
		high = {max(high.x, v.position.x), max(high.y, v.position.y), max(high.z, v.position.z)}
	}
	finish := wgpu.DeviceCreateBufferWithData(r.device, &{usage = {.Uniform}}, material.finish)
	mesh := Textured_Mesh{
		vertices = upload_buffer({.Vertex}, vertices[:vertex_count]),
		indices  = upload_buffer({.Index}, indices[:count]),
		count    = u32(count),
		bindings = bind_group(t.layout, {
			{buffer = finish, size = size_of(Textured_Finish)},
			{textureView = texture_view(material.color)},
			{textureView = texture_view(material.normal)},
			{textureView = texture_view(material.rough)},
			{textureView = texture_view(material.glow)},
			{sampler = surface_sampler(.Repeat if material.repeats else .ClampToEdge, u16(material.anisotropy))},
		}),
		variant  = material.variant,
		center   = (low + high) / 2,
		body     = .Train if is_train else .Station,
	}
	switch material.variant {
	case .Solid, .Decal, .Cut_Out, .Leaves: append(&t.opaque, mesh)
	case .Glass, .Two_Sided_Glass:          append(&t.transparent, mesh)
	}
}

@(private, require_results)
texture_view :: proc(id: Texture_Id) -> wgpu.TextureView {
	if id < 0 {
		return r.textured.white
	}
	if int(id) < len(Asset) {
		return r.textures[Asset(id)]
	}
	return r.pictures[int(id) - len(Asset)]
}

// Copy one of the page's canvases, with mipmaps. The page fills the texture in
// `copy_canvas`, so the pixels never pass through here.
@(export)
render_picture :: proc "c" (width, height: u32, srgb: b32) -> Texture_Id {
	context = runtime.default_context()
	format := wgpu.TextureFormat.RGBA8UnormSrgb if srgb else .RGBA8Unorm
	levels := u32(bits.log2(uint(max(width, height)))) + 1
	texture := create_texture(format, {width, height, 1}, levels, usage = {.TextureBinding, .CopyDst, .RenderAttachment})
	copy_canvas(r.queue, texture)

	pipeline := create_pipeline(#load("mipmap.wgsl", string), {}, {}, format, false)
	defer wgpu.RenderPipelineRelease(pipeline)
	layout := wgpu.RenderPipelineGetBindGroupLayout(pipeline, 0)
	defer wgpu.BindGroupLayoutRelease(layout)
	encoder := wgpu.DeviceCreateCommandEncoder(r.device)
	defer wgpu.CommandEncoderRelease(encoder)
	level_view :: proc(texture: wgpu.Texture, format: wgpu.TextureFormat, level: u32) -> wgpu.TextureView {
		return wgpu.TextureCreateView(texture, &{
			format          = format,
			dimension       = ._2D,
			baseMipLevel    = level,
			mipLevelCount   = 1,
			arrayLayerCount = 1,
			aspect          = .All,
		})
	}
	for level in 1 ..< levels {
		source := level_view(texture, format, level - 1)
		defer wgpu.TextureViewRelease(source)
		target := level_view(texture, format, level)
		defer wgpu.TextureViewRelease(target)
		bindings := bind_group(layout, {{textureView = source}, {sampler = r.clamped}})
		defer wgpu.BindGroupRelease(bindings)
		pass := wgpu.CommandEncoderBeginRenderPass(encoder, &{
			colorAttachmentCount = 1,
			colorAttachments = &wgpu.RenderPassColorAttachment{
				view       = target,
				depthSlice = wgpu.DEPTH_SLICE_UNDEFINED,
				loadOp     = .Clear,
				storeOp    = .Store,
			},
		})
		defer wgpu.RenderPassEncoderRelease(pass)
		wgpu.RenderPassEncoderSetPipeline(pass, pipeline)
		wgpu.RenderPassEncoderSetBindGroup(pass, 0, bindings)
		wgpu.RenderPassEncoderDraw(pass, 3, 1, 0, 0)
		wgpu.RenderPassEncoderEnd(pass)
	}
	commands := wgpu.CommandEncoderFinish(encoder)
	defer wgpu.CommandBufferRelease(commands)
	wgpu.QueueSubmit(r.queue, {commands})

	append(&r.pictures, wgpu.TextureCreateView(texture))
	return Texture_Id(len(Asset) + len(r.pictures) - 1)
}
