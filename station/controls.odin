#+build js
package station

// Keys, the mouse, fingers and buttons, and the walk they lead to.

import "../audio"
import "../render"
import "../render/puppet"
import "../sim"
import "../ui"
import "../vending"
import "../web"
import "core:fmt"
import "core:math/linalg"
import "core:strings"

// The `code` of each in keyboard events.
@(private="file", rodata)
key_codes := [sim.Key]string {
	.W           = "KeyW",
	.A           = "KeyA",
	.S           = "KeyS",
	.D           = "KeyD",
	.Shift_Left  = "ShiftLeft",
	.Shift_Right = "ShiftRight",
	.C           = "KeyC",
	.E           = "KeyE",
	.Q           = "KeyQ",
	.Up          = "ArrowUp",
	.Down        = "ArrowDown",
	.Left        = "ArrowLeft",
	.Right       = "ArrowRight",
	.F           = "KeyF",
	.G           = "KeyG",
	.H           = "KeyH",
	.M           = "KeyM",
	.N           = "KeyN",
	.P           = "KeyP",
	.R           = "KeyR",
	.T           = "KeyT",
	.V           = "KeyV",
	.Escape      = "Escape",
}

@(private)
controls_init :: proc() {
	web.listen(web.global, "keydown", on_key_down)
	web.listen(web.global, "keyup", proc(_: rawptr, event: web.Value) {
		if key, ok := key_of(event); ok {
			sim.key_release(&s.world, key)
		}
	})
	web.listen(web.global, "blur", proc(_: rawptr, _: web.Value) {
		let_go()
		audio.suspend()
	})
	web.listen(web.global, "focus", proc(_: rawptr, _: web.Value) {
		if s.world.timeline.running {
			hear()
		}
	})
	web.listen(web.global, "pagehide", proc(_: rawptr, _: web.Value) {
		if s.world.output.stream {
			next_mode()
		}
	})
	web.listen(s.document, "pointerlockchange", on_lock)

	web.listen(web.global, "pointerup", proc(_: rawptr, _: web.Value) {
		s.world.controls.is_dragging = false
	})
	web.listen(web.global, "mousemove", proc(_: rawptr, event: web.Value) {
		delta := [2]f64{web.get_number(event, "movementX"), web.get_number(event, "movementY")}
		sim.mouse_move(&s.world, delta, is_locked())
	})
	web.listen(s.canvas, "pointerdown", on_press)
	web.listen(s.canvas, "pointermove", proc(_: rawptr, event: web.Value) {
		sim.pointer_move(&s.world, pointer_of(event), position_of(event), web.get_number(s.canvas, "clientHeight"))
	})
	for name in ([?]string{"pointerup", "pointercancel", "lostpointercapture"}) {
		web.listen(s.canvas, name, proc(_: rawptr, event: web.Value) {
			sim.pointer_release(&s.world, pointer_of(event))
		})
	}
	web.listen(s.canvas, "wheel", proc(_: rawptr, event: web.Value) {
		web.call(event, "preventDefault")
		sim.chase_wheel(&s.world.chase, web.get_number(event, "deltaY"))
	})
	// Return the stream camera to the front of the avatar.
	web.listen(s.canvas, "dblclick", proc(_: rawptr, _: web.Value) {
		if s.world.chase.mode == .Stream {
			s.world.chase.orbit = {}
		}
	})
	// iOS Safari reliably unlocks AudioContext on touchend as well as pointerdown.
	web.listen(s.canvas, "touchend", proc(_: rawptr, _: web.Value) {
		if s.world.timeline.running {
			hear()
		}
	}, passive = true)

	web.listen(s.stick, "pointerdown", on_stick_press)
	web.listen(s.stick, "pointermove", proc(_: rawptr, event: web.Value) {
		move_stick(event)
	})
	for name in ([?]string{"pointerup", "pointercancel"}) {
		web.listen(s.stick, name, proc(_: rawptr, event: web.Value) {
			if s.world.controls.stick_pointer == pointer_of(event) {
				sim.stick_release(&s.world.controls)
				rest_stick()
			}
		})
	}

	for id in ([?]string{"cross", "mobileCross", "returnHint"}) {
		on_click(web.element(id), travel)
	}
	if !s.is_phone {
		on_click(web.element("mode"), next_mode)
	}
	on_click(web.element("btnRestart"), restart)
	on_click(s.offer, use)
	on_click(s.drink, drink)
	on_click(s.keep, keep)
	on_click(s.crouch, proc() {
		begin()
		c := &s.world.controls
		c.crouch_toggle = !c.crouch_toggle
		set_attribute(s.crouch, "aria-pressed", c.crouch_toggle)
	})
	on_click(s.mute, proc() {
		begin()
		toggle_mute()
	})
}

@(private="file")
on_key_down :: proc(_: rawptr, event: web.Value) {
	if !s.is_ready ||
	   web.get_bool(event, "metaKey") ||
	   web.get_bool(event, "ctrlKey") ||
	   web.get_bool(event, "altKey") ||
	   web.get_bool(event, "repeat") {
		return
	}
	// The arrows choose there.
	if web.get_text(web.get(event, "target"), "tagName") == "SELECT" && strings.has_prefix(web.get_text(event, "code"), "Arrow") {
		return
	}
	key, ok := key_of(event)
	if !ok {
		return
	}
	switch sim.key_press(&s.world, key) {
	case .Ignore:
	case .Hold:
		web.call(event, "preventDefault")
		begin()
	case .Toggle_Reflections: toggle_reflections()
	case .Toggle_Help:        help(!s.is_helping)
	case .Toggle_Mute:        toggle_mute()
	case .Toggle_Stats:       toggle_perf()
	case .Travel:
		web.call(event, "preventDefault")
		travel()
	case .Let_Go:
		let_go()
		help(true)
	case .Next_Mode:          next_mode()
	case .Center_Face:        camera_center()
	case .Use:                use()
	case .Drink:              drink()
	case .Keep:               keep()
	case .Restart:            restart()
	}
}

@(private="file", require_results)
key_of :: proc(event: web.Value) -> (key: sim.Key, ok: bool) {
	pressed := web.get_text(event, "code")
	for code, candidate in key_codes {
		if code == pressed {
			return candidate, true
		}
	}
	return
}

@(private="file", require_results)
pointer_of :: proc(event: web.Value) -> i32 {
	return i32(web.get_number(event, "pointerId"))
}

@(private="file", require_results)
position_of :: proc(event: web.Value) -> [2]f64 {
	return {web.get_number(event, "clientX"), web.get_number(event, "clientY")}
}

@(private="file", require_results)
is_locked :: proc() -> bool {
	return web.ask_bool(s.canvas, "isSameNode", web.get(s.document, "pointerLockElement"))
}

@(private="file")
on_lock :: proc(_: rawptr, _: web.Value) {
	if s.world.output.stream || is_locked() {
		drop_pointers()
	} else {
		let_go()
	}
	if s.world.output.stream && is_locked() {
		web.call(s.document, "exitPointerLock")
	}
	help(!is_locked())
}

@(private="file")
on_press :: proc(_: rawptr, event: web.Value) {
	if !s.is_ready {
		return
	}
	kind: sim.Pointer_Kind
	switch web.get_text(event, "pointerType") {
	case "mouse": kind = .Mouse
	case "touch": kind = .Touch
	case:         kind = .Pen
	}
	id := pointer_of(event)
	was_locked := is_locked()
	reactions := sim.pointer_press(&s.world, id, kind, web.get_number(event, "button") == 0, position_of(event))
	if .Begin in reactions {
		begin()
	}
	if .Focus in reactions {
		web.call(s.canvas, "focus")
	}
	if .Capture in reactions {
		web.attempt(s.canvas, "setPointerCapture", f64(id))
	}
	if .Lock in reactions && was_locked {
		// The pointer is the middle of the picture. A click there does not make anybody get up.
		if o := &s.world.output; o.offer != nil || o.seat_offer == .Sit || o.fixture_offer != .None {
			use()
		}
	} else if .Lock in reactions {
		// Drag and arrow-key look remain usable in embedded browser windows.
		locking, ok := web.attempt(s.canvas, "requestPointerLock")
		if ok && locking != nil {
			ignore :: proc(_: rawptr, _: web.Value) {}
			web.then(locking, nil, ignore, ignore)
		}
	}
}

@(private="file")
on_stick_press :: proc(_: rawptr, event: web.Value) {
	id := pointer_of(event)
	if !s.is_ready || !sim.stick_press(&s.world.controls, id) {
		return
	}
	web.call(event, "stopPropagation")
	begin()
	set_class(s.stick, "active", true)
	web.attempt(s.stick, "setPointerCapture", f64(id))
	move_stick(event)
}

@(private="file")
move_stick :: proc(event: web.Value) {
	if s.world.controls.stick_pointer != pointer_of(event) {
		return
	}
	box := web.ask(s.stick, "getBoundingClientRect")
	size := [2]f64{web.get_number(box, "width"), web.get_number(box, "height")}
	middle := [2]f64{web.get_number(box, "left"), web.get_number(box, "top")} + size / 2
	radius := size.x * .34
	knob := sim.stick_move(&s.world.controls, (position_of(event) - middle) / radius) * radius
	web.set(web.get(s.stick_knob, "style"), "transform", fmt.tprintf("translate(%.1fpx,%.1fpx)", knob.x, knob.y))
}

@(private="file")
rest_stick :: proc() {
	set_class(s.stick, "active", false)
	web.set(web.get(s.stick_knob, "style"), "transform", "")
}

@(private="file")
drop_pointers :: proc() {
	looking := f64(sim.controls_drop_pointers(&s.world.controls))
	if web.ask_bool(s.canvas, "hasPointerCapture", looking) {
		web.call(s.canvas, "releasePointerCapture", looking)
	}
	rest_stick()
}

@(private="file")
let_go :: proc() {
	drop_pointers()
	sim.world_halt(&s.world)
}

@(private="file")
hear :: proc() {
	audio.start(s.world.timeline.age, sim.REVEAL, sim.COLLAPSE, sim.DURATION)
}

// Start the walk, or go on with it.
@(private="file")
begin :: proc() {
	s.world.timeline.running = true
	hear()
	if !s.world.output.stream {
		help(false)
	}
}

@(private="file")
restart :: proc() {
	sim.world_restart(&s.world)
	s.avatar.is_cut = true
	set_attribute(s.crouch, "aria-pressed", false)
	ui.restart()
	begin()
	let_go()
}

@(private="file")
travel :: proc() {
	remember_travel()
	if !s.world.output.stream {
		begin()
	}
	sim.timeline_travel(&s.world.timeline)
	web.call(s.canvas, "focus")
}

// Buy what the player looks at, top up the card, sit down or get up, or use what is in the toilets.
@(private="file")
use :: proc() {
	begin()
	sim.world_use(&s.world)
	web.call(s.canvas, "focus")
}

@(private="file")
drink :: proc() {
	begin()
	sim.world_drink(&s.world)
	web.call(s.canvas, "focus")
}

// Leave what is in hand, or take back what the player looks at.
@(private="file")
keep :: proc() {
	begin()
	sim.world_keep(&s.world)
	web.call(s.canvas, "focus")
}

@(private="file")
toggle_mute :: proc() {
	set_attribute(s.mute, "aria-pressed", audio.toggle_mute())
}

@(private="file")
next_mode :: proc() {
	if s.is_phone {
		return
	}
	// The stick and drags don't carry over, except between FPS and TPS.
	o := &s.world.output
	enters_third_person := o.first_person
	if !enters_third_person {
		drop_pointers()
	}
	sim.world_next_mode(&s.world)
	if s.webgl && o.stream {
		sim.world_next_mode(&s.world)
	}
	set_class(s.body, "fps", o.first_person)
	set_class(s.body, "streaming", o.stream)
	help(!is_locked() || o.stream)
	if enters_third_person || s.webgl {
		return
	}
	if o.stream {
		if is_locked() {
			web.call(s.document, "exitPointerLock")
		}
		camera_start()
	} else {
		camera_stop()
	}
}

// Move the player, whoever they are to see, and what they hear.
@(private)
walk :: proc(dt: f64) {
	w := &s.world
	t, o := &w.timeline, &w.output
	w.input = sim.controls_read(w.controls, s.fov)
	sim.world_update(w, dt, t.time)
	if o.footfall {
		wet: f32
		if !s.webgl && t.age > .5 {
			wet = render.footstep(f32(o.foot_x), f32(o.y), f32(o.foot_z), f32(t.time))
		}
		PAVING_EDGE :: 2.95
		audio.step(o.foot_speed, f64(wet), o.foot_side, abs(o.x) > PAVING_EDGE, t.age)
	}
	for sound in o.drink_sounds {
		switch sound {
		case .Paid:    audio.pay()
		case .Refused: audio.refuse()
		case .Released: audio.release_drink()
		case .Opened:  audio.open_drink(o.carried.?.drink in vending.CANS)
		case .Gulped:  audio.gulp()
		}
	}
	audio.pour(o.water.tap, o.water.flush, o.water.trickle)
	if o.zipped {
		audio.zip()
	}
	audio.update(o.x, o.z, o.view_yaw, t.nose, t.seconds, t.age, t.night)
	audio.knock_drink(o.knocks.drink, o.carried.?.drink in vending.CANS if o.carried != nil else false)
	audio.knock_flap(o.knocks.flap)
	carried: Maybe(render.Carried)
	if c, ok := o.carried.?; ok {
		carried = render.Carried{c.drink, c.left, c.turned, c.uncapped, c.lifted, c.torn, c.at, c.turn, c.loose, !o.hands.stands}
	}
	if !s.webgl {
		render.carry_drink(carried)
		kept: [vending.MOST_KEPT]render.Kept
		for k, i in o.kept {
			kept[i] = {k.drink, k.left, {.Present = k.then.at, .Future = k.late.at}, {.Present = k.then.turn, .Future = k.late.turn}}
		}
		render.keep_drinks(kept[:len(o.kept)])
		button: Maybe(render.Button)
		if b, ok := o.button.?; ok {
			button = render.Button{b.at, b.out, b.is_wide, b.pressed, b.lit, b.is_refused}
		}
		render.light_button(button)
		flap := o.flap.? or_else {}
		render.swing_flap(flap.at, flap.out, flap.angle)
		render.run_water(o.flows)
	}
	fly := puppet.Fly{
		reach = o.fly_reach,
		travel = .155 * o.unzip,
		grip = o.grip,
	}
	render.move_fly({o.x, o.y, o.z}, o.facing, o.water.trickle, fly)
	if !s.is_phone {
		camera_update()
	}
	c := &w.steps
	// The avatar looks at the lens, not at its shaking.
	lens := [3]f64{o.camera_x, o.camera_y, o.camera_z}
	render.move_avatar(
		{
			time     = t.time,
			dt       = dt,
			position = {o.x, o.y, o.z},
			ground   = sim.foothold,
			yaw      = o.facing,
			crouch   = o.crouch,
			seated   = o.seated,
			relieved = o.relieved,
			fly      = fly,
			hold     = {
				raised   = o.hands.raised,
				sipping  = o.hands.sipping,
				reaching = o.hands.reaching,
				touching = o.hands.touching,
				opening  = o.hands.opening,
				twist    = o.hands.twist,
				gripping = o.hands.gripping,
				lifting  = o.hands.lifting,
				keeps_cap = carried != nil && carried.?.uncapped > 0,
				tray     = o.hands.tray,
				stands   = o.hands.stands,
				button   = o.hands.button,
				above    = render.above_grip(carried),
				has_drink = carried != nil && carried.?.loose < 1,
				has_cap  = render.has_cap(carried),
				inside   = 1 - o.opacity,
				lens     = linalg.matrix4_from_trs_f64(lens, linalg.quaternion_from_euler_angles_f64(o.camera_yaw, o.camera_pitch, o.camera_roll, .YXZ), 1),
				side     = render.held_aside(),
			},
			steps    = {c.cycle, c.stride, c.weight, c.run, c.turn, c.pivot, c.direction, c.lateral, c.forward, c.heading},
		},
		f32(o.opacity),
		s.avatar.is_cut,
		max(0, o.blend),
		lens,
		&s.camera.sight,
	)
	s.avatar.is_cut = false
}
