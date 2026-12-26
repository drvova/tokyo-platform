package render

import "base:runtime"
import "core:math/linalg"
import "vendor:wgpu"

// The player's avatar. The page reads the VRM file and moves its bones; the face is
// morphed here, and the rest happens in avatar.wgsl.
@(private)
Avatar :: struct {
	pose:                                                 Avatar_Pose,
	shapes:                                               [dynamic]Avatar_Shape,
	toons:                                                [dynamic]Toon_Bindings,
	parts:                                                [dynamic]Avatar_Part, // In drawing order.
	joints:                                               wgpu.Buffer, // Nil without an avatar.
	joint_count:                                          int,
	joint_bindings:                                       wgpu.BindGroup,
	shadow:                                               wgpu.TextureView,
	frame_layout, joint_layout, toon_layout, cast_layout: wgpu.BindGroupLayout,
	frame_bindings:                                       [Era]wgpu.BindGroup,
	cast_bindings:                                        wgpu.BindGroup,
	casters:                                              [2]wgpu.RenderPipeline, // By whether they have two sides.
	pipelines:                                            map[Avatar_Layer]wgpu.RenderPipeline, // Filled as avatars need them.
}

// How much of the avatar there is in a view.
@(private)
Presence :: enum {
	Absent,
	Unseen, // Only its shadow.
	Seen,
}

// How the avatar moved since the last frame. Matches `poseAvatar` in src/renderAvatar.ts.
@(private)
Avatar_Pose :: struct {
	player:      [3]f32, // On the ground.
	opacity:     f32,
	eyes:        [3]f32, // Between them.
	_:           f32,
	neck:        [3]f32, // At the throat.
	_:           f32,
	head:        [3]f32, // Its middle.
	_:           f32,
	head_motion: matrix[4, 4]f32, // From where the head is to where it was.
}
#assert(size_of(Avatar_Pose) == 128)

// The end of `Frame`.
@(private)
Avatar_Frame :: struct {
	avatar_projection: matrix[4, 4]f32,
	eyes:              [3]f32,
	avatar_fill:       f32,
	neck:              [3]f32,
	_:                 f32,
	avatar_key:        [3]f32,
	_:                 f32,
}

@(private)
FAR_BELOW :: [3]f32{0, -100, 0}
@(private)
NO_AVATAR :: Avatar_Frame{eyes = FAR_BELOW, neck = FAR_BELOW}

// Several parts can share a shape.
@(private)
Avatar_Shape :: struct {
	points:  []Avatar_Point, // At rest.
	morphs:  [dynamic][]Avatar_Offset,
	weights: [dynamic]f32, // That `surface` was last morphed by.
	surface: wgpu.Buffer, // Of `Avatar_Point`.
	skin:    wgpu.Buffer, // Of `Avatar_Skin`.
}

@(private)
Avatar_Point :: struct {
	position, normal: [3]f32,
}

@(private)
Avatar_Skin :: struct {
	uv:      [2]f32,
	joints:  [4]u16,
	weights: [4]f32,
}
#assert(size_of(Avatar_Skin) == 32)

// What a morph adds to one vertex. The vertices it leaves alone are left out.
@(private)
Avatar_Offset :: struct {
	vertex:      u32,
	using point: Avatar_Point,
}

// Matches `Toon` in avatar.wgsl and `toonNumbers` in src/renderAvatar.ts.
@(private)
Toon :: struct {
	color:                [3]f32,
	opacity:              f32,
	shade_color:          [3]f32,
	toony:                f32,
	glow:                 [3]f32,
	shift:                f32,
	matcap:               [3]f32,
	shift_strength:       f32,
	rim:                  [3]f32,
	rim_lift:             f32,
	outline_color:        [3]f32,
	outline_width:        f32,
	normal_strength:      [2]f32,
	rim_power:            f32,
	rim_lit:              f32,
	scroll:               [2]f32,
	turn:                 f32,
	outline_lit:          f32,
	cutoff:               f32,
	is_outline_on_screen: b32,
	_:                    [2]f32,
	uvs:                  [9][3][4]f32, // By map, then column. The last row is unused.
}
#assert(size_of(Toon) == 576)

@(private)
Toon_Bindings :: struct {
	uniform:  wgpu.Buffer,
	bindings: wgpu.BindGroup,
}

@(private)
Veil :: enum i32 {
	None,
	Sheer, // Blends over what is behind it.
	Dense, // Also hides what is drawn behind it later.
}

@(private)
Avatar_Layer :: struct {
	veil:       Veil,
	cull:       wgpu.CullMode,
	is_outline: bool,
}

@(private)
Avatar_Part :: struct {
	shape, toon: int,
	indices:     wgpu.Buffer,
	count:       u32,
	is_veil:     bool,
	casts:       bool,
	two_sided:   bool,
	// The back, the front and the outline, as far as it has them.
	layers:      [dynamic; 3]wgpu.RenderPipeline,
}

// The avatar has its own exposure: these stand in for the sun's color in each year.
@(private, rodata)
avatar_keys := [Era]u32 {
	.Present = 0xffd6af,
	.Future  = 0xfff9ea,
}
@(private)
KEY_STRENGTH  :: 1.45
@(private)
FILL_STRENGTH :: 1.15

// The shadow map covers a box around the avatar, long enough for the low sun of 2026
// to reach the ground behind it.
@(private)
AVATAR_SHADOW_SIZE :: wgpu.Extent3D{512, 512, 1}
@(private)
AVATAR_SHADOW_HALF_WIDTH :: 1.25
@(private)
AVATAR_SHADOW_DISTANCE :: 3
@(private)
AVATAR_SHADOW_NEAR, AVATAR_SHADOW_FAR :: .1, 14
@(private)
AVATAR_MIDDLE :: [3]f32{0, .85, 0}

@(private)
AVATAR_SHADER :: STATION_SHADER + #load("avatar.wgsl", string)

@(private)
avatar_init :: proc(a: ^Avatar) {
	a.pose = {eyes = FAR_BELOW, neck = FAR_BELOW, head = FAR_BELOW, head_motion = 1}
	a.shadow = wgpu.TextureCreateView(create_texture(DEPTH_FORMAT, AVATAR_SHADOW_SIZE, usage = {.RenderAttachment, .TextureBinding}))
	a.frame_layout = bind_group_layout({
		uniform_entry(0),
		uniform_entry(1),
		depth_texture_entry(2),
		shadow_sampler_entry(3),
		depth_texture_entry(4),
	})
	a.cast_layout = bind_group_layout({uniform_entry(0)})
	a.joint_layout = bind_group_layout({{visibility = {.Vertex}, buffer = {type = .ReadOnlyStorage}}})
	entries: [11]wgpu.BindGroupLayoutEntry
	entries[0] = uniform_entry(0)
	for i in u32(1) ..= 9 {
		entries[i] = texture_entry(i, ._2D)
	}
	entries[10] = sampler_entry(10)
	// The outline's width is read for each vertex, and so is where its map has moved.
	for i in ([?]int{8, 9, 10}) {
		entries[i].visibility = {.Vertex, .Fragment}
	}
	a.toon_layout = bind_group_layout(entries[:])
	for &caster, two_sided in a.casters {
		caster = create_caster(a, two_sided == 1)
	}
}

// Everything that belongs to the station is bound along with it.
@(private)
avatar_bind :: proc(a: ^Avatar, comparison: wgpu.Sampler) {
	frame := wgpu.BindGroupEntry{buffer = r.frame, size = size_of(Frame)}
	for &bindings, era in a.frame_bindings {
		bindings = bind_group(a.frame_layout, {
			frame,
			{buffer = r.suns[era], size = size_of(matrix[4, 4]f32)},
			{textureView = r.shadows.views[era]},
			{sampler = comparison},
			{textureView = a.shadow},
		})
	}
	a.cast_bindings = bind_group(a.cast_layout, {frame})
}

@(private, rodata)
avatar_point_attributes := [?]wgpu.VertexAttribute {
	{format = .Float32x3, offset = u64(offset_of(Avatar_Point, position)), shaderLocation = 0},
	{format = .Float32x3, offset = u64(offset_of(Avatar_Point, normal)), shaderLocation = 1},
}
@(private, rodata)
avatar_skin_attributes := [?]wgpu.VertexAttribute {
	{format = .Float32x2, offset = u64(offset_of(Avatar_Skin, uv)), shaderLocation = 2},
	{format = .Uint16x4, offset = u64(offset_of(Avatar_Skin, joints)), shaderLocation = 3},
	{format = .Float32x4, offset = u64(offset_of(Avatar_Skin, weights)), shaderLocation = 4},
}

@(private, require_results)
avatar_buffers :: proc() -> [2]wgpu.VertexBufferLayout {
	return {
		{
			stepMode       = .Vertex,
			arrayStride    = size_of(Avatar_Point),
			attributeCount = len(avatar_point_attributes),
			attributes     = raw_data(&avatar_point_attributes),
		},
		{
			stepMode       = .Vertex,
			arrayStride    = size_of(Avatar_Skin),
			attributeCount = len(avatar_skin_attributes),
			attributes     = raw_data(&avatar_skin_attributes),
		},
	}
}

@(private, require_results)
create_caster :: proc(a: ^Avatar, two_sided: bool) -> wgpu.RenderPipeline {
	module := shader_module(AVATAR_SHADER)
	defer wgpu.ShaderModuleRelease(module)
	layout := pipeline_layout({a.cast_layout, a.joint_layout, a.toon_layout})
	defer wgpu.PipelineLayoutRelease(layout)
	buffers := avatar_buffers()
	return wgpu.DeviceCreateRenderPipeline(r.device, &{
		layout = layout,
		vertex = {module = module, entryPoint = "silhouette", bufferCount = len(buffers), buffers = raw_data(&buffers)},
		// Back faces cast, as in `shadows_init`.
		primitive = {topology = .TriangleList, frontFace = .CCW, cullMode = .None if two_sided else .Front},
		depthStencil = &{format = DEPTH_FORMAT, depthWriteEnabled = .True, depthCompare = .GreaterEqual},
		multisample = {count = 1, mask = max(u32)},
		fragment = &{module = module, entryPoint = "silhouette_mask"},
	})
}

@(private, require_results)
avatar_layer :: proc(a: ^Avatar, layer: Avatar_Layer) -> wgpu.RenderPipeline {
	if pipeline, ok := a.pipelines[layer]; ok {
		return pipeline
	}
	buffers := avatar_buffers()
	pipeline := create_pipeline(
		AVATAR_SHADER,
		{a.frame_layout, a.joint_layout, a.toon_layout},
		buffers[:],
		SCENE_FORMAT,
		true,
		"outline" if layer.is_outline else "surface",
		cull = layer.cull,
		blend = .None if layer.veil == .None else .Over,
		vertex = "shell" if layer.is_outline else "skin",
		dense = layer.veil == .Dense,
	)
	a.pipelines[layer] = pipeline
	return pipeline
}

// Make way for an avatar with this many joints. Its shapes, materials and parts
// follow, and it appears with its first pose.
@(export)
render_avatar :: proc "c" (joints: i32) {
	context = runtime.default_context()
	a := &r.avatar
	release :: proc(buffer: wgpu.Buffer) {
		wgpu.BufferDestroy(buffer)
		wgpu.BufferRelease(buffer)
	}
	for shape in a.shapes {
		release(shape.surface)
		release(shape.skin)
		for morph in shape.morphs {
			delete(morph)
		}
		delete(shape.morphs)
		delete(shape.weights)
		delete(shape.points)
	}
	for toon in a.toons {
		wgpu.BindGroupRelease(toon.bindings)
		release(toon.uniform)
	}
	for part in a.parts {
		release(part.indices)
	}
	if a.joints != nil {
		wgpu.BindGroupRelease(a.joint_bindings)
		release(a.joints)
	}
	clear(&a.shapes)
	clear(&a.toons)
	clear(&a.parts)
	a.pose.opacity = 0
	a.joint_count = int(joints)
	size := u64(joints) * size_of(matrix[4, 4]f32)
	a.joints = wgpu.DeviceCreateBuffer(r.device, &{usage = {.Storage, .CopyDst}, size = size})
	a.joint_bindings = bind_group(a.joint_layout, {{buffer = a.joints, size = size}})
}

// Add a shape. Like everything handed over here, the arrays come from `render_alloc`
// and are Odin's from then on.
@(export)
render_avatar_shape :: proc "c" (points: [^]Avatar_Point, skin: [^]Avatar_Skin, vertices: i32) {
	context = runtime.default_context()
	append(&r.avatar.shapes, Avatar_Shape{
		points  = points[:vertices],
		surface = wgpu.DeviceCreateBufferWithData(r.device, &{usage = {.Vertex, .CopyDst}}, points[:vertices]),
		skin    = upload_buffer({.Vertex}, skin[:vertices]),
	})
}

// Add a morph to the latest shape.
@(export)
render_avatar_morph :: proc "c" (offsets: [^]Avatar_Offset, count: i32) {
	context = runtime.default_context()
	shape := &r.avatar.shapes[len(r.avatar.shapes) - 1]
	append(&shape.morphs, offsets[:count])
	append(&shape.weights, 0)
}

// Add a material. Its numbers come with each pose.
@(export)
render_avatar_toon :: proc "c" (maps: ^[9]Texture_Id, wrap: wgpu.AddressMode) {
	context = runtime.default_context()
	defer free(maps)
	toon := Toon_Bindings{
		uniform = wgpu.DeviceCreateBuffer(r.device, &{usage = {.Uniform, .CopyDst}, size = size_of(Toon)}),
	}
	sampler := surface_sampler(wrap, 1)
	defer wgpu.SamplerRelease(sampler)
	entries: [11]wgpu.BindGroupEntry
	entries[0] = {buffer = toon.uniform, size = size_of(Toon)}
	for id, i in maps {
		entries[i + 1] = {textureView = texture_view(id)}
	}
	entries[10] = {sampler = sampler}
	toon.bindings = bind_group(r.avatar.toon_layout, entries[:])
	append(&r.avatar.toons, toon)
}

// Add a part, on top of the ones before it. `shape` and `toon` count from zero.
@(export)
render_avatar_part :: proc "c" (
	shape, toon: i32,
	indices: [^]u32, count: i32,
	veil: Veil,
	two_sided, outlined, casts: b32,
) {
	context = runtime.default_context()
	a := &r.avatar
	part := Avatar_Part{
		shape     = int(shape),
		toon      = int(toon),
		indices   = upload_buffer({.Index}, indices[:count]),
		count     = u32(count),
		is_veil   = veil != .None,
		casts     = bool(casts),
		two_sided = bool(two_sided),
	}
	if veil == .None {
		append(&part.layers, avatar_layer(a, {cull = .None if two_sided else .Back}))
	} else {
		if two_sided {
			append(&part.layers, avatar_layer(a, {veil = veil, cull = .Front}))
		}
		append(&part.layers, avatar_layer(a, {veil = veil, cull = .Back}))
	}
	if outlined {
		append(&part.layers, avatar_layer(a, {veil = veil, cull = .Front, is_outline = true}))
	}
	append(&a.parts, part)
}

// Move the avatar for the next frame. `weights` holds one for each morph of each
// shape, and `toons` every material in turn.
@(export)
render_avatar_pose :: proc "c" (pose: ^Avatar_Pose, joints: [^]matrix[4, 4]f32, weights: [^]f32, toons: [^]Toon) {
	context = runtime.default_context()
	a := &r.avatar
	defer free(pose)
	defer free(joints)
	defer free(weights)
	defer free(toons)
	a.pose = pose^
	wgpu.QueueWriteBuffer(r.queue, a.joints, 0, joints, uint(a.joint_count * size_of(joints[0])))
	for toon, i in a.toons {
		wgpu.QueueWriteBuffer(r.queue, toon.uniform, 0, &toons[i], size_of(Toon))
	}
	first := 0
	for &shape in a.shapes {
		count := len(shape.weights)
		avatar_morph(&shape, weights[first:][:count])
		first += count
	}
}

@(private)
avatar_morph :: proc(shape: ^Avatar_Shape, weights: []f32) {
	is_same := true
	for weight, i in weights {
		is_same &&= weight == shape.weights[i]
	}
	if is_same {
		return
	}
	copy(shape.weights[:], weights)
	points := make([]Avatar_Point, len(shape.points))
	defer delete(points)
	copy(points, shape.points)
	for weight, i in weights {
		if weight == 0 {
			continue
		}
		for offset in shape.morphs[i] {
			point := &points[offset.vertex]
			point.position += offset.position * weight
			point.normal += offset.normal * weight
		}
	}
	wgpu.QueueWriteBuffer(r.queue, shape.surface, 0, raw_data(points), uint(len(points) * size_of(Avatar_Point)))
}

// It still casts its shadow while it cannot be seen.
@(private, require_results)
avatar_presence :: proc(a: Avatar) -> Presence {
	if a.joints == nil {
		return .Absent
	}
	return .Seen if a.pose.opacity > 0 else .Unseen
}

@(private, require_results)
avatar_frame :: proc(a: Avatar, era: Era, age: f32) -> Avatar_Frame {
	middle := a.pose.player + AVATAR_MIDDLE
	sun := middle + linalg.normalize(daylights[era].direction) * AVATAR_SHADOW_DISTANCE
	projection := parallel_projection(
		AVATAR_SHADOW_HALF_WIDTH, -AVATAR_SHADOW_HALF_WIDTH, AVATAR_SHADOW_HALF_WIDTH,
		AVATAR_SHADOW_NEAR, AVATAR_SHADOW_FAR,
	)
	night := r.eclipse.night
	key := KEY_STRENGTH * (1 - .92 * night if era == .Present else 1)
	return {
		avatar_projection = TO_TEXTURE * projection * linalg.matrix4_look_at_f32(sun, middle, {0, 1, 0}),
		eyes              = a.pose.eyes,
		neck              = a.pose.neck,
		avatar_fill       = FILL_STRENGTH * (1 - .73 * night * (1 - age)),
		avatar_key        = linear_color(avatar_keys[era]) * key,
	}
}

// Record the avatar's shadow map. `draw_scene` writes the uniforms it needs, so it
// must follow with the same encoder.
@(private)
avatar_cast :: proc(a: ^Avatar, encoder: wgpu.CommandEncoder) {
	pass := wgpu.CommandEncoderBeginRenderPass(encoder, &{
		depthStencilAttachment = &{
			view            = a.shadow,
			depthLoadOp     = .Clear,
			depthStoreOp    = .Store,
			depthClearValue = 0,
		},
	})
	defer wgpu.RenderPassEncoderRelease(pass)
	wgpu.RenderPassEncoderSetBindGroup(pass, 0, a.cast_bindings)
	wgpu.RenderPassEncoderSetBindGroup(pass, 1, a.joint_bindings)
	for part in a.parts {
		if part.casts {
			part_draw(a, part, pass, {a.casters[int(part.two_sided)]})
		}
	}
	wgpu.RenderPassEncoderEnd(pass)
}

// Draw the parts that hide what is behind them, or else the veils.
@(private)
avatar_draw :: proc(a: ^Avatar, pass: wgpu.RenderPassEncoder, era: Era, veils: bool) {
	wgpu.RenderPassEncoderSetBindGroup(pass, 0, a.frame_bindings[era])
	wgpu.RenderPassEncoderSetBindGroup(pass, 1, a.joint_bindings)
	for &part in a.parts {
		if part.is_veil == veils {
			part_draw(a, part, pass, part.layers[:])
		}
	}
}

// Draw the avatar into a scene that is finished but for it.
@(private)
avatar_draw_over :: proc(a: ^Avatar, encoder: wgpu.CommandEncoder, color, depth: wgpu.TextureView, era: Era) {
	pass := wgpu.CommandEncoderBeginRenderPass(encoder, &{
		colorAttachmentCount = 1,
		colorAttachments = &wgpu.RenderPassColorAttachment{
			view       = color,
			depthSlice = wgpu.DEPTH_SLICE_UNDEFINED,
			loadOp     = .Load,
			storeOp    = .Store,
		},
		depthStencilAttachment = &{view = depth, depthLoadOp = .Load, depthStoreOp = .Store},
	})
	defer wgpu.RenderPassEncoderRelease(pass)
	avatar_draw(a, pass, era, false)
	avatar_draw(a, pass, era, true)
	wgpu.RenderPassEncoderEnd(pass)
}

@(private)
part_draw :: proc(a: ^Avatar, part: Avatar_Part, pass: wgpu.RenderPassEncoder, layers: []wgpu.RenderPipeline) {
	shape := a.shapes[part.shape]
	wgpu.RenderPassEncoderSetBindGroup(pass, 2, a.toons[part.toon].bindings)
	wgpu.RenderPassEncoderSetVertexBuffer(pass, 0, shape.surface, 0, wgpu.BufferGetSize(shape.surface))
	wgpu.RenderPassEncoderSetVertexBuffer(pass, 1, shape.skin, 0, wgpu.BufferGetSize(shape.skin))
	wgpu.RenderPassEncoderSetIndexBuffer(pass, part.indices, .Uint32, 0, wgpu.BufferGetSize(part.indices))
	for layer in layers {
		wgpu.RenderPassEncoderSetPipeline(pass, layer)
		wgpu.RenderPassEncoderDrawIndexed(pass, part.count, 1, 0, 0, 0)
	}
}
