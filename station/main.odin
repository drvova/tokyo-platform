#+build js
/*
The site: starts everything else, and passes on what the visitor does.

Whatever has to show without this program, such as that it could not load, is in index.html.
*/
package station

import "../art"
import "../model"
import "../render"
import "../render/screen"
import "../sim"
import "../ui"
import "../web"

@(private)
Station :: struct {
	using elements: Elements,
	world:          sim.World,
	limits:         render.Limits,
	avatar:         Avatar,
	shape_request:  int, // How many PLY files have been dropped.
	camera:         Camera,
	is_phone:       bool,
	webgl:          bool,
	is_building:    bool, // Or done with that.
	is_built:       bool,
	is_ready:       bool, // For the visitor.
	is_lost:        bool, // The GPU went away before that.
	is_helping:     bool, // With the controls.
	shows_perf:     bool,
	mirrors:        bool, // Whether the water reflects the station drawn again from below.
	starts_later:   bool, // In 2126.
	fov:            f64, // Vertical, in degrees.
}

@(private)
s: Station

main :: proc() {
	location := web.get(web.global, "location")
	parameters := web.construct("URLSearchParams", web.get(location, "search"))
	is_set :: proc(parameters: web.Value, name: string, to := "1") -> bool {
		return web.text(web.ask(parameters, "get", name)) == to
	}
	s.is_phone = is_set(parameters, "mobile") || is_touched()
	s.starts_later = is_set(parameters, "year", "2126")
	s.shows_perf = is_set(parameters, "perf")
	sim.world_init(&s.world)
	page_init()

	if s.is_phone {
		s.limits += {.Memory}
	}
	if is_set(parameters, "nobc") {
		s.limits += {.Blocks}
	}
	// Both renderers upload the paving mask during initialization.
	art.load_photos(nil, start_renderer, proc(_: rawptr, error: web.Value) {
		web.warn("Cannot load station artwork", error)
		fail(.Mistake)
	})
}

@(private="file")
start_renderer :: proc(_: rawptr, _: web.Value) {
	if !web.get_bool(web.global, "hasWebGPU") {
		start_webgl()
		return
	}
	render.init(s.limits, {
		progress = proc(share: f32) {
			show_progress(2 + 36 * f64(share))
		},
		ready    = prepare,
		failed   = proc(failure: render.Failure, message: string) {
			if failure == .Unavailable && !s.is_building {
				web.call(web.get(web.global, "console"), "warn", message)
				start_webgl()
				return
			}
			web.call(web.get(web.global, "console"), "error", message)
			if !s.is_ready && (failure != .Mistake || !s.is_building) {
				fail(failure)
			}
		},
	})
}

@(private="file")
start_webgl :: proc() {
	if !web.ask_bool(web.global, "startWebGL", s.canvas) {
		fail(.Unavailable)
		return
	}
	web.listen(s.canvas, "webglcontextlost", proc(_: rawptr, _: web.Value) {
		fail(.Lost)
	})
	s.webgl = true
	set_class(s.body, "webgl", true)
	render.webgl_init(prepare, proc() {fail(.Mistake)})
}

// A phone or tablet, going by its pointer or its name.
@(private="file")
is_touched :: proc() -> bool {
	if web.get_bool(web.ask(web.global, "matchMedia", "(pointer: coarse)"), "matches") {
		return true
	}
	names := web.construct("RegExp", "Mobi|Android|iPhone|iPad|iPod", "i")
	return web.ask_bool(names, "test", web.get(web.get(web.global, "navigator"), "userAgent"))
}

// The renderer is ready to build.
@(private="file")
prepare :: proc() {
	s.is_building = true
	if !s.webgl {
		avatar_init()
	}
	build()
}

// Return control to the browser between batches, so that input and the loading sign can
// update.
@(private="file")
build :: proc() {
	share := render.build(f32(s.world.timeline.nose), proc(o: model.Obstacle) {
		added := append(&s.world.obstacles, sim.Obstacle{o.x, o.z, o.half_width, o.half_depth, o.height, o.base})
		assert(added == 1, "Too many obstacles")
	}, s.webgl)
	show_progress(38 + 48 * f64(share))
	if share < 1 {
		web.wait(0, proc(_: rawptr, _: web.Value) {
			build()
		})
		return
	}
	s.is_built = true
	if s.webgl {
		// Release the scene builder before decoding VRM images on smaller devices.
		avatar_init()
		return
	}
	rehearse()
}

// Draw both years before the first crossing, while the loading sign still covers the
// canvas. Waits for the first avatar, which calls this again.
@(private)
rehearse :: proc() {
	if !s.is_built || !s.avatar.has_loaded {
		return
	}
	if !s.webgl {
		perf_init()
	}
	controls_init()
	if s.starts_later {
		sim.timeline_travel(&s.world.timeline)
	}
	if s.webgl {
		s.world.timeline.age = 1 if s.starts_later else 0
		open()
		return
	}
	fit_window()
	s.world.timeline.age = .5
	draw(0)
	render.settle(proc() {
		show_progress(94)
		s.world.timeline.age = 1 if s.starts_later else 0
		// Later frames compare their motion with the one before.
		draw(0)
		render.settle(open)
	})
}

@(private="file")
open :: proc() {
	if s.is_lost {
		return
	}
	// The window may have changed in the meantime.
	fit_window()
	on_resize :: proc(_: rawptr, _: web.Value) {
		fit_window()
	}
	web.listen(web.global, "resize", on_resize)
	if viewport := web.get(web.global, "visualViewport"); viewport != nil {
		web.listen(viewport, "resize", on_resize)
	}
	// WebGPU already primed its temporal history in rehearse. Start WebGL on
	// the same jitter sample with a previous frame at the initial camera.
	if s.webgl {
		draw(0)
	}
	frame(web.now())
	show_progress(100)
	s.is_ready = true
	page_ready()
}

@(private)
fit_window :: proc() {
	width, height: f64
	if viewport := web.get(web.global, "visualViewport"); viewport != nil {
		width, height = web.get_number(viewport, "width"), web.get_number(viewport, "height")
	} else {
		width, height = web.get_number(web.global, "innerWidth"), web.get_number(web.global, "innerHeight")
	}
	if s.webgl {
		fit := screen.fit({width, height}, web.get_number(web.global, "devicePixelRatio"), chosen_ratio(), s.is_phone)
		s.fov = fit.fov
		render.webgl_fit(fit)
		return
	}
	s.fov = render.fit_window(width, height, web.get_number(web.global, "devicePixelRatio"), chosen_ratio())
}

// `now` is in milliseconds.
@(private="file")
frame :: proc(now: f64) {
	if s.is_lost {
		return
	}
	if !web.get_bool(web.get(web.global, "document"), "hidden") {
		dt := sim.world_advance(&s.world, now)
		t := &s.world.timeline
		o := &s.world.output
		goods := ui.Goods{offer = o.offer, seat = o.seat_offer, fixture = o.fixture_offer, card = o.card, keep = o.keep, is_aimed = !o.stream}
		if o.can_drink {
			goods.drink = o.carried.?.drink
		}
		show(ui.display(t.time, t.age, t.future, goods))
		if !s.webgl {
			render.perf_begin(now)
		}
		draw(dt)
		if !s.webgl {
			render.perf_end(now, used_memory(), t.age >= .5)
		}
	}
	web.call(web.global, "requestAnimationFrame", web.listener(proc(_: rawptr, now: web.Value) {
		frame(web.number(now))
	}))
}

@(private="file")
draw :: proc(dt: f64) {
	walk(dt)
	t, o := &s.world.timeline, &s.world.output
	render.set_eclipse(f32(t.seconds), f32(t.night), f32(t.disk), f32(t.impact_z))
	render.walk_to({f32(o.x), f32(o.y), f32(o.z)}, f32(dt))
	if s.webgl {
		camera := render.webgl_pose({o.camera_x, o.camera_y + o.shake_y, o.camera_z},
		                            o.camera_yaw + o.shake_yaw, o.camera_pitch + o.shake_pitch, o.camera_roll + o.shake_roll, t.age, t.time, t.nose, s.mirrors)
		web.call(web.global, "drawWebGL", o.camera_x, o.camera_y + o.shake_y, o.camera_z, camera[:],
		         model.TRAIN_X, t.nose, t.age, t.night, t.time, s.mirrors, t.seconds, t.disk, t.impact_z, o.motion, t.train_speed)
		return
	}
	render.use_mirrors(s.mirrors)
	render.draw_frame(
		f32(o.camera_x),
		f32(o.camera_y + o.shake_y),
		f32(o.camera_z),
		f32(o.camera_yaw + o.shake_yaw),
		f32(o.camera_pitch + o.shake_pitch),
		f32(o.camera_roll + o.shake_roll),
		f32(t.time),
		f32(o.motion),
		f32(t.nose),
		f32(t.train_speed),
		f32(t.age),
		f32(t.dust_time),
	)
}
