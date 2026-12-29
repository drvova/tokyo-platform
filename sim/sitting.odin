package sim

import "core:math"

import "../benches"

// How far lower the eyes of somebody who sits are.
@(private)
SEATED_DROP :: .4

@(private)
Sitting :: struct {
	stage:    enum {
		None,
		Coming, // To the seat, and turning around before it.
		Lowering,
		Seated,
		Rising,
	},
	seat:     benches.Seat,
	age:      f64, // Of the stage, in seconds.
	lowered:  f64, // From 0 for standing to 1.
	// The movement keys have been up since, so that pressing them means to leave.
	is_quiet: bool,
}

// What somebody can do about the seat that they look at, or are on. The way there is clear only
// from before a bench.
@(private, require_results)
seat_aim :: proc "contextless" (w: ^World) -> (seat: benches.Seat, offer: benches.Offer) {
	REACH :: 1.3
	p := &w.player
	#partial switch w.sitting.stage {
	case .None:
	case .Seated: return w.sitting.seat, .Rise
	case:         return
	}
	if p.height != 0 || w.purchase.touch != nil || is_at_tray(w) || is_keeping(w.purchase) {
		return
	}
	from, direction := sight(w)
	nearest := math.INF_F64
	for _, bench in benches.places {
		for i in 0 ..< 2 * benches.SEATS {
			s := benches.Seat{bench, i / 2, 1 if i % 2 == 1 else -1}
			front := benches.front_of(s)
			if s.side * p.position.x < benches.HALF_DEPTH || !is_near(p^, {front.x, 0, front.y}, REACH) || is_gone(w.timeline, s) || is_occupied(w, s) {
				continue
			}
			low, high := benches.room_of(s)
			if distance := ray_box({from, direction}, {low, high}); distance < nearest {
				nearest, seat, offer = distance, s, .Sit
			}
		}
	}
	return
}

@(private, require_results)
is_gone :: proc "contextless" (t: Timeline, seat: benches.Seat) -> bool {
	return t.age >= .5 && benches.is_missing(seat)
}

@(private)
sit_stage :: proc "contextless" (s: ^Sitting, stage: type_of(Sitting{}.stage)) {
	s.stage, s.age = stage, 0
}

// Go to a place close by without turning there. Returns how far it still is, and how far they got.
@(private, require_results)
walk_to :: proc "contextless" (w: ^World, place: [2]f64, dt: f64) -> (distance, traveled: f64) {
	p := &w.player
	to := place - p.position
	distance = math.hypot(to.x, to.y)
	// Slows down for the last steps.
	speed := min(.8 * WALK_SPEED, 5 * distance)
	p.velocity += (to * (speed / max(distance, 1e-9)) - p.velocity) * (1 - math.exp(-12 * dt))
	last := p.position
	p.position = constrain(w.obstacles[:], p.position + p.velocity * dt, p.height)
	step := p.position - last
	traveled = math.hypot(step.x, step.y)
	if traveled > .00001 {
		w.steps.direction = math.atan2(step.x, step.y) - (p.facing + math.PI)
	}
	return
}

// Walk to the seat and sit, or get up. Takes the place of `walk` and returns the same.
@(private, require_results)
sit :: proc "contextless" (w: ^World, dt: f64, wants_away: bool) -> (rotation, traveled: f64) {
	LOWERS_IN, RISES_IN :: .85, .7
	// Something else must be in the way after this long.
	LONGEST_WAY :: 3
	p, s := &w.player, &w.sitting
	s.age += dt
	s.is_quiet ||= !wants_away
	leaves := wants_away && s.is_quiet
	facing := -s.seat.side * math.PI / 2
	turn := 0.0
	switch s.stage {
	case .None:
	case .Coming:
		if leaves || s.age > LONGEST_WAY {
			sit_stage(s, .None)
			break
		}
		distance: f64
		distance, traveled = walk_to(w, benches.front_of(s.seat), dt)
		turn = wrap_angle(facing - p.facing)
		if distance < .02 && abs(turn) < .06 {
			sit_stage(s, .Lowering)
		}
	case .Lowering:
		turn = wrap_angle(facing - p.facing)
		p.velocity = 0
		s.lowered = min(s.lowered + dt / LOWERS_IN, 1)
		if leaves {
			sit_stage(s, .Rising)
		} else if s.lowered == 1 {
			sit_stage(s, .Seated)
		}
	case .Seated:
		if leaves || is_gone(w.timeline, s.seat) {
			sit_stage(s, .Rising)
		}
	case .Rising:
		s.lowered = max(s.lowered - dt / RISES_IN, 0)
		if s.lowered == 0 {
			sit_stage(s, .None)
		}
	}
	// Whoever sits down looks away from the bench, and up from its seat.
	OUTLOOK :: -.12
	rotation = turn_around(w, dt, turn, facing, OUTLOOK if s.stage == .Coming || s.stage == .Lowering else nil)
	return
}

// Turn on the spot by up to `turn`, to face `facing`. In first person, the view goes there as well, at
// the pitch `outlook` if there is one. Returns how far the body turns.
@(private, require_results)
turn_around :: proc "contextless" (w: ^World, dt, turn, facing: f64, outlook: Maybe(f64)) -> (rotation: f64) {
	p, turn := &w.player, turn
	if w.chase.mode == .Stream {
		// The lens goes around with them.
		SLOW :: .25
		turn = clamp(turn, -SLOW, SLOW)
	}
	rotation = steps_steer(&w.steps, dt, turn)
	p.facing += rotation
	if pitch, ok := outlook.?; ok && w.chase.mode == .First_Person {
		p.aim += wrap_angle(facing - p.aim) * (1 - math.exp(-4 * dt))
		p.tilt = damp(p.tilt, pitch, 3, dt)
	}
	return
}
