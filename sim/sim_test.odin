#+build !js
package sim

import "core:math"
import "core:testing"

import "../stairs"
import "../vending"

@(private = "file")
FRAME :: 1.0 / 60

@(test)
crossing_runs_once_and_ends_in_the_future :: proc(t: ^testing.T) {
	timeline: Timeline
	timeline_init(&timeline)
	timeline_restart(&timeline)
	crossings := 0
	for _ in 0 ..< 60 * 60 {
		before := timeline.seconds
		timeline_advance(&timeline, FRAME, 0, false)
		crossings += int(before < 0 && timeline.seconds >= 0)
		testing.expect(t, timeline.rate >= 0 && timeline.night >= 0 && timeline.night <= 1)
	}
	testing.expect_value(t, crossings, 1)
	testing.expect_value(t, timeline.age, 1)
	testing.expect_value(t, timeline.seconds, -1)
}

@(test)
long_pauses_count_as_one_step :: proc(t: ^testing.T) {
	timeline: Timeline
	timeline_init(&timeline)
	testing.expect_value(t, timeline_tick(&timeline, 5000), 0)
	testing.expect(t, abs(timeline_tick(&timeline, 5020) - 0.02) < 1e-12)
	testing.expect_value(t, timeline_tick(&timeline, 90000), 0.072)
	testing.expect_value(t, timeline_tick(&timeline, 80000), 0)
	testing.expect(t, abs(timeline.time - 0.092) < 1e-12)
}

@(test)
dust_and_train_stop_in_the_crossing :: proc(t: ^testing.T) {
	timeline: Timeline
	timeline_init(&timeline)
	testing.expect(t, abs(timeline.nose + 76.05) < 1e-9)
	timeline_restart(&timeline)
	timeline.seconds = 5
	timeline_advance(&timeline, FRAME, 0, false)
	testing.expect_value(t, timeline.train_speed, 0)
	testing.expect_value(t, timeline.dust_time, 0)
	timeline.running = false
	timeline_advance(&timeline, FRAME, 0, false)
	testing.expect_value(t, timeline.dust_time, FRAME)
	timeline.rail_seconds = HEADWAY
	testing.expect(t, abs(train_nose(timeline.rail_seconds) + 76.05) < 1e-9)
}

@(test)
travelling_by_hand_prevents_the_crossing :: proc(t: ^testing.T) {
	timeline: Timeline
	timeline_init(&timeline)
	timeline_restart(&timeline)
	timeline_travel(&timeline)
	timeline_travel(&timeline)
	for _ in 0 ..< 60 * 30 {
		timeline_advance(&timeline, FRAME, 0, false)
		testing.expect_value(t, timeline.seconds, -1)
	}
	testing.expect_value(t, timeline.age, 0)
}

@(test)
player_stays_out_of_obstacles :: proc(t: ^testing.T) {
	world := new(World)
	defer free(world)
	world_init(world)
	box := Obstacle{x = 2.36, z = 7, w = 0.4, d = 0.4, height = 2}
	append(&world.obstacles, box)
	world.input = {forward = 1, fov = 61, run = true}
	for frame in 0 ..< 60 * 40 {
		world_update(world, FRAME, f64(frame) * FRAME)
		p := world.player.position
		testing.expect(t, abs(p.x) <= 3.4330001 && abs(p.y) <= 53.3400001)
		gap := math.hypot(max(0, abs(p.x - box.x) - box.w), max(0, abs(p.y - box.z) - box.d))
		testing.expect(t, gap >= PLAYER_RADIUS - 1e-9)
	}
}

// A camera arm must never end beyond the first wall it meets.
@(test)
camera_stops_at_walls :: proc(t: ^testing.T) {
	wall := []Obstacle{{x = 0, z = -2, w = 3, d = 0.5, height = 4}}
	towards := Ray{{0, 1, 0}, {0, 0, -1}}
	away := Ray{{0, 1, 0}, {0, 0, 1}}
	testing.expect(t, abs(available_distance(wall, towards, 4) - (1.5 - 0.09)) < 1e-12)
	testing.expect(t, available_distance(wall, away, 4) > 50)
}

// The ray has to come down where the ground is, whichever part of it that is.
@(test)
camera_stays_above_the_stairs :: proc(t: ^testing.T) {
	CLEARANCE :: 0.18
	hits := 0
	for i in 0 ..< 360 {
		sin, cos := math.sincos(f64(i) * math.PI / 180)
		for z := -10.0; z > -30; z -= 1.7 {
			ray := Ray{{0, stairs.slope(z) + 1.2, z}, {0, sin, cos}}
			distance := ray_stairs(ray, CLEARANCE)
			for step in 0 ..< 400 {
				at := ray.origin + ray.direction * (f64(step) * 0.05)
				is_clear := at.y > stairs.slope(at.z) + CLEARANCE - 1e-9
				if f64(step) * 0.05 < distance - 1e-6 {
					testing.expect(t, is_clear)
				}
			}
			if distance < 1000 {
				at := ray.origin + ray.direction * distance
				testing.expect(t, abs(at.y - stairs.slope(at.z) - CLEARANCE) < 1e-9)
				hits += 1
			}
		}
	}
	testing.expect(t, hits > 1000)
}

@(test)
half_turn_settles_without_overshoot :: proc(t: ^testing.T) {
	steps: Step_Cycle
	steps_init(&steps)
	remaining := 3.0
	for _ in 0 ..< 60 * 3 {
		remaining -= steps_steer(&steps, FRAME, remaining)
		testing.expect(t, remaining > -1e-6)
	}
	testing.expect(t, abs(remaining) < 1e-6)
}

@(test)
keys_and_stick_add_up :: proc(t: ^testing.T) {
	world := new(World)
	defer free(world)
	world_init(world)
	for key in ([?]Key{.W, .D, .Left, .C}) {
		testing.expect_value(t, key_press(world, key), Action.Hold)
	}
	testing.expect_value(t, controls_read(world.controls, 61), Input{strafe = 1, forward = 1, look_x = -1, fov = 61, crouch = true})
	_ = key_press(world, .S)
	key_release(world, .C)
	testing.expect_value(t, controls_read(world.controls, 61), Input{strafe = 1, look_x = -1, fov = 61})
	testing.expect(t, stick_press(&world.controls, 7))
	testing.expect(t, !stick_press(&world.controls, 8), "one finger at a time")
	_ = stick_move(&world.controls, {0, -3})
	testing.expect_value(t, controls_read(world.controls, 61), Input{strafe = 1, forward = 1, look_x = -1, fov = 61, run = true})
}

@(test)
stick_has_a_dead_zone_and_a_rim :: proc(t: ^testing.T) {
	c: Controls
	testing.expect_value(t, stick_move(&c, {0.05, 0.05}), [2]f64{0.05, 0.05})
	testing.expect_value(t, c.stick, 0)
	knob := stick_move(&c, {3, 4})
	testing.expect(t, abs(knob.x - 0.6) < 1e-12 && abs(knob.y - 0.8) < 1e-12)
	testing.expect(t, abs(c.stick.x - 0.6) < 1e-12 && abs(c.stick.y + 0.8) < 1e-12)
	_ = stick_move(&c, {0.54, 0})
	testing.expect(t, abs(c.stick.x - 0.5) < 1e-12)
}

@(test)
only_movement_carries_into_streaming :: proc(t: ^testing.T) {
	world := new(World)
	defer free(world)
	world_init(world)
	held := bit_set[Key]{.W, .Shift_Left, .C, .Up}
	for key in held {
		_ = key_press(world, key)
	}
	world_next_mode(world)
	testing.expect_value(t, world.controls.held, held)
	world_next_mode(world)
	testing.expect(t, world.output.stream)
	testing.expect_value(t, world.controls.held, bit_set[Key]{.W, .Shift_Left})
	testing.expect(t, world.player.held_yaw != nil)
	testing.expect_value(t, key_press(world, .C), Action.Ignore)
	testing.expect_value(t, key_press(world, .R), Action.Ignore)
	testing.expect_value(t, key_press(world, .N), Action.Center_Face)
	key_release(world, .W)
	testing.expect(t, world.player.held_yaw == nil)
}

@(test)
one_pointer_looks_around :: proc(t: ^testing.T) {
	world := new(World)
	defer free(world)
	world_init(world)
	testing.expect_value(t, pointer_press(world, 1, .Mouse, false, 0), Reactions{})
	testing.expect_value(t, pointer_press(world, 1, .Mouse, true, 0), Reactions{.Begin, .Focus, .Lock})
	testing.expect_value(t, pointer_press(world, 2, .Touch, true, {10, 10}), Reactions{.Begin, .Capture})
	testing.expect_value(t, pointer_press(world, 3, .Touch, true, 0), Reactions{.Begin})
	aim := world.player.aim
	pointer_move(world, 3, {50, 50}, 400)
	testing.expect_value(t, world.player.aim, aim)
	pointer_move(world, 2, {20, 10}, 400)
	testing.expect(t, abs(world.player.aim - (aim - 14.5 * SENSITIVITY)) < 1e-12)
	testing.expect_value(t, controls_drop_pointers(&world.controls), 2)
	testing.expect_value(t, controls_drop_pointers(&world.controls), -1)
}

// Somebody who stands before the first machine, or `aside` of it, and looks at one of its drinks.
@(private = "file")
customer :: proc(aside := 0.0, machine := 0, slot := vending.Slot{1, 7}) -> ^World {
	world := new(World)
	world_init(world)
	world.input.fov = 61
	look_at(world, machine, slot, aside)
	return world
}

@(private = "file")
look_at :: proc(world: ^World, machine: int, slot: vending.Slot, aside := 0.0) {
	m := vending.machines[machine]
	across := (f64(slot.column) - 5.5) * vending.PITCH
	up := vending.SHELF_BOTTOM + f64(slot.row) * vending.SHELF_RISE + .08
	p := &world.player
	at := vending.place_of(m, {across + aside, 0, 1.3})
	p.position, p.height = at.xz, at.y
	target := vending.place_of(m, {across, up, vending.FRONT})
	world_update(world, 0, 0)
	lens := [3]f64{world.output.camera_x, world.output.camera_y, world.output.camera_z}
	to := target - lens
	p.aim = math.atan2(-to.x, -to.z)
	// The lens looks a little higher than the player.
	p.tilt = math.atan2(to.y, math.hypot(to.x, to.z)) - (world.output.camera_pitch - p.pitch)
	p.yaw, p.pitch = p.aim, p.tilt
	world_update(world, 0, 0)
}

// Pass `seconds` and count the sounds.
@(private = "file")
wait :: proc(world: ^World, seconds: f64) -> (heard: [Drink_Sound]int) {
	for frame in 0 ..< int(seconds * 60) {
		world_update(world, FRAME, f64(frame) * FRAME)
		for sound in world.output.drink_sounds {
			heard[sound] += 1
		}
	}
	return
}

@(test)
every_drink_is_offered_where_it_stands :: proc(t: ^testing.T) {
	for m, i in vending.machines {
		for row in 0 ..< vending.ROWS {
			for column in 0 ..< vending.COLUMNS {
				slot := vending.Slot{row, column}
				world := customer(.2, i, slot)
				defer free(world)
				offer, ok := world.output.offer.?
				testing.expectf(t, ok && offer == Offer{vending.stocked(m, slot), vending.price(slot)}, "machine %v, %v: %v", i, slot, offer)
			}
		}
	}
}

@(test)
nothing_is_offered_from_elsewhere :: proc(t: ^testing.T) {
	world := customer()
	defer free(world)
	expect_none :: proc(t: ^testing.T, world: ^World, why: string, loc := #caller_location) {
		world_update(world, 0, 0)
		testing.expect(t, world.output.offer == nil, why, loc = loc)
		world_use(world)
		testing.expect(t, world.purchase == {}, why, loc = loc)
	}
	testing.expect(t, world.output.offer != nil)
	world.player.position.x += 2
	expect_none(t, world, "too far away")
	world.player.position.x -= 2
	world.player.aim += math.PI
	world.player.yaw += math.PI
	expect_none(t, world, "looking away")
	look_at(world, 0, {1, 7})
	world.timeline.age, world.timeline.future = 1, true
	expect_none(t, world, "a ruin")
}

@(test)
a_drink_is_bought_once_and_drunk_once :: proc(t: ^testing.T) {
	world := customer()
	defer free(world)
	bought := world.output.offer.?.drink
	testing.expect_value(t, key_press(world, .E), Action.Use)
	world_use(world)
	world_use(world) // Impatient.
	heard := wait(world, 1)
	testing.expect_value(t, heard, [Drink_Sound]int{.Paid = 1, .Dropped = 1, .Opened = 0, .Gulped = 0})
	testing.expect(t, world.output.offer == nil && world.output.carried == nil)
	_ = wait(world, 1.2)
	testing.expect_value(t, world.output.carried.?, Carried{bought, 0, 1, 1, 0})
	testing.expect_value(t, world.output.offer.?, Offer{bought, nil})

	// It comes along, also into 2126.
	world.player.position = {2, 20}
	world.timeline.age, world.timeline.future = 1, true
	_ = wait(world, 1)
	testing.expect_value(t, world.output.offer.?, Offer{bought, nil})
	world_use(world)
	heard = wait(world, 4)
	testing.expect_value(t, heard, [Drink_Sound]int{.Paid = 0, .Dropped = 0, .Opened = 1, .Gulped = 3})
	testing.expect(t, world.output.carried == nil && world.output.offer == nil)
}

@(test)
a_drink_waits_in_the_tray :: proc(t: ^testing.T) {
	world := customer()
	defer free(world)
	world_use(world)
	at := world.player.position
	world.player.position.y += 5
	heard := wait(world, 6)
	testing.expect_value(t, heard[.Dropped], 1)
	testing.expect(t, world.output.carried == nil)
	world.player.position = at
	_ = wait(world, 1)
	testing.expect(t, world.output.carried != nil)
	world_restart(world)
	_ = wait(world, .1)
	testing.expect(t, world.output.carried == nil)
}

// Shares must not jump from one frame to the next, or the drink would.
@(test)
drinks_move_smoothly :: proc(t: ^testing.T) {
	world := customer()
	defer free(world)
	world_use(world)
	last: Carried
	for frame in 0 ..< 60 * 7 {
		if world.purchase.stage == .Held {
			world_use(world)
		}
		world_update(world, FRAME, f64(frame) * FRAME)
		now := world.output.carried.? or_else {taken = last.taken}
		testing.expect(t, abs(now.raised - last.raised) < .06 && abs(now.sipping - last.sipping) < .06)
		testing.expect(t, now.taken - last.taken < .06)
		last = now
	}
}
