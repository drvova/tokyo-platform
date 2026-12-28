/*
Deterministic half of the walk: the timetable, the player's movement and
stride, collision, the camera, and what keys and pointers do to them.
Nothing here allocates.
*/
package sim

import "core:math"

import "../benches"
import "../stairs"
import "../vending"

SENSITIVITY :: 0.00192

// In 2126 the concourse is under water, and nobody wades in deeper than this.
@(private)
WADING_DEPTH :: -1.05

// What the controls ask for in an update.
Input :: struct {
	// Movement in camera axes, -1..1 each. Keys and the stick may add up.
	strafe, forward: f64,
	// Held arrow keys, -1..1 each.
	look_x, look_y:  f64,
	// Vertical field of view in degrees.
	fov:             f64,
	run, crouch:     bool,
}

Player :: struct {
	position:    [2]f64,
	velocity:    [2]f64,
	height:      f64, // Of the feet above the platform.
	// Look angles follow `aim` and `tilt`, which take input directly.
	yaw, pitch:  f64,
	aim, tilt:   f64,
	// Direction the body faces, apart from the camera.
	facing:      f64,
	crouch:      f64,
	// Movement bearing kept through a switch of camera mode.
	held_yaw:    Maybe(f64),
	// Look angles when the automatic glance at the eclipse began.
	glance_from: Maybe([2]f64),
	// Any input during a crossing cancels the automatic glance.
	took_over:   bool,
}

// What every update leaves to draw and hear.
Output :: struct {
	x, y, z, facing:                              f64,
	crouch, motion:                               f64,
	view_yaw, blend, opacity:                     f64,
	camera_x, camera_y, camera_z:                 f64,
	camera_pitch, camera_yaw, camera_roll:        f64,
	// Added to the camera after the avatar has turned towards it.
	shake_pitch, shake_yaw, shake_roll, shake_y:  f64,
	stream, first_person:                         bool,
	// The player did not walk here since the last update.
	surfaced:                                     bool,
	// A foot landed at `foot_x, foot_z`, on `foot_side` of the body.
	footfall:                                     bool,
	foot_x, foot_z, foot_side, foot_speed:        f64,
	// Of the vending machines.
	offer:                                        Maybe(vending.Offer),
	card:                                         int, // Yen left on it.
	can_drink:                                    bool, // What is `carried`.
	carried:                                      Maybe(Carried),
	hands:                                        Hands,
	drink_sounds:                                 bit_set[Drink_Sound],
	button:                                       Maybe(Button),
	flap:                                         Maybe(Flap),
	knocks:                                       Knocks,
	// Left on the platform, and what can be done about that.
	kept:                                         [dynamic; vending.MOST_KEPT]Kept_Drink,
	keep:                                         vending.Keep,
	// Of the benches, and how far down on one the player is, from 0 to 1.
	seat_offer:                                   benches.Offer,
	seated:                                       f64,
}

World :: struct {
	timeline:  Timeline,
	player:    Player,
	steps:     Step_Cycle,
	chase:     Chase,
	obstacles: Obstacles,
	controls:  Controls,
	purchase:  Purchase,
	sitting:   Sitting,
	kept:      [dynamic; vending.MOST_KEPT]Kept,
	input:     Input,
	output:    Output,
}

@(private)
place_player :: proc "contextless" (p: ^Player) {
	YAW   :: 0.046
	PITCH :: -0.17
	p.position = {2.36, 10.26}
	p.height = 0
	p.yaw, p.aim, p.facing = YAW, YAW, YAW
	p.pitch, p.tilt = PITCH, PITCH
	p.crouch = 0
}

world_init :: proc "contextless" (w: ^World) {
	timeline_init(&w.timeline)
	place_player(&w.player)
	steps_init(&w.steps)
	chase_init(&w.chase)
	purchase_init(&w.purchase)
	publish_mode(w)
}

world_restart :: proc "contextless" (w: ^World) {
	place_player(&w.player)
	chase_restart(&w.chase)
	steps_reset(&w.steps)
	timeline_restart(&w.timeline)
	w.controls.crouch_toggle = false
	purchase_init(&w.purchase)
	w.sitting = {}
	w.kept = {}
	player_halt(w)
}

// Move the timetable on to the frame of `now`, in milliseconds. Returns the seconds since
// the one before.
world_advance :: proc "contextless" (w: ^World, now: f64) -> (dt: f64) {
	dt = timeline_tick(&w.timeline, now)
	// Hold the crossing while leaving stream mode, too, and out of sight of the sky.
	held := w.output.stream || w.output.blend > 0 || w.player.height < WADING_DEPTH
	timeline_advance(&w.timeline, dt, w.output.z, held)
	return
}

// Let go of the keys when input is lost.
world_halt :: proc "contextless" (w: ^World) {
	w.controls.held = {}
	player_halt(w)
}

@(private)
player_halt :: proc "contextless" (w: ^World) {
	w.player.held_yaw = nil
	w.player.velocity = 0
}

// The movement keys changed, so take their bearing from the camera again.
player_release_heading :: proc "contextless" (w: ^World) {
	w.player.held_yaw = nil
}

player_look :: proc "contextless" (w: ^World, dx, dy: f64) {
	p := &w.player
	if w.timeline.seconds >= 0 && (dx != 0 || dy != 0) {
		p.took_over = true
	}
	p.aim -= clamp(dx, -350, 350) * SENSITIVITY
	p.tilt = clamp(p.tilt - clamp(dy, -350, 350) * SENSITIVITY, -1.08, 0.42)
}

// Cycle the camera. Held movement keys keep the same world-space movement while
// the camera swings around, and running carries over too.
world_next_mode :: proc "contextless" (w: ^World) {
	p := &w.player
	chase_next_mode(&w.chase)
	publish_mode(w)
	// FPS and TPS share the same movement axes.
	if w.chase.mode == .Third_Person {
		return
	}
	w.controls.held &= MOVEMENT | RUNNING
	if w.controls.held & MOVEMENT == {} {
		p.velocity = 0
	} else if p.held_yaw == nil {
		p.held_yaw = w.chase.view_yaw
	}
	// Stop steering without snapping the pose, spring bones or camera.
	w.steps.turn = 0
	if w.timeline.seconds >= 0 {
		p.took_over = true
	}
	if w.chase.mode == .First_Person {
		// Keep the avatar still and bring the FPS view to its heading.
		p.aim = p.facing
		p.yaw = p.facing
	}
}

@(private)
publish_mode :: proc "contextless" (w: ^World) {
	w.output.stream = w.chase.mode == .Stream
	w.output.first_person = w.chase.mode == .First_Person
}

// Only a stationary viewer glances up automatically. Any look or walking
// input takes over immediately, from the angle already on screen.
@(private)
glance_at_eclipse :: proc "contextless" (p: ^Player, t: Timeline, moving: bool) {
	if t.manual || t.seconds <= 0.4 || t.seconds >= 4.5 {
		return
	}
	if moving {
		p.took_over = true
	}
	if p.took_over {
		return
	}
	from, started := p.glance_from.?
	if !started {
		from = {p.aim, p.tilt}
		p.glance_from = from
	}
	u := smootherstep(0.67, 4.18, t.seconds)
	p.aim = from.x + wrap_angle(-0.396 - from.x) * u
	p.tilt = math.lerp(from.y, 0.117, u)
}

// The water rises over whoever is still in the concourse when 2126 comes. Put them at the
// head of the stairs, and tell whether that was necessary.
@(private, require_results)
surface :: proc "contextless" (p: ^Player) -> bool {
	if p.height >= WADING_DEPTH - 1e-9 {
		return false
	}
	p.position = {0, stairs.TOP + 0.7}
	p.velocity = 0
	p.height = 0
	return true
}

// How much of their usual stride and pace somebody keeps at `z` on the stairs.
@(private, require_results)
stair_pace :: proc "contextless" (p: Player) -> f64 {
	if p.height == 0 || p.height == stairs.FLOOR {
		return 1
	}
	SLOWEST :: 0.6
	EASE    :: 0.5
	from_ends := min(stairs.TOP - p.position.y, p.position.y - stairs.BOTTOM)
	return math.lerp(f64(1), SLOWEST, math.smoothstep(0.0, EASE, from_ends))
}

// Returns the yaw applied to the body and the distance walked.
@(private, require_results)
walk :: proc "contextless" (w: ^World, dt, strafe, forward: f64) -> (rotation, traveled: f64) {
	p, steps := &w.player, &w.steps
	streaming := w.chase.mode == .Stream
	steps.reach = stair_pace(p^)
	pace := (RUN_SPEED if w.input.run else WALK_SPEED) * (1 - p.crouch * 0.58) * steps.reach
	move_scale := min(1, math.hypot(strafe, forward))
	held_yaw, holding := p.held_yaw.?
	bearing := held_yaw if holding else w.chase.view_yaw if streaming else p.yaw
	sin, cos := math.sincos(bearing)
	target := [2]f64{strafe * cos - forward * sin, -forward * cos - strafe * sin}
	moving := target != 0
	if moving {
		target *= pace * move_scale / math.hypot(target.x, target.y)
	}

	// Brake for tight cuts, then accelerate out of the planted step.
	// Retain side/back steps across a switch without forcing a U-turn.
	fixed_facing := streaming || holding
	brake: f64
	if fixed_facing {
		if moving {
			facing_sin, facing_cos := math.sincos(p.facing)
			lateral := (target.y * facing_sin - target.x * facing_cos) / math.hypot(target.x, target.y)
			target *= pace_scale(lateral)
		}
		_ = steps_steer(steps, dt, 0)
	} else {
		angle := wrap_angle(math.atan2(-target.x, -target.y) - p.facing) if moving else 0
		rotation = steps_steer(steps, dt, angle)
		p.facing += rotation
		if w.chase.mode != .First_Person {
			brake = math.smoothstep(0.38, 1.92, abs(angle))
		}
		target *= 1 - 0.96 * brake
	}
	p.velocity += (target - p.velocity) * (1 - math.exp(-dt * (10 + 2 * brake if moving else 14)))
	last := p.position
	p.position += p.velocity * dt
	if p.velocity != 0 {
		p.position = constrain(w.obstacles[:], p.position, p.height)
		if w.timeline.future && stairs.is_below(p.position, p.height) {
			p.position.y = max(p.position.y, stairs.place_of(WADING_DEPTH))
		}
		p.height = ground(p.position, p.height)
	}
	step := p.position - last
	traveled = math.hypot(step.x, step.y)
	if fixed_facing && traveled > 0.00001 {
		steps.direction = math.atan2(step.x, step.y) - (p.facing + math.PI)
	} else if !fixed_facing && move_scale != 0 {
		steps.direction = 0
	}
	return
}

// `time` is the running clock for idle motion.
world_update :: proc "contextless" (w: ^World, dt, time: f64) {
	p, steps, input, out := &w.player, &w.steps, &w.input, &w.output
	streaming := w.chase.mode == .Stream
	seconds := w.timeline.seconds
	if seconds < 0 {
		p.took_over = false
		p.glance_from = nil
	}
	player_look(w, 857 * dt * input.look_x, 631 * dt * input.look_y)
	strafe := clamp(input.strafe, -1, 1)
	forward := clamp(input.forward, -1, 1)
	if !streaming {
		glance_at_eclipse(p, w.timeline, strafe != 0 || forward != 0)
	}
	p.yaw = damp(p.yaw, p.aim, 26, dt)
	p.pitch = damp(p.pitch, p.tilt, 25, dt)
	wants_away := strafe != 0 || forward != 0
	fetch_begin(w, wants_away)
	p.crouch = damp(p.crouch, 1 if (input.crouch || bends_down(w.purchase)) && !streaming && w.sitting.stage == .None else 0, 4.5 if w.purchase.fetch.is_on else 10, dt)

	out.surfaced = w.timeline.future && surface(p)
	rotation, traveled: f64
	switch {
	case w.sitting.stage != .None: rotation, traveled = sit(w, dt, wants_away)
	case w.purchase.fetch.is_on:   rotation, traveled = fetch(w, dt, wants_away)
	case:                          rotation, traveled = walk(w, dt, strafe, forward)
	}
	out.seated = math.smoothstep(0.0, 1.0, w.sitting.lowered)
	speed := traveled / max(0.0001, dt)
	out.footfall = steps_advance(steps, dt, traveled, speed, p.crouch, rotation)
	if out.footfall {
		side := -0.111 if i64(math.floor(steps.cycle / math.PI)) % 2 == 0 else 0.111
		sin, cos := math.sincos(p.facing)
		out.foot_x = p.position.x + side * cos - 0.17 * sin
		out.foot_z = p.position.y - side * sin - 0.17 * cos
		out.foot_side = side
		out.foot_speed = max(speed, abs(steps.turn))
	}

	out.x, out.y, out.z = p.position.x, p.height, p.position.y
	out.facing = p.facing + math.PI
	out.crouch = p.crouch
	out.motion = steps.weight + 0.39 * steps.run
	back := benches.BACK * out.seated * [2]f64{math.sin(p.facing), math.cos(p.facing)}
	lens := chase_update(&w.chase, w.obstacles[:], {
		dt          = dt,
		time        = time,
		fov         = input.fov,
		subject     = {p.position.x + back.x, p.height, p.position.y + back.y},
		subject_yaw = out.facing,
		yaw         = p.yaw,
		pitch       = p.pitch,
		crouch      = p.crouch,
		seated      = out.seated,
		motion      = out.motion,
		cycle       = steps.cycle,
		strafe      = strafe,
		turn        = p.yaw - p.aim,
	})
	out.camera_x, out.camera_y, out.camera_z = expand_values(lens.position)
	out.camera_pitch, out.camera_yaw, out.camera_roll = lens.pitch, lens.yaw, lens.roll
	out.opacity = lens.opacity
	out.view_yaw = w.chase.view_yaw
	out.blend = w.chase.blend

	out.shake_pitch, out.shake_yaw, out.shake_roll, out.shake_y = 0, 0, 0, 0
	if seconds >= 0 && out.blend < 1 {
		steady := 1 - out.blend
		kick := steady * (0.51 * tremor(seconds, 0.68) + tremor(seconds, REVEAL) + 1.26 * tremor(seconds, COLLAPSE))
		tide := steady * w.timeline.disk
		out.shake_pitch = 0.032 * kick + 0.0026 * tide * math.sin(1.9 * seconds)
		out.shake_yaw = 0.009 * kick * math.cos(63 * seconds)
		out.shake_roll = 0.019 * kick + 0.014 * tide * math.cos(0.79 * seconds)
		out.shake_y = 0.058 * kick
	}
	purchase_update(w, dt)
	_, out.seat_offer = seat_aim(w)
	if out.offer != nil {
		out.seat_offer = .None
	}
}
