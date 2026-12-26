package sim

import "core:math"

WALK_SPEED :: 1.69
RUN_SPEED  :: 3.12

Step_Cycle :: struct {
	cycle:     f64,
	stride:    f64,
	weight:    f64,
	run:       f64,
	turn:      f64,
	pivot:     f64,
	direction: f64,
	lateral:   f64,
	forward:   f64,
	heading:   f64,
	reach:     f64, // Share of the usual stride, which stairs shorten.
	backing:   bool,
}

// Shorten the stride and the distance travelled together when walking
// across the camera. Keep the same footfall rhythm as ordinary walking.
@(require_results)
pace_scale :: proc "contextless" (lateral: f64) -> f64 {
	return 1 - 0.32 * lateral * lateral
}

// Leaves the stride: the next step continues from the last length.
steps_reset :: proc "contextless" (s: ^Step_Cycle) {
	s^ = {cycle = math.PI / 2, stride = s.stride, forward = 1, reach = 1}
}

steps_init :: proc "contextless" (s: ^Step_Cycle) {
	s.stride = 0.77
	steps_reset(s)
}

// Returns the yaw to apply this frame. The inside foot opens first when setting
// off sideways. A reversal takes several short steps even if there's very little
// translation.
@(require_results)
steps_steer :: proc "contextless" (s: ^Step_Cycle, dt, angle: f64) -> f64 {
	if s.weight == 0 && s.turn == 0 && angle > 0.3 {
		s.cycle = 1.5 * math.PI
	}
	// Integrate a critically damped spring on the remaining yaw. Limit
	// its input for large turns so a reversal starts with the same ease
	// as a quarter turn and settles without swinging back.
	FREQUENCY :: 14
	MAX_RATE  :: 6.25
	LIMIT     :: 2 * MAX_RATE / f64(FREQUENCY)
	offset := clamp(angle, -LIMIT, LIMIT)
	rate := s.turn * MAX_RATE
	change := (FREQUENCY * offset - rate) * dt
	decay := math.exp(-FREQUENCY * dt)
	s.turn = (rate + FREQUENCY * change) * decay / MAX_RATE
	// Keep short steps through a change of turn direction.
	s.pivot = damp(s.pivot, abs(s.turn), 15, dt)
	return offset - (offset + change) * decay
}

// Returns whether a foot landed this frame.
@(require_results)
steps_advance :: proc "contextless" (s: ^Step_Cycle, dt, distance, speed, crouch, rotation: f64) -> bool {
	lateral, forward := math.sincos(s.direction)
	if s.weight == 0 {
		if abs(lateral) > 0.3 {
			s.cycle = (1.5 if lateral > 0 else 0.5) * math.PI
		}
		s.lateral = lateral
		s.forward = forward
	} else {
		s.lateral = damp(s.lateral, lateral, 17, dt)
		s.forward = damp(s.forward, forward, 17, dt)
	}
	pace := speed / (pace_scale(lateral) * s.reach)
	s.weight = damp(s.weight, min(pace / WALK_SPEED, 1), 14, dt)
	// Turn the stride underneath the presenter, not the camera rig.
	// Walk backwards on rear diagonals. Hysteresis avoids flipping the
	// stance when the camera or a wall nudges the direction sideways.
	s.backing = forward < (-0.18 if s.backing else -0.38)
	heading := math.atan2(-lateral, -forward) if s.backing else math.atan2(lateral, max(0, forward))
	s.heading = damp(s.heading, s.heading + clamp(heading - s.heading, -0.86, 0.86), 11, dt)
	// Keep the running posture through a cut, even as the player brakes.
	s.run = damp(s.run, math.smoothstep(f64(WALK_SPEED), RUN_SPEED, pace), 10 - 9.5 * abs(s.turn), dt)
	s.stride = (0.77 + 0.29 * s.run) * pace_scale(s.lateral) * (1 - 0.38 * crouch) * s.reach
	if s.weight < 0.001 && s.pivot < 0.001 && abs(s.turn) < 0.001 {
		steps_reset(s)
	}
	old := math.floor(s.cycle / math.PI)
	// Use the faster of the linear and angular cadences, never add them.
	s.cycle += math.PI * max(distance / s.stride, abs(rotation) / 1.68)
	return math.floor(s.cycle / math.PI) != old
}
