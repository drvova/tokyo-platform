#+build js
package station

// What scripts/profile.mjs and scripts/return.mjs measure and film with. Only in builds
// with `-define:BENCH=true`, see `npm run bench`.

@(require) import "../render"
@(require) import "../render/puppet"
@(require) import "../render/webcam"
@(require) import "../web"
@(require) import "base:runtime"

when #config(BENCH, false) {
	@(private="file")
	View :: struct {
		x, z, yaw, pitch, nose, age: f64,
		shows_avatar:                bool,
	}

	@(private="file")
	view: View

	// Hold the station still in this view, for `bench_draw`.
	@(export)
	bench_view :: proc "c" (x, z, yaw, pitch, nose, age: f64, mirrors, shows_avatar: bool) {
		context = runtime.default_context()
		view = {x, z, yaw, pitch, nose, age, shows_avatar}
		render.set_eclipse(-1, 0, 0, 0)
		render.use_mirrors(mirrors)
	}

	// Draw it as if walking on for `i` frames. The avatar jumps there with the first one.
	@(export)
	bench_draw :: proc "c" (i: f64, is_first: bool) {
		context = runtime.default_context()
		defer free_all(context.temp_allocator)
		SPEED :: 14.85
		time := 9.55 + i / 60
		o, c := &s.world.output, &s.world.steps
		nobody: webcam.Webcam
		render.move_avatar(
			puppet.Motion{
				time     = time,
				dt       = 1. / 60,
				position = {o.x, o.y, o.z},
				yaw      = o.facing,
				steps    = {c.cycle, c.stride, c.weight, c.run, c.turn, c.pivot, c.direction, c.lateral, c.forward, c.heading},
			},
			1 if view.shows_avatar else 0,
			is_first,
			0,
			{},
			&nobody,
		)
		render.draw_frame(
			f32(view.x),
			1.564,
			f32(view.z - i * .022),
			f32(view.yaw + i * .0017),
			f32(view.pitch),
			0,
			f32(time),
			0,
			f32(view.nose + i * SPEED / 60),
			SPEED,
			f32(view.age),
			f32(time),
		)
	}

	// Calls `settled` of the page once the GPU has done all of that.
	@(export)
	bench_settle :: proc "c" () {
		context = runtime.default_context()
		render.settle(proc() {
			web.call(web.global, "settled")
		})
	}

	@(export)
	bench_time :: proc "c" (enabled: bool) {
		context = runtime.default_context()
		render.time_frames(enabled)
	}

	@(export)
	bench_stats :: proc "c" () -> ^render.Stats {
		context = runtime.default_context()
		@(static) stats: render.Stats
		stats = render.last_stats()
		return &stats
	}

	// Where the train is in its timetable.
	@(export)
	bench_train :: proc "c" (seconds: f64) {
		s.world.timeline.rail_seconds = seconds
	}

	@(export)
	bench_nose :: proc "c" () -> f64 {
		return s.world.timeline.nose
	}

	@(export)
	bench_age :: proc "c" () -> f64 {
		return s.world.timeline.age
	}
}
