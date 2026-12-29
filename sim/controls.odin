package sim

import "core:math"

// The keys that do something.
Key :: enum {
	W, A, S, D,
	Shift_Left, Shift_Right,
	C, E, G, Q,
	Up, Down, Left, Right,
	F, H, M, N, P, R, T, V,
	Escape,
}

@(private)
MOVEMENT :: bit_set[Key]{.W, .A, .S, .D}
@(private)
RUNNING  :: bit_set[Key]{.Shift_Left, .Shift_Right}
// Not while streaming.
@(private)
WALKING  :: bit_set[Key]{.C, .Up, .Down, .Left, .Right}

// What to do about a key.
Action :: enum {
	Ignore,
	Hold, // The key is held from now on.
	Toggle_Reflections,
	Toggle_Help,
	Toggle_Mute,
	Toggle_Stats,
	Travel,
	Let_Go, // Of everything, including the mouse.
	Next_Mode,
	Center_Face,
	Use, // What a machine offers.
	Drink,
	Keep, // Leave it, or take it up again.
	Restart,
}

// What to do about a pointer that is pressed.
Reaction :: enum {
	Begin, // The walk, or go on with it.
	Focus, // The canvas.
	Capture, // The pointer, to follow it beyond the canvas.
	Lock, // The mouse, where the browser allows it.
}
Reactions :: bit_set[Reaction]

Pointer_Kind :: enum {
	Mouse,
	Touch,
	Pen,
}

// A pointer that looks around while it is pressed.
@(private)
Look_Pointer :: struct {
	id:   i32,
	last: [2]f64,
}

Controls :: struct {
	held:          bit_set[Key],
	crouch_toggle: bool,
	is_dragging:   bool, // With a mouse that is not locked.
	look:          Maybe(Look_Pointer),
	stick_pointer: Maybe(i32),
	stick:         [2]f64, // Right and forward, up to one.
}

@(require_results)
controls_read :: proc "contextless" (c: Controls, fov: f64) -> Input {
	axis :: proc "contextless" (c: Controls, plus, minus: Key) -> f64 {
		return f64(int(plus in c.held) - int(minus in c.held))
	}
	return {
		strafe  = axis(c, .D, .A) + c.stick.x,
		forward = axis(c, .W, .S) + c.stick.y,
		look_x  = axis(c, .Right, .Left),
		look_y  = axis(c, .Down, .Up),
		fov     = fov,
		run     = c.held & RUNNING != {} || math.hypot(c.stick.x, c.stick.y) > 0.85,
		crouch  = c.crouch_toggle || .C in c.held,
	}
}

key_press :: proc "contextless" (w: ^World, key: Key) -> Action {
	streaming := w.chase.mode == .Stream
	#partial switch key {
	case .F:      return .Toggle_Reflections
	case .H:      return .Toggle_Help
	case .M:      return .Toggle_Mute
	case .P:      return .Toggle_Stats
	case .T:      return .Travel
	case .Escape: return .Let_Go
	case .V:      return .Next_Mode
	case .N:      return .Center_Face if streaming else .Ignore
	case .E:      return .Use
	case .G:      return .Keep
	case .Q:      return .Drink
	case .R:      return .Restart if !streaming else .Ignore
	}
	if key in WALKING && streaming {
		return .Ignore
	}
	if key in MOVEMENT {
		player_release_heading(w)
	}
	w.controls.held += {key}
	return .Hold
}

key_release :: proc "contextless" (w: ^World, key: Key) {
	if key in w.controls.held & MOVEMENT {
		player_release_heading(w)
	}
	w.controls.held -= {key}
}

// A pointer is pressed on the canvas.
pointer_press :: proc "contextless" (w: ^World, id: i32, kind: Pointer_Kind, is_primary: bool, at: [2]f64) -> (reactions: Reactions) {
	c := &w.controls
	streaming := w.chase.mode == .Stream
	switch {
	case streaming:
		if kind != .Mouse || !is_primary {
			return
		}
		reactions = {.Focus}
	case kind == .Touch:
		reactions = {.Begin}
	case:
		if !is_primary {
			return
		}
		c.is_dragging = true
		return {.Begin, .Focus, .Lock}
	}
	if c.look == nil {
		c.look = Look_Pointer{id, at}
		reactions += {.Capture}
	}
	return
}

// `height` is that of the canvas, in the unit of `at`.
pointer_move :: proc "contextless" (w: ^World, id: i32, at: [2]f64, height: f64) {
	look, ok := &w.controls.look.?
	if !ok || look.id != id {
		return
	}
	delta := at - look.last
	look.last = at
	if w.chase.mode == .Stream {
		delta *= math.PI / height
		chase_orbit(&w.chase, delta.x, delta.y)
	} else {
		TOUCH :: 1.45
		player_look(w, delta.x * TOUCH, delta.y * TOUCH)
	}
}

pointer_release :: proc "contextless" (w: ^World, id: i32) {
	if look, ok := w.controls.look.?; ok && look.id == id {
		w.controls.look = nil
	}
}

mouse_move :: proc "contextless" (w: ^World, delta: [2]f64, is_locked: bool) {
	if w.chase.mode != .Stream && (is_locked || w.controls.is_dragging) {
		player_look(w, delta.x, delta.y)
	}
}

// Returns whether the pointer has the stick now.
stick_press :: proc "contextless" (c: ^Controls, id: i32) -> bool {
	if c.stick_pointer != nil {
		return false
	}
	c.stick_pointer = id
	return true
}

// `offset` is from the middle of the stick, with Y down, and one at its rim. Returns where
// the knob is.
stick_move :: proc "contextless" (c: ^Controls, offset: [2]f64) -> (knob: [2]f64) {
	DEAD_ZONE :: 0.08
	distance := math.hypot(offset.x, offset.y)
	knob = offset / max(1, distance)
	c.stick = 0
	if tilt := min(1, distance); tilt >= DEAD_ZONE {
		c.stick = {offset.x, -offset.y} / distance * ((tilt - DEAD_ZONE) / (1 - DEAD_ZONE))
	}
	return
}

stick_release :: proc "contextless" (c: ^Controls) {
	c.stick_pointer = nil
	c.stick = 0
}

// Returns the pointer that was looking around, or -1.
controls_drop_pointers :: proc "contextless" (c: ^Controls) -> i32 {
	look := c.look.? or_else {id = -1}
	c.is_dragging = false
	c.look = nil
	stick_release(c)
	return look.id
}
