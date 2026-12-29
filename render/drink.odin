package render

import "../model"
import "../vending"
import "core:math"
import "core:math/linalg"
import "liquid"
import "puppet"
import "vendor:wgpu"
import "vrm"

// What the player has bought from a vending machine, and what they have left in the station.
@(private)
Purchase :: struct {
	layout:           wgpu.BindGroupLayout,
	behind_layout:    wgpu.BindGroupLayout, // What is seen through a bottle.
	pipeline, glass:  wgpu.RenderPipeline,
	shade:            wgpu.RenderPipeline, // Of what is left, on what it stands on.
	// A `Drink_Uniform` for what is carried, and then for each of `kept`, every `DRINK_STRIDE`.
	uniform:          wgpu.Buffer,
	bindings:         [1 + vending.MOST_KEPT]wgpu.BindGroup, // Set by `purchase_print`.
	kept:             [dynamic; vending.MOST_KEPT]Kept,
	vertices, order:  wgpu.Buffer,
	runs, caps:       [vending.Drink]Drink_Run,
	bottle:           Drink_Run,
	carried:          Maybe(Carried),
	place, view:      matrix[4, 4]f32, // Of the last frame.
	time:             f32, // Of the last frame.
	slosh:            liquid.Slosh,
	shows_cap:        bool,
	cap_yaw:          f32, // How the cap was turned in the hand when it came off.
	// What the player holds is less than `radius` from `middle`, and `motion` is from where it
	// is to where it was.
	motion:           matrix[4, 4]f32,
	middle:           [3]f32,
	radius:           f32,
}

// Its triangles in `Purchase.order`.
@(private)
Drink_Run :: struct {
	first, count: u32,
}

@(private)
Drink_Vertex :: struct {
	position:         [3]f32,
	normal_metalness: [4]i16, // Signed normalized.
	uv:               [2]f32, // On the labels. Negative for paint.
	color_roughness:  [4]u16, // Normalized.
}
#assert(size_of(Drink_Vertex) == 36)

// As in sim/purchase.odin.
Carried :: struct {
	drink:            vending.Drink,
	left:             f64,
	turned, uncapped: f64,
	lifted, torn:     f64,
	// Where it lies in a tray, and from 1 for there to 0 for in the hand.
	at:               [3]f64,
	turn:             quaternion256,
	loose:            f64,
	is_in_tray:       bool, // Rather than where the player leaves or finds it.
}

// A drink that is left on the platform.
Kept :: struct {
	drink: vending.Drink,
	left:  f64,
	at:    [Era][3]f64, // Where its foot is.
	turn:  [Era]quaternion256,
}

// Matches `Drink` in drink.wgsl.
@(private)
Drink_Uniform :: struct {
	// From the drink, standing on its origin, into the station, and the same for its cap
	// or tab.
	places:   [2]matrix[4, 4]f32,
	to_drink: matrix[4, 4]f32,
	surface:  [4]f32, // The way up from the liquid on the drink, and how far along it that is.
	clear:    [3]f32, // As in `vending.Liquid`, in linear light.
	cloud:    f32,
	color:    [3]f32,
	torn:     f32, // How far the mouth of a can is open.
	mouth:    [4]f32, // `vending.CAN_MOUTH` and how high the lid is.
	rings:    [len(vending.bottle)][4]f32, // How high and how wide.
	open:     f32, // The share of the light around that gets to it.
	lamp:     f32, // The light of the tray on it.
	age:      f32, // From 0 for new to 1 for a hundred years.
	seed:     f32, // For what grows on it.
}

@(private="file")
DRINK_STRIDE :: (size_of(Drink_Uniform) + 255) / 256 * 256

// Far from everything, for when there is none.
@(private)
NO_DRINK :: [3]f32{0, -100, 0}

@(private)
purchase_init :: proc(p: ^Purchase) {
	p.middle, p.motion, p.view = NO_DRINK, 1, 1
	p.layout = bind_group_layout({uniform_entry(0), texture_entry(1, ._2D), sampler_entry(2)})
	p.behind_layout = bind_group_layout({texture_entry(0, ._2D)})
	attributes := [?]wgpu.VertexAttribute{
		{format = .Float32x3, offset = u64(offset_of(Drink_Vertex, position)), shaderLocation = 0},
		{format = .Snorm16x4, offset = u64(offset_of(Drink_Vertex, normal_metalness)), shaderLocation = 1},
		{format = .Float32x2, offset = u64(offset_of(Drink_Vertex, uv)), shaderLocation = 2},
		{format = .Unorm16x4, offset = u64(offset_of(Drink_Vertex, color_roughness)), shaderLocation = 3},
	}
	buffers := [?]wgpu.VertexBufferLayout{{
		stepMode       = .Vertex,
		arrayStride    = size_of(Drink_Vertex),
		attributeCount = len(attributes),
		attributes     = raw_data(&attributes),
	}}
	SHADER :: STATION_SHADER + #load("drink.wgsl", string)
	// The back of the label shows through the bottle.
	p.pipeline = create_pipeline(SHADER, {r.frame_layout, p.layout}, buffers[:], SCENE_FORMAT, true, cull = .None)
	p.glass = create_pipeline(
		SHADER + #load("bottle.wgsl", string),
		{r.frame_layout, p.layout, p.behind_layout},
		buffers[:],
		SCENE_FORMAT,
		true,
		"bottle",
		cull = .None,
	)
	p.shade = create_pipeline(
		SHADER + #load("shade.wgsl", string),
		{r.frame_layout, p.layout},
		{},
		SCENE_FORMAT,
		true,
		"contact_shade",
		cull = .None,
		blend = .Over,
		vertex = "shade_corner",
	)
	p.uniform = wgpu.DeviceCreateBuffer(r.device, &{usage = {.Uniform, .CopyDst}, size = len(p.bindings) * DRINK_STRIDE})
}

// Takes over the arrays. `labels` is the picture that the `uv` of the vertices are on.
@(private)
purchase_print :: proc(p: ^Purchase, vertices: []Drink_Vertex, indices: []u32, labels: Texture_Id) {
	p.vertices = upload_buffer({.Vertex}, vertices)
	p.order = upload_buffer({.Index}, indices)
	view, sampler := texture_view(labels), surface_sampler(.ClampToEdge)
	for &bindings, i in p.bindings {
		bindings = bind_group(p.layout, {
			{buffer = p.uniform, offset = u64(i * DRINK_STRIDE), size = size_of(Drink_Uniform)},
			{textureView = view},
			{sampler = sampler},
		})
	}
}

// The bottle, turned on a lathe. It is open at the top.
@(private)
bottle_mesh :: proc(vertices: ^[dynamic]Drink_Vertex, indices: ^[dynamic]u32) {
	SIDES :: 48
	first := u32(len(vertices))
	rings := vending.bottle
	for i in 0 ..= len(rings) {
		// The foot closes with a ring of no width.
		ring := [2]f64{rings[0].x, 0} if i == 0 else rings[i - 1]
		slope := [2]f64{-1, 0}
		if i >= 2 {
			along := rings[min(i, len(rings) - 1)] - rings[i - 2]
			slope = linalg.normalize([2]f64{-along.y, along.x})
		}
		for side in 0 ..= SIDES {
			sin, cos := math.sincos(f64(side) / SIDES * 2 * math.PI)
			append(vertices, Drink_Vertex{
				position         = linalg.array_cast([3]f64{ring.y * sin, ring.x, ring.y * cos}, f32),
				normal_metalness = {snorm(f32(slope.y * sin)), snorm(f32(slope.x)), snorm(f32(slope.y * cos)), 0},
				uv               = -1,
			})
			if i < len(rings) && side < SIDES {
				at := first + u32(i * (SIDES + 1) + side)
				above := at + SIDES + 1
				append(indices, at, at + 1, above + 1, at, above + 1, above)
			}
		}
	}
}

// Show `carried` from the next frame on, or nothing.
carry_drink :: proc(carried: Maybe(Carried)) {
	r.purchase.carried = carried
}

// Show these from the next frame on, and no others. There can be `vending.MOST_KEPT` of them.
keep_drinks :: proc(kept: []Kept) {
	r.purchase.kept = {}
	append(&r.purchase.kept, ..kept)
}

// How much of it is above the hand, in meters.
@(require_results)
above_grip :: proc(carried: Maybe(Carried)) -> f64 {
	c := carried.? or_else {}
	return drink_height(c.drink) - puppet.GRIP
}

@(require_results)
has_cap :: proc(carried: Maybe(Carried)) -> bool {
	c := carried.? or_else {}
	return c.drink not_in vending.CANS
}

// How far to the side of the player's view something in their hand is still in the picture.
@(require_results)
held_aside :: proc() -> f64 {
	SIDE, AWAY :: .2, .46
	// Narrow pictures would leave it outside.
	return min(SIDE, .62 * AWAY * math.tan(f64(r.fov) / 2) * f64(r.target.size.x / r.target.size.y))
}

@(private, require_results)
drink_height :: proc(drink: vending.Drink) -> f64 {
	return vending.CAN_HEIGHT if drink in vending.CANS else vending.BOTTLE_HEIGHT
}

// Find its place in the frame at `time`, for a camera with `view`. It is in the avatar's hand.
@(private)
purchase_move :: proc(p: ^Purchase, a: ^Avatar, view: matrix[4, 4]f32, time: f32) {
	before, last_view, was_seen := p.place, p.view, p.middle != NO_DRINK
	p.view = view
	p.middle, p.motion, p.radius = NO_DRINK, 1, 0
	c, is_carried := p.carried.?
	is_carried &&= a.model != nil
	dt := clamp(time - p.time, 0, .1)
	p.time = time
	p.shows_cap = false
	if is_carried {
		at := blend_places(place_in_hand(a, a.pose.grip, .Right, view), {linalg.array_cast(c.at, f32), quaternion128(c.turn), 1}, f32(c.loose))
		p.place = matrix_of(at)
		p.middle = (p.place * [4]f32{0, f32(drink_height(c.drink)) / 2, 0, 1}).xyz
		p.motion = before * linalg.inverse(p.place) if was_seen else 1
		p.radius = .115

		up := liquid.sway(&p.slosh, linalg.array_cast(p.middle, f64), f64(dt))
		up = linalg.mul(conj(quaternion256(at.turn)), up)
		uniform := drink_uniform(p.place, c.drink, c.left, up)
		uniform.places[1] = purchase_cap(p, a, c, at, view)
		uniform.torn = f32(c.torn)
		if c.is_in_tray {
			uniform.open = 1 - .62 * f32(c.loose)
			uniform.lamp = .3 * f32(c.loose)
		}
		wgpu.QueueWriteBuffer(r.queue, p.uniform, 0, &uniform, size_of(uniform))
	} else {
		p.slosh = {}
	}
	if sleeves_seen(a) {
		// The hands and what is in them move with the head, more than on their own.
		eye := linalg.inverse(view)
		p.middle = eye[3].xyz
		p.motion = linalg.inverse(last_view) * view if was_seen else 1
		p.radius = .34
	}
}

// Of one that is closed. `up` is the way up from the liquid, in the space of the drink.
@(private="file", require_results)
drink_uniform :: proc(place: matrix[4, 4]f32, drink: vending.Drink, left: f64, up: [3]f64) -> (u: Drink_Uniform) {
	poured := vending.liquids[drink]
	outline, brim := vending.bottle[:], vending.BRIM
	mouth := [4]f32{3 = vending.BOTTLE_HEIGHT}
	if drink in vending.CANS {
		outline, brim = vending.can[:], vending.CAN_BRIM
		mouth = {expand_values(linalg.array_cast(vending.CAN_MOUTH, f32)), vending.CAN_LID}
	}
	u = {
		places   = place,
		to_drink = linalg.inverse(place),
		surface  = linalg.array_cast([4]f64{up.x, up.y, up.z, liquid.level(outline, brim, left, up)}, f32),
		clear    = linalg.array_cast(model.linear(model.Color(poured.clear)), f32),
		cloud    = f32(poured.cloud),
		color    = linalg.array_cast(model.linear(model.Color(poured.color)), f32),
		open     = 1,
		mouth    = mouth,
	}
	for ring, i in vending.bottle {
		u.rings[i].xy = linalg.array_cast(ring, f32)
	}
	return
}

// What is left in the station, as it is in `era`. Submit all that draws it before the next.
@(private)
kept_write :: proc(p: ^Purchase, era: Era) {
	for k, i in p.kept {
		// The plastic lets it dry up, and what remains is brown.
		REMAINS :: .3
		STALE :: [3]f32{.16, .11, .03}
		left := k.left * REMAINS if era == .Future else k.left
		up := linalg.mul(conj(k.turn[era]), [3]f64{0, 1, 0})
		uniform := drink_uniform(matrix_of({linalg.array_cast(k.at[era], f32), quaternion128(k.turn[era]), 1}), k.drink, left, up)
		uniform.seed = f32(math.mod(abs(3.7 * k.at[.Present].x + 5.3 * k.at[.Present].z), 1))
		if era == .Future {
			uniform.age = 1
			uniform.clear, uniform.color, uniform.cloud = STALE, STALE, .8
		}
		wgpu.QueueWriteBuffer(r.queue, p.uniform, u64((1 + i) * DRINK_STRIDE), &uniform, size_of(uniform))
	}
}

// Whether it is large enough in the picture of `scene`, and before the lens.
@(private="file", require_results)
kept_seen :: proc(k: Kept, scene: Scene) -> bool {
	FARTHEST :: 16
	at := linalg.array_cast(k.at[scene.era], f32)
	ahead := (scene.view * [4]f32{expand_values(at), 1}).z
	return ahead < .3 && linalg.distance(at, scene.eye) < FARTHEST
}

// Where the cap is: on the bottle, in the left hand or between the two. The tab of a can stays
// on its lid.
@(private="file", require_results)
purchase_cap :: proc(p: ^Purchase, a: ^Avatar, c: Carried, bottle: Place, view: matrix[4, 4]f32) -> matrix[4, 4]f32 {
	// By the thread, in meters.
	RISES :: .004
	if !has_cap(c) {
		p.shows_cap = true
		lid := [3]f32{0, vending.CAN_LID, 0}
		// Its far end goes up.
		turn := linalg.quaternion_angle_axis_f32(-f32(c.lifted) * vending.TAB_LIFT, {0, 0, 1})
		return matrix_of(bottle) * matrix_of({lid - linalg.mul(turn, lid), turn, 1})
	}
	p.shows_cap = (c.uncapped == 0 || a.pose.opacity > 0 || a.sleeves[.Left].is_shown)
	unscrewed := matrix_of({{0, RISES * f32(c.turned), 0}, about_up(f32(c.turned) * vending.CAP_TURNS * vending.CAP_TWIST), 1})
	held := place_in_hand(a, a.pose.cap, .Left, view)
	if c.uncapped == 0 {
		// The hand may close around it anyhow, but then it stays so.
		off := conj(bottle.turn) * held.turn
		p.cap_yaw = 2 * math.atan2(off.y, off.w)
	}
	held.turn *= about_up(-p.cap_yaw)
	return matrix_of(blend_places(bottle, held, f32(c.uncapped))) * unscrewed
}

// All that nothing is seen through.
@(private)
purchase_draw :: proc(p: ^Purchase, pass: wgpu.RenderPassEncoder, scene: Scene) {
	for k, i in p.kept {
		if !kept_seen(k, scene) {
			continue
		}
		wgpu.RenderPassEncoderSetPipeline(pass, p.shade)
		wgpu.RenderPassEncoderSetBindGroup(pass, 1, p.bindings[1 + i])
		draw(pass, 6, 1)
		purchase_bind(p, pass, p.pipeline, 1 + i)
		run, cap := p.runs[k.drink], p.caps[k.drink]
		draw_indexed(pass, run.count, 1, run.first)
		draw_indexed(pass, cap.count, 1, cap.first, 1)
	}
	c, ok := p.carried.?
	if !ok || r.avatar.model == nil {
		return
	}
	purchase_bind(p, pass, p.pipeline)
	run := p.runs[c.drink]
	draw_indexed(pass, run.count, 1, run.first)
	if p.shows_cap {
		// The second of the places.
		cap := p.caps[c.drink]
		draw_indexed(pass, cap.count, 1, cap.first, 1)
	}
}

@(private, require_results)
bottle_seen :: proc(p: ^Purchase, scene: Scene) -> bool {
	for k in p.kept {
		if k.drink not_in vending.CANS && kept_seen(k, scene) {
			return true
		}
	}
	return is_bottle_carried(p)
}

@(private="file", require_results)
is_bottle_carried :: proc(p: ^Purchase) -> bool {
	return p.carried != nil && has_cap(p.carried) && r.avatar.model != nil
}

// The bottle and what is in it, in front of what `Target.backdrop` shows.
@(private)
bottle_draw :: proc(p: ^Purchase, pass: wgpu.RenderPassEncoder, scene: Scene) {
	wgpu.RenderPassEncoderSetBindGroup(pass, 2, r.target.behind_bindings)
	for k, i in p.kept {
		if k.drink not_in vending.CANS && kept_seen(k, scene) {
			purchase_bind(p, pass, p.glass, 1 + i)
			draw_indexed(pass, p.bottle.count, 1, p.bottle.first)
		}
	}
	if is_bottle_carried(p) {
		purchase_bind(p, pass, p.glass)
		draw_indexed(pass, p.bottle.count, 1, p.bottle.first)
	}
}

@(private="file")
purchase_bind :: proc(p: ^Purchase, pass: wgpu.RenderPassEncoder, pipeline: wgpu.RenderPipeline, which := 0) {
	wgpu.RenderPassEncoderSetPipeline(pass, pipeline)
	wgpu.RenderPassEncoderSetBindGroup(pass, 1, p.bindings[which])
	wgpu.RenderPassEncoderSetVertexBuffer(pass, 0, p.vertices, 0, wgpu.BufferGetSize(p.vertices))
	wgpu.RenderPassEncoderSetIndexBuffer(pass, p.order, .Uint32, 0, wgpu.BufferGetSize(p.order))
}

@(private="file")
Place :: struct {
	at:   [3]f32,
	turn: quaternion128,
	size: f32,
}

@(private="file", require_results)
blend_places :: proc(a, b: Place, share: f32) -> Place {
	return {math.lerp(a.at, b.at, share), linalg.quaternion_slerp_f32(a.turn, b.turn, share), math.lerp(a.size, b.size, share)}
}

@(private="file", require_results)
matrix_of :: proc(p: Place) -> matrix[4, 4]f32 {
	return linalg.matrix4_from_trs_f32(p.at, p.turn, p.size)
}

@(private="file", require_results)
about_up :: proc(angle: f32) -> quaternion128 {
	return linalg.quaternion_angle_axis_f32(angle, {0, 1, 0})
}

// Where a hand has what stands at `grip`, for a camera with `view`.
@(private="file", require_results)
place_in_hand :: proc(a: ^Avatar, grip: puppet.Grip, side: vrm.Side, view: matrix[4, 4]f32) -> Place {
	at := Place{linalg.array_cast(grip.position, f32), quaternion128(grip.rotation), 1}
	if a.pose.opacity == 1 {
		return at
	}
	// Changes hands while the camera leaves the head or comes back.
	sleeve := sleeve_place(a, side, view)
	inside := Place{
		(sleeve * [4]f32{expand_values(at.at), 1}).xyz,
		linalg.normalize(linalg.quaternion_from_matrix4_f32(sleeve * (1 / SLEEVE_SIZE)) * at.turn),
		SLEEVE_SIZE,
	}
	return blend_places(inside, at, a.pose.opacity)
}
