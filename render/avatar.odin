package render

import "../web"
import "core:math"
import "core:math/linalg"
import "core:slice"
import "vendor:wgpu"

import "puppet"
import "vrm"
import "vrm/reader"
import "webcam"

// The player's avatar. `puppet` moves it, `vrm` works out the rest of the model, and
// the face is morphed here. Skinning and shading happen in avatar.wgsl.
@(private)
Avatar :: struct {
	webgl:                                                bool,
	pose:                                                 Avatar_Pose,
	using current:                                        Avatar_File,
	next:                                                 Avatar_File, // Until the browser has decoded its pictures.
	opened:                                               int, // Files so far. An older one is not shown.
	puppet:                                               puppet.Puppet,
	pictures:                                             []Texture_Id,
	surfaces:                                             []Avatar_Surface, // By shape.
	toons:                                                []Toon_Bindings, // By material.
	parts:                                                []Avatar_Part, // In drawing order.
	sleeves:                                              [vrm.Side]Sleeve,
	joints:                                               wgpu.Buffer,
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

// The pictures of the model point into the file.
@(private)
Avatar_File :: struct {
	model: ^vrm.Model, // Nil without an avatar.
	bytes: []byte,
	done:  proc(problem: string),
	// Has no more than arms, and so no shadow.
	is_sleeves: bool,
	is_sample:  bool, // The full bundled AvatarSample_L.vrm.
}

// How the avatar moved since the last frame.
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
	grip, cap:   puppet.Grip, // Of the drink, and of the bottle whose cap the left hand has.
	joints:      []vrm.Joint, // As last written.
}

// One of the player's own arms, as they see it in first person.
@(private)
Sleeve :: struct {
	using now: puppet.Sleeve,
	joints:    wgpu.Buffer,
	bindings:  wgpu.BindGroup,
}

// The arms are drawn at half their distance and half their size, which looks the same but
// stays out of the walls that the player faces.
@(private)
SLEEVE_SIZE :: .5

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

@(private)
Avatar_Surface :: struct {
	weights:  []f64, // That `vertices` was last morphed by.
	vertices: wgpu.Buffer, // Of `vrm.Vertex`.
	skinning: wgpu.Buffer,
}

// Matches `Toon` in avatar.wgsl.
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
	uvs:                  [vrm.Map_Slot][3][4]f32, // By column. The last row is unused.
}
#assert(size_of(Toon) == 576)

@(private)
Toon_Bindings :: struct {
	uniform:  wgpu.Buffer,
	bindings: wgpu.BindGroup,
}

@(private)
Avatar_Layer :: struct {
	veil:       vrm.Veil,
	cull:       wgpu.CullMode,
	is_outline: bool,
}

@(private)
Avatar_Part :: struct {
	using part:  vrm.Part,
	whole:       Run,
	arms:        [vrm.Side]Run,
	is_veil:     bool,
	casts:       bool,
	two_sided:   bool,
	// The back, the front and the outline, as far as it has them.
	layers:      [dynamic; 3]wgpu.RenderPipeline,
}

// Some of the triangles of a part. Without a buffer if there are none.
@(private)
Run :: struct {
	buffer: wgpu.Buffer,
	count:  u32,
}

@(private)
AVATAR_HEIGHT    :: 1.69
@(private)
AVATAR_CLEARANCE :: .012

// For the console.
@(private, rodata)
avatar_errors := #partial [reader.Error]string {
	.Not_A_Binary_Gltf       = "Not a binary glTF file",
	.Damaged_Gltf            = "Damaged glTF, or one with parts in other files",
	.Damaged_Extension       = "Damaged VRM extension",
	.Unsupported_Compression = "Unsupported compression",
	.Unsupported_Material    = "Unsupported material",
	.Unsupported_Mesh        = "Unsupported mesh",
	.Missing_Vrm             = "Missing VRM extension",
	.Missing_Bones           = "Missing bones",
	.Invalid_Legs            = "Invalid leg bones",
	.Circular_Constraints    = "Constraints in a circle",
	.No_Height               = "Invalid avatar bounds",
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
AVATAR_SHADER :: STATION_SHADER + #load("generated/skinning.wgsl", string) + #load("avatar.wgsl", string)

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
		uniform_entry(5),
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
			{buffer = r.lamps, size = size_of([MOST_LAMPS]Lamp)},
		})
	}
	a.cast_bindings = bind_group(a.cast_layout, {frame})
}

@(private, rodata)
avatar_vertex_attributes := [?]wgpu.VertexAttribute {
	{format = .Float32x3, offset = u64(offset_of(vrm.Vertex, position)), shaderLocation = 0},
	{format = .Float32x3, offset = u64(offset_of(vrm.Vertex, normal)), shaderLocation = 1},
}
@(private, rodata)
avatar_skinning_attributes := [?]wgpu.VertexAttribute {
	{format = .Float32x2, offset = u64(offset_of(vrm.Skinning, uv)), shaderLocation = 2},
	{format = .Uint16x4, offset = u64(offset_of(vrm.Skinning, joints)), shaderLocation = 3},
	{format = .Float32x4, offset = u64(offset_of(vrm.Skinning, weights)), shaderLocation = 4},
}

@(private, require_results)
avatar_buffers :: proc() -> [2]wgpu.VertexBufferLayout {
	return {
		{
			stepMode       = .Vertex,
			arrayStride    = size_of(vrm.Vertex),
			attributeCount = len(avatar_vertex_attributes),
			attributes     = raw_data(&avatar_vertex_attributes),
		},
		{
			stepMode       = .Vertex,
			arrayStride    = size_of(vrm.Skinning),
			attributeCount = len(avatar_skinning_attributes),
			attributes     = raw_data(&avatar_skinning_attributes),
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

// Replace the avatar with the one in a VRM file, which is freed. `done` hears what is wrong
// with it, if anything, or nothing if another file came first. The new one appears with its
// first move. `is_sleeves` tells that there is nothing to it but its arms.
load_avatar :: proc(file: []byte, is_sleeves, is_sample: bool, done: proc(problem: string)) {
	next := &r.avatar.next
	avatar_close(next)
	r.avatar.opened += 1
	model, err := reader.read(file, AVATAR_HEIGHT, AVATAR_CLEARANCE)
	if err != .None {
		delete(file)
		done(avatar_errors[err])
		return
	}
	next^ = {model, file, done, is_sleeves, is_sample}

	options := web.construct("Object")
	web.set(options, "premultiplyAlpha", "none")
	web.set(options, "colorSpaceConversion", "none")
	images := web.list()
	for picture in model.pictures {
		encoded := web.construct("Blob", web.list(picture.data))
		web.call(images, "push", web.ask(web.global, "createImageBitmap", encoded, options))
	}
	web.then(web.ask(web.get(web.global, "Promise"), "all", images), rawptr(uintptr(r.avatar.opened)), proc(opened: rawptr, images: web.Value) {
		next := &r.avatar.next
		if r.avatar.opened == int(uintptr(opened)) {
			done := next.done
			avatar_show(images)
			done("")
		}
		for i in 0 ..< int(web.get_number(images, "length")) {
			web.call(web.at(images, i), "close")
		}
	}, proc(opened: rawptr, error: web.Value) {
		next := &r.avatar.next
		if r.avatar.opened == int(uintptr(opened)) {
			done := next.done
			avatar_close(next)
			done(web.text(error))
		}
	})
}

// Replace the avatar with the next one, whose pictures the browser has decoded.
@(private)
avatar_show :: proc(images: web.Value) {
	a := &r.avatar
	avatar_clear(a)
	a.current, a.next = a.next, {}
	m := a.model
	puppet.puppet_init(&a.puppet, m)
	a.pose.joints = make([]vrm.Joint, m.joint_count)
	if a.webgl {
		webgl_avatar(a, images)
		return
	}
	a.pictures = make([]Texture_Id, len(m.pictures))
	for &picture, i in a.pictures {
		image := web.at(images, i)
		width, height := u32(web.get_number(image, "width")), u32(web.get_number(image, "height"))
		picture = create_picture(image, .Top, width, height, m.pictures[i].srgb, m.pictures[i].mipmapped)
	}

	size := u64(m.joint_count) * size_of(vrm.Joint)
	a.joints = wgpu.DeviceCreateBuffer(r.device, &{usage = {.Storage, .CopyDst}, size = size})
	a.joint_bindings = bind_group(a.joint_layout, {{buffer = a.joints, size = size}})
	for &sleeve in a.sleeves {
		sleeve.joints = wgpu.DeviceCreateBuffer(r.device, &{usage = {.Storage, .CopyDst}, size = size})
		sleeve.bindings = bind_group(a.joint_layout, {{buffer = sleeve.joints, size = size}})
	}
	a.surfaces = make([]Avatar_Surface, len(m.shapes))
	for &surface, i in a.surfaces {
		shape := m.shapes[i]
		surface = {
			weights  = make([]f64, len(shape.morphs)),
			vertices = wgpu.DeviceCreateBufferWithData(r.device, &{usage = {.Vertex, .CopyDst}}, shape.vertices),
			skinning = wgpu.DeviceCreateBufferWithData(r.device, &{usage = {.Vertex}}, shape.skinning),
		}
	}
	a.toons = make([]Toon_Bindings, len(m.materials))
	for &toon, i in a.toons {
		toon = toon_bind(a, m.materials[i])
	}
	if a.is_sample {
		fit_shorts(&r.plumbing.fly, m)
	}
	a.parts = make([]Avatar_Part, len(m.parts))
	for &part, i in a.parts {
		part = avatar_part(a, m.parts[i])
	}
}

// Move the avatar for the next frame, if there is one. `is_cut` tells that it has jumped
// here. `blend` is how far it is into streaming, and `lens` where the camera is, which it
// looks at then. It follows `presenter`.
move_avatar :: proc(motion: puppet.Motion, opacity: f32, is_cut: bool, blend: f64, lens: [3]f64, presenter: ^webcam.Webcam) {
	a := &r.avatar
	if a.model == nil {
		return
	}
	a.puppet.is_cut ||= is_cut
	face, has_face := webcam.face(presenter)
	stream := puppet.Stream{
		blend = blend,
		lens  = lens,
		face  = &face if has_face else nil,
		body  = webcam.body(presenter),
		hands = webcam.hands(presenter),
	}
	view := puppet.advance(&a.puppet, a.model, motion, &stream if blend > 0 else nil)
	a.pose = {
		player      = linalg.array_cast(motion.position, f32),
		opacity     = opacity,
		eyes        = linalg.array_cast(view.eyes, f32),
		neck        = linalg.array_cast(view.neck, f32),
		head        = linalg.array_cast(view.head, f32),
		head_motion = vrm.Joint(view.head_motion),
		grip        = view.grip,
		cap         = view.cap,
		joints      = a.pose.joints,
	}
	for &sleeve, side in a.sleeves {
		sleeve.now = view.sleeves[side]
	}

	joints := a.pose.joints
	vrm.write_joints(a.model, joints)
	if !a.webgl {
		wgpu.QueueWriteBuffer(r.queue, a.joints, 0, raw_data(joints), uint(len(joints) * size_of(vrm.Joint)))
	}
	for toon, i in a.toons {
		numbers := toon_numbers(a.model.materials[i])
		wgpu.QueueWriteBuffer(r.queue, toon.uniform, 0, &numbers, size_of(Toon))
	}
	for &surface, i in a.surfaces {
		shape := a.model.shapes[i]
		avatar_morph(&surface, i, shape, a.model.weights[shape.weights])
	}
}

// Place the arms that the player sees for a camera with `view`.
@(private)
sleeves_move :: proc(a: ^Avatar, view: matrix[4, 4]f32) {
	if !sleeves_seen(a) {
		return
	}
	joints := make([]vrm.Joint, len(a.pose.joints), context.temp_allocator)
	for sleeve, side in a.sleeves {
		if !sleeve.is_shown {
			continue
		}
		place := sleeve_place(a, side, view)
		for &joint, i in joints {
			joint = place * a.pose.joints[i]
		}
		if r.plumbing.fly.visible {
			// Extend only the upper sleeve beyond the edge of a wide view.
			// The elbow is the pivot, so the cuff and grip stay in place.
			m := a.model
			arm := m.bone_nodes[vrm.sided(.Left_Upper_Arm, side)]
			elbow := m.bone_nodes[vrm.sided(.Left_Lower_Arm, side)]
			pivot := linalg.to_f32(vrm.position_of(m.worlds[elbow]) + sleeve.world_offset)
			axis := linalg.normalize(linalg.to_f32(vrm.position_of(m.worlds[arm]) - vrm.position_of(m.worlds[elbow])))
			along := [4]f32{expand_values(axis), 0}
			extend := vrm.Joint(1) + 4.0 * linalg.outer_product(along, along)
			stretch := linalg.matrix4_translate_f32(pivot) * extend * linalg.matrix4_translate_f32(-pivot)
			for skin in m.skins {
				for node, i in skin.nodes {
					if node >= arm && node < m.ends[arm] && !(node >= elbow && node < m.ends[elbow]) {
						joints[skin.first + i] = stretch * joints[skin.first + i]
					}
				}
			}
		}
		if a.webgl {
			web.call(web.get(web.global, "avatarGL"), "pose", f64(int(side) + 1), slice.reinterpret([]f32, joints))
			continue
		}
		wgpu.QueueWriteBuffer(r.queue, sleeve.joints, 0, raw_data(joints), uint(slice.size(joints)))
	}
}

// The avatar itself has to be out of sight.
@(private, require_results)
sleeves_seen :: proc(a: ^Avatar) -> bool {
	return a.model != nil && a.pose.opacity == 0 && (a.sleeves[.Left].is_shown || a.sleeves[.Right].is_shown)
}

// From where an arm is to where the player sees it.
@(private, require_results)
sleeve_place :: proc(a: ^Avatar, side: vrm.Side, view: matrix[4, 4]f32) -> matrix[4, 4]f32 {
	if r.plumbing.fly.visible {
		return linalg.matrix4_translate_f32(linalg.array_cast(a.sleeves[side].world_offset, f32))
	}
	return linalg.inverse(view) * linalg.matrix4_scale_f32(SLEEVE_SIZE) * vrm.Joint(a.sleeves[side].to_lens)
}

@(private)
avatar_close :: proc(file: ^Avatar_File) {
	if file.model != nil {
		vrm.destroy(file.model)
		delete(file.bytes)
		file^ = {}
	}
}

@(private)
avatar_clear :: proc(a: ^Avatar) {
	if a.model == nil {
		return
	}
	if a.webgl {
		for surface in a.surfaces {
			delete(surface.weights)
		}
		delete(a.surfaces)
		delete(a.pose.joints)
		a.sleeves, a.pose = {}, {}
		avatar_close(&a.current)
		return
	}
	release :: proc(buffer: wgpu.Buffer) {
		wgpu.BufferDestroy(buffer)
		wgpu.BufferRelease(buffer)
	}
	if fly := &r.plumbing.fly; fly.shorts != nil {
		release(fly.shorts)
		fly.shorts = nil
	}
	for surface in a.surfaces {
		release(surface.vertices)
		release(surface.skinning)
		delete(surface.weights)
	}
	for toon in a.toons {
		wgpu.BindGroupRelease(toon.bindings)
		release(toon.uniform)
	}
	for part in a.parts {
		release(part.whole.buffer)
		for arm in part.arms {
			if arm.buffer != nil {
				release(arm.buffer)
			}
		}
	}
	for sleeve in a.sleeves {
		wgpu.BindGroupRelease(sleeve.bindings)
		release(sleeve.joints)
	}
	a.sleeves = {}
	delete(a.pose.joints)
	for picture in a.pictures {
		picture_discard(picture)
	}
	wgpu.BindGroupRelease(a.joint_bindings)
	release(a.joints)
	delete(a.surfaces)
	delete(a.toons)
	delete(a.parts)
	delete(a.pictures)
	avatar_close(&a.current)
	a.pose.opacity, a.pose.joints = 0, nil
}

// The uniform is filled with each move.
@(private, require_results)
toon_bind :: proc(a: ^Avatar, material: vrm.Material) -> (toon: Toon_Bindings) {
	toon.uniform = wgpu.DeviceCreateBuffer(r.device, &{usage = {.Uniform, .CopyDst}, size = size_of(Toon)})
	modes := [vrm.Wrap]wgpu.AddressMode{.Repeat = .Repeat, .Mirror = .MirrorRepeat, .Clamp = .ClampToEdge}
	sampler := surface_sampler(modes[material.wrap], 1)
	defer wgpu.SamplerRelease(sampler)
	entries: [11]wgpu.BindGroupEntry
	entries[0] = {buffer = toon.uniform, size = size_of(Toon)}
	for picture, slot in material.maps {
		entries[int(slot) + 1] = {textureView = texture_view(-1 if picture == vrm.NONE else a.pictures[picture])}
	}
	if material.is_unlit {
		// All of its color is glow.
		entries[int(vrm.Map_Slot.Glow) + 1] = entries[int(vrm.Map_Slot.Color) + 1]
	}
	entries[10] = {sampler = sampler}
	toon.bindings = bind_group(a.toon_layout, entries[:])
	return
}

@(private, require_results)
toon_numbers :: proc(m: vrm.Material) -> (toon: Toon) {
	color :: proc(m: vrm.Material, tint: vrm.Tint) -> [3]f32 {
		return linalg.array_cast(m.now.tints[tint], f32)
	}
	has :: proc(m: vrm.Material, slot: vrm.Map_Slot) -> bool {
		return m.maps[slot] != vrm.NONE
	}
	toon.opacity = 1 if m.veil == .None else f32(m.now.opacity)
	toon.cutoff = f32(m.cutoff)
	for placing, slot in m.now.placings {
		// Turned around the corner of the image, and then moved.
		s, c := math.sincos(placing.rotation)
		toon.uvs[slot] = {
			{f32(placing.scale.x * c), f32(-placing.scale.y * s), 0, 0},
			{f32(placing.scale.x * s), f32(placing.scale.y * c), 0, 0},
			{f32(placing.offset.x), f32(placing.offset.y), 1, 0},
		}
	}
	if m.is_unlit {
		toon.glow = color(m, .Color)
		toon.uvs[.Glow] = toon.uvs[.Color]
		return
	}
	toon.color = color(m, .Color)
	toon.shade_color = color(m, .Shade)
	toon.toony = f32(m.toony)
	toon.glow = color(m, .Glow) * f32(m.glow_strength)
	toon.shift = f32(m.shift)
	if has(m, .Matcap) {
		toon.matcap = color(m, .Matcap)
	}
	if has(m, .Shift) {
		toon.shift_strength = f32(m.shift_strength)
	}
	toon.rim = color(m, .Rim)
	toon.rim_lift = f32(m.rim_lift)
	toon.outline_color = color(m, .Outline)
	toon.outline_width = f32(m.outline_width)
	if has(m, .Normal) {
		// The tangents that the shader derives point the other way along V.
		toon.normal_strength = f32(m.normal_strength) * [2]f32{1, -1}
	}
	toon.rim_power = f32(m.rim_power)
	toon.rim_lit = f32(m.rim_lit)
	toon.scroll = linalg.array_cast(m.scroll, f32)
	toon.turn = f32(m.turn)
	toon.outline_lit = f32(m.outline_lit)
	toon.is_outline_on_screen = m.outline == .Screen
	return
}

@(private, require_results)
avatar_part :: proc(a: ^Avatar, source: vrm.Part) -> Avatar_Part {
	material := a.model.materials[source.material]
	veil, two_sided := material.veil, material.is_two_sided
	part := Avatar_Part{
		part      = source,
		whole     = run_of(source.indices),
		is_veil   = veil != .None,
		casts     = veil != .Sheer || material.cutoff > 0,
		two_sided = two_sided,
	}
	for &arm, side in part.arms {
		arm = run_of(arm_triangles(a.model, source, side))
	}
	if veil == .None {
		append(&part.layers, avatar_layer(a, {cull = .None if two_sided else .Back}))
	} else {
		if two_sided {
			append(&part.layers, avatar_layer(a, {veil = veil, cull = .Front}))
		}
		append(&part.layers, avatar_layer(a, {veil = veil, cull = .Back}))
	}
	if material.outline != .None {
		append(&part.layers, avatar_layer(a, {veil = veil, cull = .Front, is_outline = true}))
	}
	return part
}

@(private, require_results)
run_of :: proc(indices: []u32) -> Run {
	if len(indices) == 0 {
		return {}
	}
	return {wgpu.DeviceCreateBufferWithData(r.device, &{usage = {.Index}}, indices), u32(len(indices))}
}

// The triangles that only the arm on `side` moves. In the temporary allocator.
@(private, require_results)
arm_triangles :: proc(m: ^vrm.Model, part: vrm.Part, side: vrm.Side) -> []u32 {
	arm := m.bone_nodes[vrm.sided(.Left_Upper_Arm, side)]
	in_arm := make([]bool, m.joint_count, context.temp_allocator)
	for skin in m.skins {
		for node, i in skin.nodes {
			in_arm[skin.first + i] = node >= arm && node < m.ends[arm]
		}
	}
	skinning := m.shapes[part.shape].skinning
	triangles := make([dynamic]u32, context.temp_allocator)
	search: for first := 0; first + 3 <= len(part.indices); first += 3 {
		corners := part.indices[first:][:3]
		for corner in corners {
			for joint, i in skinning[corner].joints {
				if skinning[corner].weights[i] > .001 && !in_arm[joint] {
					continue search
				}
			}
		}
		append(&triangles, ..corners)
	}
	return triangles[:]
}

@(private)
avatar_morph :: proc(surface: ^Avatar_Surface, index: int, shape: vrm.Shape, weights: []f64) {
	if slice.equal(surface.weights, weights) {
		return
	}
	copy(surface.weights, weights)
	vertices := slice.clone(shape.vertices, context.temp_allocator)
	for weight, i in weights {
		if weight == 0 {
			continue
		}
		for offset in shape.morphs[i] {
			vertex := &vertices[offset.vertex]
			vertex.position += offset.position * f32(weight)
			vertex.normal += offset.normal * f32(weight)
		}
	}
	if r.avatar.webgl {
		web.call(web.get(web.global, "avatarGL"), "morph", f64(index), slice.reinterpret([]byte, vertices))
		return
	}
	wgpu.QueueWriteBuffer(r.queue, surface.vertices, 0, raw_data(vertices), uint(slice.size(vertices)))
}

// It still casts its shadow while it cannot be seen.
@(private, require_results)
avatar_presence :: proc(a: Avatar) -> Presence {
	if a.model == nil {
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
			part_draw(a, part, part.whole, pass, {a.casters[int(part.two_sided)]})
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
			part_draw(a, part, part.whole, pass, part.layers[:])
		}
	}
}

@(private)
sleeves_draw :: proc(a: ^Avatar, pass: wgpu.RenderPassEncoder, era: Era) {
	wgpu.RenderPassEncoderSetBindGroup(pass, 0, a.frame_bindings[era])
	for sleeve, side in a.sleeves {
		if !sleeve.is_shown {
			continue
		}
		wgpu.RenderPassEncoderSetBindGroup(pass, 1, sleeve.bindings)
		for &part in a.parts {
			if part.arms[side].count > 0 {
				part_draw(a, part, part.arms[side], pass, part.layers[:])
			}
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
part_draw :: proc(a: ^Avatar, part: Avatar_Part, run: Run, pass: wgpu.RenderPassEncoder, layers: []wgpu.RenderPipeline) {
	surface := a.surfaces[part.shape]
	wgpu.RenderPassEncoderSetBindGroup(pass, 2, a.toons[part.material].bindings)
	wgpu.RenderPassEncoderSetVertexBuffer(pass, 0, surface.vertices, 0, wgpu.BufferGetSize(surface.vertices))
	wgpu.RenderPassEncoderSetVertexBuffer(pass, 1, surface.skinning, 0, wgpu.BufferGetSize(surface.skinning))
	wgpu.RenderPassEncoderSetIndexBuffer(pass, run.buffer, .Uint32, 0, wgpu.BufferGetSize(run.buffer))
	for layer in layers {
		wgpu.RenderPassEncoderSetPipeline(pass, layer)
		draw_indexed(pass, run.count, 1)
	}
}
