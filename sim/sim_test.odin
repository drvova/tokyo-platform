#+build !js
package sim

import "core:math"
import "core:testing"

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
		// The nose passes the viewer after about 12 s of the timetable.
		timeline_advance(&timeline, FRAME, -180 + 14.85 * timeline.rail_seconds, 0, false)
		crossings += int(before < 0 && timeline.seconds >= 0)
		testing.expect(t, timeline.rate >= 0 && timeline.night >= 0 && timeline.night <= 1)
	}
	testing.expect_value(t, crossings, 1)
	testing.expect_value(t, timeline.age, 1)
	testing.expect_value(t, timeline.seconds, -1)
}

@(test)
travelling_by_hand_prevents_the_crossing :: proc(t: ^testing.T) {
	timeline: Timeline
	timeline_init(&timeline)
	timeline_restart(&timeline)
	timeline_travel(&timeline)
	timeline_travel(&timeline)
	for _ in 0 ..< 60 * 30 {
		timeline_advance(&timeline, FRAME, 0, 0, false)
		testing.expect_value(t, timeline.seconds, -1)
	}
	testing.expect_value(t, timeline.age, 0)
}

@(test)
player_stays_out_of_obstacles :: proc(t: ^testing.T) {
	world := new(World)
	defer free(world)
	world_init(world)
	box := Obstacle{2.36, 7, 0.4, 0.4, 2}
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
	wall := []Obstacle{{0, -2, 3, 0.5, 4}}
	towards := Ray{{0, 1, 0}, {0, 0, -1}}
	away := Ray{{0, 1, 0}, {0, 0, 1}}
	testing.expect(t, abs(available_distance(wall, towards, 4) - (1.5 - 0.09)) < 1e-12)
	testing.expect(t, available_distance(wall, away, 4) > 50)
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
