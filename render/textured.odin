package render

import "../web"
import "core:slice"
import "cull"
import "vendor:wgpu"

@(private)
Textured :: struct {
	layout:      wgpu.BindGroupLayout,
	pipelines:   [Variant]wgpu.RenderPipeline,
	white:       wgpu.TextureView,
	opaque:      [dynamic]Textured_Mesh,
	transparent: [dynamic]Textured_Mesh,
}

@(private)
Variant :: enum i32 {
	Solid,
	Decal, // Lies on another surface and wins against it.
	Cut_Out,
	Leaves,
	Steel,
	Rooms, // See rooms.slang.
	Glass,
	Two_Sided_Glass,
}

// The train's stand relative to its
// nose, and everything else's in world space.
@(private)
Textured_Vertex :: struct {
	position: [3]f32,
	normal:   [4]i16, // Signed normalized. The last is unused.
	uv:       [2]f32,
	glow:     f32, // Times the glow map. For `Rooms`, the number of the room.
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
	wear:             Wear,
	packed_metalness: f32,
	scan:             u32,
	depth:            f32,
	slides:           f32,
	cells:            [2]f32,
}

// What 2126 has done to a surface. Matches the constants in ruin.wgsl.
@(private)
Wear :: enum u32 {
	None, // Alive, or still in 2026.
	Ruined,
	Ruined_Enamel,
	Ruined_Plaster,
}

// An `Asset`, or a picture from `create_picture`. Negative for none.
@(private)
Texture_Id :: distinct i32

@(private)
Textured_Material :: struct {
	using finish:                 Textured_Finish,
	color, normal, rough, glow:   Texture_Id,
	variant:                      Variant,
	repeats:                      bool,
	anisotropy:                   i32,
}

@(private)
Textured_Mesh :: struct {
	vertices, indices: wgpu.Buffer,
	chunks:            []cull.Chunk,
	bindings:          wgpu.BindGroup,
	variant:           Variant,
	body:              Body,
	depth:             f32, // Towards the viewer from the origin, set by `sort_transparent`.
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
		texture_entry(6, ._2DArray),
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
		case .Steel:   fragment = "steel"
		case .Rooms:   fragment = "rooms"
		case .Glass, .Two_Sided_Glass: fragment = "glass"
		}
		pipeline = create_pipeline(
			STATION_SHADER + RUIN_SHADER + #load("generated/relief.wgsl", string) + #load("scans.wgsl", string) + #load("leaves.wgsl", string) + #load("generated/foliage.wgsl", string) + #load("generated/material.wgsl", string) + #load("textured.wgsl", string),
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
			vertex = "rustling" if variant == .Leaves else "vertex",
			blend = .Over if variant == .Glass || variant == .Two_Sided_Glass else .None,
		)
	}
	white := create_texture(.RGBA8Unorm, {1, 1, 1})
	write_texture(white, 0, {255, 255, 255, 255}, 4, 1, {1, 1, 1})
	t.white = wgpu.TextureCreateView(white)
}

@(private)
textured_draw :: proc(t: ^Textured, meshes: []Textured_Mesh, pass: wgpu.RenderPassEncoder, views: Views) {
	for mesh in meshes {
		view := views[mesh.body].? or_continue
		if !cull.sees_any(view, mesh.chunks) {
			continue
		}
		wgpu.RenderPassEncoderSetBindGroup(pass, 0, r.frame_bindings[mesh.body])
		wgpu.RenderPassEncoderSetPipeline(pass, t.pipelines[mesh.variant])
		wgpu.RenderPassEncoderSetBindGroup(pass, 1, mesh.bindings)
		wgpu.RenderPassEncoderSetVertexBuffer(pass, 0, mesh.vertices, 0, wgpu.BufferGetSize(mesh.vertices))
		wgpu.RenderPassEncoderSetIndexBuffer(pass, mesh.indices, .Uint32, 0, wgpu.BufferGetSize(mesh.indices))
		draw_chunks(pass, view, mesh.chunks)
	}
}

// Glass blends over what is behind it, so the farthest is drawn first. Returns how
// many meshes are farther than the middle of the platform, at the origin.
@(private, require_results)
sort_transparent :: proc(t: ^Textured, view: matrix[4, 4]f32, train: [3]f32) -> (farther: int) {
	for &mesh in t.transparent {
		center := (mesh.chunks[0].low + mesh.chunks[0].high) / 2 + (train if mesh.body == .Train else 0)
		mesh.depth = view[2, 0] * center.x + view[2, 1] * center.y + view[2, 2] * center.z
		farther += int(mesh.depth < 0)
	}
	slice.stable_sort_by(t.transparent[:], proc(a, b: Textured_Mesh) -> bool {
		return a.depth < b.depth
	})
	return
}

// Add a textured mesh to every later frame with `body` in it. Takes ownership of the
// arrays.
@(private)
textured_add :: proc(t: ^Textured, vertices: []Textured_Vertex, indices: []u32, material: Textured_Material, body: Body) {
	chunks: []cull.Chunk
	switch material.variant {
	case .Glass, .Two_Sided_Glass:
		chunks = cull.whole(vertices, indices, 0)
	case .Solid, .Decal, .Cut_Out, .Leaves, .Steel, .Rooms:
		chunks = cull.chop(
			vertices, indices, 0,
			can_turn_away = material.variant != .Leaves && body != .Train,
		)
	}
	if (material.variant == .Solid || material.variant == .Rooms) && body != .Train {
		occluders_add(&r.occluders, body, vertices, indices)
	}
	finish := wgpu.DeviceCreateBufferWithData(r.device, &{usage = {.Uniform}}, material.finish)
	mesh := Textured_Mesh{
		vertices = upload_buffer({.Vertex}, vertices),
		indices  = upload_buffer({.Index}, indices),
		chunks   = chunks,
		bindings = bind_group(t.layout, {
			{buffer = finish, size = size_of(Textured_Finish)},
			{textureView = texture_view(material.color)},
			{textureView = texture_view(material.normal)},
			{textureView = texture_view(material.rough)},
			{textureView = texture_view(material.glow)},
			{sampler = surface_sampler(.Repeat if material.repeats else .ClampToEdge, u16(material.anisotropy))},
			{textureView = r.textures[.Scans]},
		}),
		variant  = material.variant,
		body     = body,
	}
	switch material.variant {
	case .Solid, .Decal, .Cut_Out, .Leaves, .Steel, .Rooms: append(&t.opaque, mesh)
	case .Glass, .Two_Sided_Glass:                          append(&t.transparent, mesh)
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
	return r.pictures[int(id) - len(Asset)].view
}

// Where V starts on a picture.
@(private)
Origin :: enum {
	Top,
	Bottom,
}

// Copy a canvas or an ImageBitmap of the browser. The pixels never pass through here.
@(private, require_results)
create_picture :: proc(source: web.Value, origin: Origin, width, height: u32, srgb, mipmapped: bool) -> Texture_Id {
	format := wgpu.TextureFormat.RGBA8UnormSrgb if srgb else .RGBA8Unorm
	levels := full_levels(width, height) if mipmapped else 1
	texture := create_texture(format, {width, height, 1}, levels, usage = {.TextureBinding, .CopyDst, .RenderAttachment})
	copy_image(texture, source, origin, width, height)
	if mipmapped {
		fill_mipmaps(texture, format, levels)
	}
	append(&r.pictures, Image{texture, wgpu.TextureCreateView(texture)})
	return Texture_Id(len(Asset) + len(r.pictures) - 1)
}

// WebGPU has no such thing outside of browsers, so vendor:wgpu lacks it.
@(private="file")
copy_image :: proc(texture: wgpu.Texture, image: web.Value, origin: Origin, width, height: u32) {
	source, target := web.construct("Object"), web.construct("Object")
	web.set(source, "source", image)
	web.set(source, "flipY", origin == .Bottom)
	web.set(target, "texture", web.ask(web.get(gpu(), "textures"), "get", f64(uintptr(texture))))
	web.call(browser_queue(), "copyExternalImageToTexture", source, target, web.list(f64(width), f64(height)))
}

// Free a picture that nothing draws anymore. Its number is not used again.
@(private)
picture_discard :: proc(picture: Texture_Id) {
	image := &r.pictures[int(picture) - len(Asset)]
	destroy_image(image^)
	image^ = {}
}

// The queue as the browser knows it.
@(private, require_results)
browser_queue :: proc() -> web.Value {
	return web.ask(web.get(gpu(), "queues"), "get", f64(uintptr(r.queue)))
}

// The JavaScript of vendor:wgpu, which knows the objects behind its handles.
// station/main.js puts it there.
@(private="file", require_results)
gpu :: proc() -> web.Value {
	return web.get(web.get(web.global, "odin"), "gpu")
}
