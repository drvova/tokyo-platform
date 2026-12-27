/*
What a liquid does in a bottle or a can that somebody carries: how high it stands, however the bottle is
turned, and how it sloshes. The bottle stands on its origin, along Y, in meters.
*/
package liquid

import "core:math"
import "core:math/linalg"

import "../../vending"

// Seconds for which the surface keeps a third of its slope.
@(private)
CALMS_IN :: .45
@(private)
STEEPEST :: .6

// The surface of a liquid. It swings behind the bottle like a pendulum of the same period.
Slosh :: struct {
	is_moving:    bool, // Set once it has been somewhere.
	at:           [3]f64, // Where the bottle was.
	lag:          [2]f64, // Of the pendulum behind it, along X and Z.
	velocity:     [2]f64, // Of the pendulum.
}

// The surface when the bottle has moved to `at` in `dt` seconds: which way is up from it, in the
// station.
@(require_results)
sway :: proc(s: ^Slosh, at: [3]f64, dt: f64) -> (up: [3]f64) {
	JUMP :: .4 // Meters in a frame that nobody walks.
	GRAVITY :: 9.81
	// The first way in which a liquid swings in a cylinder as deep as wide.
	STIFFNESS :: 1.841 * GRAVITY / vending.DRINK_RADIUS
	if !s.is_moving || linalg.distance(s.at, at) > JUMP {
		s^ = {is_moving = true, at = at}
		return {0, 1, 0}
	}
	if dt > 0 {
		moved := at.xz - s.at.xz
		bottle := moved / dt
		STEP :: 1. / 240
		steps := math.ceil(dt / STEP)
		h := dt / steps
		for _ in 0 ..< int(steps) {
			s.velocity += (STIFFNESS * s.lag + 2 / CALMS_IN * (bottle - s.velocity)) * h
			s.lag += (bottle - s.velocity) * h
		}
		s.at = at
	}
	// It stands square to what pulls on it.
	slope := s.lag * STIFFNESS / GRAVITY
	if steep := linalg.length(slope); steep > STEEPEST {
		slope *= STEEPEST / steep
	}
	return linalg.normalize([3]f64{slope.x, 1, slope.y})
}

// How far along `up`, which is in the bottle's own space, the surface is from its foot when
// there is `share` of what fills it to its `brim` when it stands. `outline` has the height and
// the radius of its rings.
@(require_results)
level :: proc(outline: [][2]f64, brim, share: f64, up: [3]f64) -> f64 {
	wanted := share * below(outline, {0, 1, 0}, brim)
	low, high := -vending.BOTTLE_HEIGHT * 1.1, vending.BOTTLE_HEIGHT * 1.1
	for _ in 0 ..< 24 {
		middle := (low + high) / 2
		if below(outline, up, middle) < wanted {
			low = middle
		} else {
			high = middle
		}
	}
	return (low + high) / 2
}

// The volume of what is less than `height` along `up`, in cubic meters.
@(private, require_results)
below :: proc(outline: [][2]f64, up: [3]f64, height: f64) -> (volume: f64) {
	SLICES :: 64
	top := outline[len(outline) - 1].x
	thickness := top / SLICES
	across := math.hypot(up.x, up.z)
	ring := 1
	for i in 0 ..< SLICES {
		y := (f64(i) + .5) * thickness
		for outline[ring].x < y {
			ring += 1
		}
		a, b := outline[ring - 1], outline[ring]
		radius := math.lerp(a.y, b.y, (y - a.x) / (b.x - a.x))
		// The disk is cut along a line this far from its middle, in radii. Flat below the
		// surface, it fills up over its own thickness instead.
		cut := clamp((height - up.y * y) / max(across * radius, abs(up.y) * thickness / 2), -1, 1)
		volume += radius * radius * (math.acos(-cut) + cut * math.sqrt(1 - cut * cut)) * thickness
	}
	return
}
