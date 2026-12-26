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
	uniform:          wgpu.Buffer, // Its `place`.
	bindings:         wgpu.BindGroup, // Set by `purchase_print`.
	vertices, order:  wgpu.Buffer,
	runs:             [vending.Drink]Drink_Run,
	carried:          Maybe(Carried),
	place:            matrix[4, 4]f32, // From the drink, standing on its origin, into the station.
	motion:           matrix[4, 4]f32, // From where it is to where it was.
	middle:           [3]f32,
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

// Where a drink is between the machine and the mouth. Shares run from 0 to 1.
Carried :: struct {
	drink:   vending.Drink,
	machine: vending.Machine,
	taken:   f32, // From the tray into the hand.
	raised:  f32, // The hand, from beside the body.
	sipping: f32, // From the hand to the mouth.
}

// Far from everything, for when there is none.
@(private)
NO_DRINK :: [3]f32{0, -100, 0}

@(private)
purchase_init :: proc(p: ^Purchase) {
	p.middle, p.motion = NO_DRINK, 1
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
	p.uniform = wgpu.DeviceCreateBuffer(r.device, &{usage = {.Uniform, .CopyDst}, size = size_of(p.place)})
}

// Takes over the arrays. `labels` is the picture that the `uv` of the vertices are on.
@(private)
purchase_print :: proc(p: ^Purchase, vertices: []Drink_Vertex, indices: []u32, labels: Texture_Id) {
	p.vertices = upload_buffer({.Vertex}, vertices)
	p.order = upload_buffer({.Index}, indices)
	p.bindings = bind_group(p.layout, {
		{buffer = p.uniform, size = size_of(p.place)},
		{textureView = texture_view(labels)},
		{sampler = surface_sampler(.ClampToEdge)},
	})
}

// Show `carried` from the next frame on, or nothing.
carry_drink :: proc(carried: Maybe(Carried)) {
	r.purchase.carried = carried
}

// The hold of the avatar on it, for its next move.
@(require_results)
hold_on :: proc(carried: Maybe(Carried)) -> puppet.Hold {
	c := carried.? or_else {}
	return {raised = f64(c.raised), sipping = f64(c.sipping), above = drink_height(c.drink) - puppet.GRIP}
}

@(private, require_results)
drink_height :: proc(drink: vending.Drink) -> f64 {
	return vending.CAN_HEIGHT if drink in vending.CANS else vending.BOTTLE_HEIGHT
}

// Find its place in this frame, for a camera with `view`.
@(private)
purchase_move :: proc(p: ^Purchase, view: matrix[4, 4]f32, aspect: f32) {
	before, was_seen := p.place, p.middle != NO_DRINK
	c, ok := p.carried.?
	if !ok || c.taken == 0 {
		p.middle, p.motion = NO_DRINK, 1
		return
	}
	hand := in_view(c, view, aspect)
	if r.avatar.model != nil {
		// Changes hands while the camera leaves the head or comes back.
		hand = blend_places(hand, puppet_place(r.avatar.pose.grip), r.avatar.pose.opacity)
	}
	p.place = matrix_of(blend_places(tray_place(c.machine), hand, c.taken))
	p.middle = (p.place * [4]f32{0, f32(drink_height(c.drink)) / 2, 0, 1}).xyz
	p.motion = before * linalg.inverse(p.place) if was_seen else 1
	wgpu.QueueWriteBuffer(r.queue, p.uniform, 0, &p.place, size_of(p.place))
}

@(private)
purchase_draw :: proc(p: ^Purchase, pass: wgpu.RenderPassEncoder) {
	if p.middle == NO_DRINK {
		return
	}
	run := p.runs[p.carried.?.drink]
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
matrix_of :: proc(p: Place) -> matrix[4, 4]f32 {
	return linalg.matrix4_from_trs_f32(p.at, p.turn, p.size)
}

@(private="file", require_results)
blend_places :: proc(a, b: Place, share: f32) -> Place {
	return {math.lerp(a.at, b.at, share), linalg.quaternion_slerp_f32(a.turn, b.turn, share), math.lerp(a.size, b.size, share)}
}

@(private="file", require_results)
puppet_place :: proc(grip: puppet.Grip) -> Place {
	return {linalg.array_cast(grip.position, f32), quaternion128(grip.rotation), 1}
}

// On its side behind the flap.
@(private="file", require_results)
tray_place :: proc(machine: vending.Machine) -> Place {
	LENGTH :: vending.BOTTLE_HEIGHT
	at := vending.place_of(machine, vending.TRAY - {LENGTH / 2, 0, 0})
	upright := linalg.quaternion_angle_axis_f32(f32(machine.side) * math.PI / 2, {0, 1, 0})
	return {linalg.array_cast(at, f32), upright * linalg.quaternion_angle_axis_f32(-math.PI / 2, {0, 0, 1}), 1}
}

// In a hand that is out of the picture. It is held at half the distance and half the size,
// which looks the same but stays out of the walls that the player faces.
@(private="file", require_results)
in_view :: proc(c: Carried, view: matrix[4, 4]f32, aspect: f32) -> Place {
	SIZE :: .5
	// Narrow pictures would leave it outside.
	SIDE, AWAY :: .2, .46
	side := min(SIDE, .62 * AWAY * math.tan(r.fov / 2) * aspect)
	// Its label faces the eye.
	turn := linalg.quaternion_angle_axis_f32(-.12, {0, 0, 1}) * linalg.quaternion_angle_axis_f32(-math.atan2(side, AWAY), {0, 1, 0})
	held := Place{{side, -.29, -AWAY}, turn, 1}
	held.at.y -= .3 * (c.taken - c.raised)
	// The mouth is right below the eyes, and the drink runs down to it.
	TILT :: 1.85
	tilted := linalg.quaternion_angle_axis_f32(TILT, {1, 0, 0})
	MOUTH :: [3]f32{0, -.085, -.13}
	drunk := Place{MOUTH - linalg.mul(tilted, [3]f32{0, f32(drink_height(c.drink)), 0}), tilted, 1}
	place := blend_places(held, drunk, c.sipping)
	camera := linalg.inverse(view)
	place.at = (camera * [4]f32{expand_values(place.at * SIZE), 1}).xyz
	place.turn = linalg.quaternion_from_matrix4_f32(camera) * place.turn
	place.size = SIZE
	return place
}
