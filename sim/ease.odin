package sim

import "core:math"

// Frame-rate independent approach towards `target` at rate `lambda` per second.
@(private, require_results)
damp :: proc "contextless" (value, target, lambda, dt: f64) -> f64 {
	return math.lerp(value, target, 1 - math.exp(-lambda * dt))
}

@(private, require_results)
smootherstep :: proc "contextless" (edge0, edge1, x: f64) -> f64 {
	t := clamp((x - edge0) / (edge1 - edge0), 0, 1)
	return t * t * t * (t * (t * 6 - 15) + 10)
}

// Signed equivalent of `angle` in [-pi, pi].
@(private, require_results)
wrap_angle :: proc "contextless" (angle: f64) -> f64 {
	return math.atan2(math.sin(angle), math.cos(angle))
}
