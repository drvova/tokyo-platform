package sim

import "core:math"
import "core:math/linalg"

import "../restroom"
import "../stairs"

// Seconds that the water runs. A tap closes by itself.
@(private, rodata)
RUNS := [restroom.Kind]f64{.Tap = 12, .Toilet = 7, .Urinal = 4.5}
// While it dies down.
@(private)
RUNS_OUT :: .6

// How loud each kind of water is to the player, from 0 to 1.
Water_Noise :: struct {
	tap, flush, trickle: f64,
}

@(private)
Restroom :: struct {
	left:  [len(restroom.fixtures)]f64, // Seconds that the water still runs.
	visit: Visit,
}

// Of a urinal.
@(private)
Visit :: struct {
	stage:    enum {
		None,
		Coming, // To it, and turning around before it.
		Opening,
		Going,
		Closing,
	},
	fixture:  int,
	age:      f64, // Of the stage, in seconds.
	settled:  f64, // From 0 with the arms at the sides to 1 with both hands in front.
	grip:     f64,
	unzip:    f64, // Linear travel, so a cancelled opening reverses in place.
	is_quiet: bool, // The movement keys have been up since, as for `Sitting`.
}

@(private, require_results)
fixture_aim :: proc "contextless" (w: ^World) -> (fixture: int, offer: restroom.Offer) {
	REACH :: 1.35
	p, v := &w.player, w.restroom.visit
	#partial switch v.stage {
	case .None:
	case .Opening, .Going: return v.fixture, .Finish
	case:                  return
	}
	// The water has been off for long by 2126.
	if !stairs.is_beside(p.position) || p.height != stairs.FLOOR || w.timeline.age >= .5 || w.purchase.touch != nil {
		return
	}
	from, direction := sight(w)
	nearest := math.INF_F64
	for f, i in restroom.fixtures {
		if f.room * p.position.x < 0 || !is_near(p^, restroom.place(f, {0, 0, .3}), REACH) {
			continue
		}
		low, high := restroom.room_of(f)
		if distance := ray_box({from, direction}, {low, high}); distance < nearest {
			nearest, fixture = distance, i
			switch f.kind {
			case .Tap:    offer = .Close_Tap if w.restroom.left[i] > RUNS_OUT else .Open_Tap
			case .Toilet: offer = .None if w.restroom.left[i] > 0 else .Flush
			case .Urinal: offer = .Go
			}
		}
	}
	return
}

@(private)
visit_stage :: proc "contextless" (v: ^Visit, stage: type_of(Visit{}.stage)) {
	v.stage, v.age = stage, 0
}

@(private)
fixture_use :: proc "contextless" (w: ^World) {
	fixture, offer := fixture_aim(w)
	left := &w.restroom.left[fixture]
	switch offer {
	case .None:
	case .Open_Tap, .Flush:
		left^ = RUNS[restroom.fixtures[fixture].kind]
	case .Close_Tap:
		left^ = RUNS_OUT
	case .Go:
		w.restroom.visit = {fixture = fixture}
		visit_stage(&w.restroom.visit, .Coming)
		player_halt(w)
	case .Finish:
		visit_stage(&w.restroom.visit, .Closing)
	}
}

// Step up to the urinal and use it. It flushes by itself. Takes the place of `walk` and returns the
// same.
@(private, require_results)
relieve :: proc "contextless" (w: ^World, dt: f64, wants_away: bool) -> (rotation, traveled: f64) {
	SETTLES_IN, OPENS_IN, GOES_FOR, CLOSES_IN :: .55, 1.1, 7, 1.2
	LONGEST_WAY :: 3
	REACH, PULL, GRIP :: .32, .56, .2
	p, v := &w.player, &w.restroom.visit
	f := restroom.fixtures[v.fixture]
	v.age += dt
	v.is_quiet ||= !wants_away
	leaves := wants_away && v.is_quiet || w.timeline.age >= .5
	facing := restroom.out_of(f) * math.PI / 2
	turn := wrap_angle(facing - p.facing)
	settles := 1.0
	switch v.stage {
	case .None:
	case .Coming:
		settles = 0
		if leaves || v.age > LONGEST_WAY {
			visit_stage(v, .None)
			return
		}
		distance: f64
		distance, traveled = walk_to(w, restroom.front_of(f), dt)
		if distance < .03 && abs(turn) < .06 {
			visit_stage(v, .Opening)
			p.velocity = 0
		}
	case .Opening, .Going:
		if leaves {
			visit_stage(v, .Closing)
		} else if v.stage == .Opening && v.age > OPENS_IN && v.grip == 1 {
			visit_stage(v, .Going)
		} else if v.stage == .Going && v.age > GOES_FOR {
			visit_stage(v, .Closing)
		}
	case .Closing:
		if v.age > CLOSES_IN - SETTLES_IN {
			settles = 0
		}
		if v.age > CLOSES_IN && v.settled == 0 {
			visit_stage(v, .None)
			w.restroom.left[v.fixture] = RUNS[.Urinal]
		}
	}
	if v.stage == .Opening {
		v.unzip = clamp((v.age - REACH) / PULL, 0, 1)
		v.grip = clamp((v.age - REACH - PULL) / GRIP, 0, 1)
	} else if v.stage == .Closing {
		if v.grip == 0 {
			v.unzip = max(0, v.unzip - dt / .42)
		} else {
			v.grip = max(0, v.grip - dt / GRIP)
		}
	} else if v.stage == .None {
		v.unzip = 0
	}
	v.settled = clamp(v.settled + (dt if settles == 1 else -dt) / SETTLES_IN, 0, 1)
	// They look at the wall before them.
	OUTLOOK :: -.1
	rotation = turn_around(w, dt, turn, facing, OUTLOOK if v.stage == .Coming else nil)
	return
}

@(private)
restroom_update :: proc "contextless" (w: ^World, dt: f64, last: type_of(Visit{}.stage)) {
	STARTS_IN :: .25
	r, out := &w.restroom, &w.output
	out.water = {}
	for f, i in restroom.fixtures {
		left := &r.left[i]
		if w.timeline.age >= .5 {
			left^ = min(left^, RUNS_OUT)
		}
		left^ = max(left^ - dt, 0)
		flow := math.smoothstep(0.0, RUNS_OUT, left^) * math.smoothstep(0.0, STARTS_IN, RUNS[f.kind] - left^)
		out.flows[i] = flow
		at := restroom.place(f, {0, 1, .2})
		away := at - {out.camera_x, out.camera_y, out.camera_z}
		loudness := flow / (1 + .5 * linalg.length2(away))
		// Walls are in between.
		if f.room * out.x < 0 || !stairs.is_beside({out.x, out.z}) {
			loudness *= .3
		}
		if f.kind == .Tap {
			out.water.tap = max(out.water.tap, loudness)
		} else {
			out.water.flush = max(out.water.flush, loudness)
		}
	}
	v := r.visit
	if v.stage == .Going {
		out.water.trickle = 1
	}
	out.zipped = v.stage != last && (v.stage == .Opening || v.stage == .Closing)
	out.relieved = math.smoothstep(0.0, 1.0, v.settled)
	out.grip = math.smoothstep(0.0, 1.0, v.grip)
	out.unzip = math.smoothstep(0.0, 1.0, v.unzip)
	// Move past the shoulders before tilting down, and reverse that order on exit.
	weight := (1 - out.blend) * out.relieved
	forward := .16 * math.smoothstep(.55, .82, w.chase.eye) * weight
	look := math.smoothstep(.74, 1.0, w.chase.eye) * weight
	out.fly_reach = out.relieved if w.chase.eye >= .82 && out.opacity == 0 else 0
	if forward > 0 {
		s, c := math.sincos(out.facing)
		out.camera_x += forward * s
		out.camera_z += forward * c
		out.camera_pitch = math.lerp(out.camera_pitch, -1.47, look)
	}
	_, out.fixture_offer = fixture_aim(w)
	if out.offer != nil || out.seat_offer != .None {
		out.fixture_offer = .None
	}
}
