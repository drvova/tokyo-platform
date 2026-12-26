#+build !js
package sim

import "core:math"
import "core:testing"

import "../stairs"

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
