/*
Deterministic half of the walk: the timetable, the player's movement and
stride, collision, the camera, and what keys and pointers do to them. The page
passes on its events and draws the result.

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

// Moves the timetable on to the frame of `now`, in milliseconds. Returns the seconds since
// the one before.
@(export)
sim_advance :: proc "c" (now: f64) -> f64 {
	dt := timeline_tick(&world.timeline, now)
	// Hold the crossing while leaving stream mode, too.
	streaming := world.output.stream || world.output.blend > 0
	timeline_advance(&world.timeline, dt, world.output.z, streaming)
	return dt
}

// Moves the player and the camera. `fov` is vertical, in degrees.
@(export)
sim_update :: proc "c" (dt, fov: f64) {
	world.input = controls_read(world.controls, fov)
	world_update(&world, dt, world.timeline.time)
}

@(export)
sim_restart :: proc "c" () {
	world_restart(&world)
}

// Let go of the keys.
@(export)
sim_halt :: proc "c" () {
	world_halt(&world)
}

@(export)
sim_next_mode :: proc "c" () {
	world_next_mode(&world)
}

@(export)
sim_key_press :: proc "c" (key: Key) -> Action {
	return key_press(&world, key)
}

@(export)
sim_key_release :: proc "c" (key: Key) {
	key_release(&world, key)
}

// Returns whether the player crouches until the next time.
@(export)
sim_toggle_crouch :: proc "c" () -> bool {
	world.controls.crouch_toggle = !world.controls.crouch_toggle
	return world.controls.crouch_toggle
}

@(export)
sim_pointer_press :: proc "c" (id: i32, kind: Pointer_Kind, primary: bool, x, y: f64) -> Reactions {
	return pointer_press(&world, id, kind, primary, {x, y})
}

// `height` is that of the canvas.
@(export)
sim_pointer_move :: proc "c" (id: i32, x, y, height: f64) {
	pointer_move(&world, id, {x, y}, height)
}

@(export)
sim_pointer_release :: proc "c" (id: i32) {
	pointer_release(&world, id)
}

// Let go of the mouse, the stick and whatever else looks around. Returns the pointer that
// did, or -1.
@(export)
sim_drop_pointers :: proc "c" () -> i32 {
	return controls_drop_pointers(&world.controls)
}

@(export)
sim_mouse_move :: proc "c" (dx, dy: f64, locked: bool) {
	mouse_move(&world, {dx, dy}, locked)
}

@(export)
sim_mouse_release :: proc "c" () {
	world.controls.is_dragging = false
}

@(export)
sim_stick_press :: proc "c" (id: i32) -> bool {
	return stick_press(&world.controls, id)
}

// Moves the stick if the pointer has it. `x` and `y` are from its middle, and one at its
// rim. Returns where the knob is, or nil. The result is valid until the next call.
@(export)
sim_stick_move :: proc "c" (id: i32, x, y: f64) -> ^[2]f64 {
	@(static) knob: [2]f64
	if world.controls.stick_pointer != id {
		return nil
	}
	knob = stick_move(&world.controls, {x, y})
	return &knob
}

// Returns whether the pointer had the stick.
@(export)
sim_stick_release :: proc "c" (id: i32) -> bool {
	if world.controls.stick_pointer != id {
		return false
	}
	stick_release(&world.controls)
	return true
}

@(export)
sim_wheel :: proc "c" (delta: f64) {
	chase_wheel(&world.chase, delta)
}

// Return the stream camera to the front of the avatar.
@(export)
sim_front :: proc "c" () {
	if world.chase.mode == .Stream {
		world.chase.orbit = {}
	}
}
