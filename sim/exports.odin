/*
Deterministic half of the walk: the timetable, the player's movement and
stride, collision, and the camera. The page supplies input and draws the result.

State lives in one static `World`. Nothing here allocates, so the page can keep
views of the shared structs for as long as the module lives. `sim_field`
describes their layout, which keeps field order private to this package.
*/
package sim

import "base:runtime"
import "core:reflect"

@(private)
world: World

@(private)
Shared :: enum i32 {
	Timeline,
	Steps,
	Input,
	Output,
}

@(private)
Shared_Field :: struct {
	name:    string,
	address: rawptr,
	boolean: b32,
}

@(private)
Moments :: struct {
	reveal, collapse, duration: f64,
}

@(init, private)
start :: proc "contextless" () {
	world_init(&world)
}

main :: proc() {}

// Describes field `index` of a shared struct, or returns nil past the last one.
// The result is valid until the next call.
@(export)
sim_field :: proc "c" (shared: Shared, index: i32) -> ^Shared_Field {
	context = runtime.default_context()
	@(static) result: Shared_Field
	base: any
	switch shared {
	case .Timeline: base = world.timeline
	case .Steps:    base = world.steps
	case .Input:    base = world.input
	case .Output:   base = world.output
	}
	field := reflect.struct_field_at(base.id, int(index))
	if field.type == nil {
		return nil
	}
	result = {
		name    = field.name,
		address = rawptr(uintptr(base.data) + field.offset),
		boolean = field.type.id == bool,
	}
	return &result
}

@(export)
sim_moments :: proc "c" () -> ^Moments {
	@(static, rodata) moments := Moments{REVEAL, COLLAPSE, DURATION}
	return &moments
}

// Returns false when there is no room for another obstacle.
@(export)
sim_add_obstacle :: proc "c" (x, z, w, d, height: f64) -> bool {
	return append(&world.obstacles, Obstacle{x, z, w, d, height}) == 1
}

@(export)
sim_travel :: proc "c" () {
	timeline_travel(&world.timeline)
}

@(export)
sim_advance :: proc "c" (dt, nose, viewer_z: f64, streaming: bool) {
	timeline_advance(&world.timeline, dt, nose, viewer_z, streaming)
}

@(export)
sim_update :: proc "c" (dt, time: f64) {
	world_update(&world, dt, time)
}

@(export)
sim_restart :: proc "c" () {
	world_restart(&world)
}

@(export)
sim_halt :: proc "c" () {
	player_halt(&world)
}

@(export)
sim_release_heading :: proc "c" () {
	player_release_heading(&world)
}

@(export)
sim_look :: proc "c" (dx, dy: f64) {
	player_look(&world, dx, dy)
}

@(export)
sim_next_mode :: proc "c" (moving: bool) {
	world_next_mode(&world, moving)
}

@(export)
sim_wheel :: proc "c" (delta: f64) {
	chase_wheel(&world.chase, delta)
}

@(export)
sim_orbit :: proc "c" (yaw, pitch: f64) {
	chase_orbit(&world.chase, yaw, pitch)
}

// Return the stream camera to the front of the avatar.
@(export)
sim_front :: proc "c" () {
	world.chase.orbit = {}
}
