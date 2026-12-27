package render

import "../vending"
import "core:math"
import "core:math/linalg"
import "puppet"
import "vendor:wgpu"

// What the player has bought from a vending machine.
@(private)
Purchase :: struct {
	layout:           wgpu.BindGroupLayout,
	pipeline:         wgpu.RenderPipeline,
	uniform:          wgpu.Buffer, // `Drink_Uniform`.
	bindings:         wgpu.BindGroup, // Set by `purchase_print`.
	vertices, order:  wgpu.Buffer,
	runs:             [vending.Drink]Drink_Run,
	carried:          Maybe(Carried),
	place, view:      matrix[4, 4]f32, // Of the last frame.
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

Carried :: struct {
	drink:   vending.Drink,
	is_open: bool, // Without its cap.
}

// Matches `Drink` in drink.wgsl.
@(private)
Drink_Uniform :: struct {
	place: matrix[4, 4]f32, // From the drink, standing on its origin, into the station.
	top:   f32, // What is higher up on it is gone.
	_:     [3]f32,
}

// Far from everything, for when there is none.
@(private)
NO_DRINK :: [3]f32{0, -100, 0}

@(private)
purchase_init :: proc(p: ^Purchase) {
	p.middle, p.motion, p.view = NO_DRINK, 1, 1
	p.layout = bind_group_layout({uniform_entry(0), texture_entry(1, ._2D), sampler_entry(2)})
	attributes := [?]wgpu.VertexAttribute{
		{format = .Float32x3, offset = u64(offset_of(Drink_Vertex, position)), shaderLocation = 0},
		{format = .Snorm16x4, offset = u64(offset_of(Drink_Vertex, normal_metalness)), shaderLocation = 1},
		{format = .Float32x2, offset = u64(offset_of(Drink_Vertex, uv)), shaderLocation = 2},
		{format = .Unorm16x4, offset = u64(offset_of(Drink_Vertex, color_roughness)), shaderLocation = 3},
	}
	p.pipeline = create_pipeline(
		STATION_SHADER + #load("drink.wgsl", string),
		{r.frame_layout, p.layout},
		{{
			stepMode       = .Vertex,
			arrayStride    = size_of(Drink_Vertex),
			attributeCount = len(attributes),
			attributes     = raw_data(&attributes),
		}},
		SCENE_FORMAT,
		true,
	)
	p.uniform = wgpu.DeviceCreateBuffer(r.device, &{usage = {.Uniform, .CopyDst}, size = size_of(Drink_Uniform)})
}

// Takes over the arrays. `labels` is the picture that the `uv` of the vertices are on.
@(private)
purchase_print :: proc(p: ^Purchase, vertices: []Drink_Vertex, indices: []u32, labels: Texture_Id) {
	p.vertices = upload_buffer({.Vertex}, vertices)
	p.order = upload_buffer({.Index}, indices)
	p.bindings = bind_group(p.layout, {
		{buffer = p.uniform, size = size_of(Drink_Uniform)},
		{textureView = texture_view(labels)},
		{sampler = surface_sampler(.ClampToEdge)},
	})
}

// Show `carried` from the next frame on, or nothing.
carry_drink :: proc(carried: Maybe(Carried)) {
	r.purchase.carried = carried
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

// Find its place in this frame, for a camera with `view`. It is in the avatar's hand.
@(private)
purchase_move :: proc(p: ^Purchase, a: ^Avatar, view: matrix[4, 4]f32) {
	before, last_view, was_seen := p.place, p.view, p.middle != NO_DRINK
	p.view = view
	p.middle, p.motion, p.radius = NO_DRINK, 1, 0
	c, is_carried := p.carried.?
	is_carried &&= a.model != nil
	if is_carried {
		grip := a.pose.grip
		at := Place{linalg.array_cast(grip.position, f32), quaternion128(grip.rotation), 1}
		if a.pose.opacity < 1 {
			// Changes hands while the camera leaves the head or comes back.
			sleeve := sleeve_place(a, .Right, view)
			inside := Place{
				(sleeve * [4]f32{expand_values(at.at), 1}).xyz,
				linalg.normalize(linalg.quaternion_from_matrix4_f32(sleeve * (1 / SLEEVE_SIZE)) * at.turn),
				SLEEVE_SIZE,
			}
			at = blend_places(inside, at, a.pose.opacity)
		}
		p.place = linalg.matrix4_from_trs_f32(at.at, at.turn, at.size)
		p.middle = (p.place * [4]f32{0, f32(drink_height(c.drink)) / 2, 0, 1}).xyz
		p.motion = before * linalg.inverse(p.place) if was_seen else 1
		p.radius = .115
		NECK :: .186
		uniform := Drink_Uniform{place = p.place, top = NECK if c.is_open else 1}
		wgpu.QueueWriteBuffer(r.queue, p.uniform, 0, &uniform, size_of(uniform))
	}
	if sleeves_seen(a) {
		// The hands and what is in them move with the head, more than on their own.
		eye := linalg.inverse(view)
		p.middle = eye[3].xyz
		p.motion = linalg.inverse(last_view) * view if was_seen else 1
		p.radius = .34
	}
}

@(private)
purchase_draw :: proc(p: ^Purchase, pass: wgpu.RenderPassEncoder) {
	c, ok := p.carried.?
	if !ok || r.avatar.model == nil {
		return
	}
	run := p.runs[c.drink]
	wgpu.RenderPassEncoderSetPipeline(pass, p.pipeline)
	wgpu.RenderPassEncoderSetBindGroup(pass, 1, p.bindings)
	wgpu.RenderPassEncoderSetVertexBuffer(pass, 0, p.vertices, 0, wgpu.BufferGetSize(p.vertices))
	wgpu.RenderPassEncoderSetIndexBuffer(pass, p.order, .Uint32, 0, wgpu.BufferGetSize(p.order))
	draw_indexed(pass, run.count, 1, run.first)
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
