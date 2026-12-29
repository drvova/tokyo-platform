// The measures of the stairs from the platform down to the concourse, in meters. The model
// is built to them, and the player walks by them.
package stairs

import "core:math"

TOP    :: -12.0 // Along the platform. They lead down towards -Z.
RISE   :: .157
RUN    :: .304
COUNT  :: 30
BOTTOM :: TOP - RUN * COUNT
// The concourse is this high, below the platform.
FLOOR  :: -RISE * COUNT
// Between the handrails.
CLEAR_HALF_WIDTH :: .83
// Where the platform goes on over the stairs, and the underside of it.
OPENING_END :: -19.6
CEILING     :: -1.77

// Where along the stairs feet are at `height`.
@(require_results)
place_of :: proc "contextless" (height: f64) -> f64 {
	return TOP - RUN * (-height / RISE - .5)
}

// The height of a person at `z`, who rises evenly rather than step by step.
@(require_results)
slope :: proc "contextless" (z: f64) -> f64 {
	return clamp(-RISE * ((TOP - z) / RUN + .5), FLOOR, 0)
}

// The height of the step at `z`.
@(require_results)
tread :: proc "contextless" (z: f64) -> f64 {
	return -RISE * clamp(math.ceil((TOP - z) / RUN), 0, COUNT)
}

// Whether `at`, along X and Z, is in a room next to the stairs, which is as low as the concourse.
@(require_results)
is_beside :: proc "contextless" (at: [2]f64) -> bool {
	return abs(at.x) > 1 && at.y > BOTTOM
}

// Whether somebody at `height` walks on the stairs or below the platform, rather than on it.
// `at` is along X and Z.
@(require_results)
is_below :: proc "contextless" (at: [2]f64, height: f64) -> bool {
	if height < CEILING {
		return true
	}
	return slope(at.y) < 0 && at.y > OPENING_END && abs(at.x) < 1
}
