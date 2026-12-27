package model

import "core:math"
import "core:math/linalg"

import "../vending"

// The hole of a vending machine that drinks drop into, as `vending.tray` has it. Its steel keeps
// in its UV how much of the light outside and of its own lamp gets to it.
@(private)
tray_geometry :: proc() -> ^Geometry {
	STEPS :: 6
	FLAP :: 2 // The side that is open.
	m := new_mold()
	x := vending.TRAY_ENDS
	for from, side in vending.tray[:len(vending.tray) - 1] {
		if side == FLAP {
			continue
		}
		way := vending.tray[side + 1] - from
		normal := linalg.normalize([2]f64{way.y, -way.x})
		base := len(m.positions)
		for row in 0 ..= STEPS {
			at := from + way * (f64(row) / STEPS)
			light := tray_light(at, normal)
			for end in ([2]f64{x[1], x[0]}) {
				smooth_vertex(&m, {end, at.y, at.x}, {0, normal.y, normal.x}, light)
			}
		}
		mold_grid(&m, base, 1, STEPS)
	}
	// Both ends, below the shaft and in it.
	for facing in ([2]f64{1, -1}) {
		end := x[0] if facing > 0 else x[1]
		for part in 0 ..< 2 {
			// Seen from inside, columns go to the right.
			left, right := vending.tray[5].x, vending.tray[2].x if part == 0 else vending.tray[0].x
			if facing > 0 {
				left, right = right, left
			}
			base := len(m.positions)
			for row in 0 ..= STEPS {
				for column in 0 ..= STEPS {
					z := math.lerp(left, right, f64(column) / STEPS)
					ceiling := vending.tray[1].y
					low, high := tray_floor(z), ceiling
					if part == 1 {
						low, high = ceiling, vending.SHAFT_TOP
					}
					at := [2]f64{z, math.lerp(high, low, f64(row) / STEPS)}
					smooth_vertex(&m, {end, at.y, at.x}, {facing, 0, 0}, tray_light(at, 0))
				}
			}
			mold_grid(&m, base, STEPS, STEPS)
		}
	}
	return cast_mold(m)
}

@(private="file", require_results)
tray_floor :: proc(z: f64) -> f64 {
	front, bend, back := vending.tray[3], vending.tray[4], vending.tray[5]
	if z > bend.x {
		return math.remap(z, bend.x, front.x, bend.y, front.y)
	}
	return math.remap(z, back.x, bend.x, back.y, bend.y)
}

// The share of what a wall at `place` faces that is the opening, and the light of the lamp above that,
// where a wall right below it has about 1. The walls go on along X, so that both follow from the
// outline. `normal` is zero for the ends.
@(private="file", require_results)
tray_light :: proc(place, normal: [2]f64) -> [2]f64 {
	RAYS :: 256
	LAMP :: [2]f64{.442, .472}
	BRIGHT :: .06
	at := place + normal * 1e-6
	seen, all: f64
	for i in 0 ..< RAYS {
		sin, cos := math.sincos((f64(i) + .5) / RAYS * 2 * math.PI)
		weight := 1. if normal == 0 else max(linalg.dot([2]f64{cos, sin}, normal), 0)
		all += weight
		if weight > 0 && tray_exit(at, {cos, sin}) {
			seen += weight
		}
	}
	to := LAMP - at
	distance := max(linalg.length(to), .012)
	facing := .5 if normal == 0 else max(linalg.dot(to, normal) / distance, 0)
	return {seen / all, facing * BRIGHT / distance * f64(int(tray_reaches(at, LAMP)))}
}

// Whether a ray leaves through the opening.
@(private="file", require_results)
tray_exit :: proc(from, direction: [2]f64) -> bool {
	nearest, first := math.INF_F64, -1
	for corner, side in vending.tray[:len(vending.tray) - 1] {
		if distance := meet_wall(from, direction, corner, vending.tray[side + 1]); distance < nearest {
			nearest, first = distance, side
		}
	}
	return first == 2
}

@(private="file", require_results)
tray_reaches :: proc(from, to: [2]f64) -> bool {
	for corner, side in vending.tray[:len(vending.tray) - 1] {
		if meet_wall(from, to - from, corner, vending.tray[side + 1]) < .999 {
			return false
		}
	}
	return true
}

// In lengths of `direction`, or infinite.
@(private="file", require_results)
meet_wall :: proc(from, direction, a, b: [2]f64) -> f64 {
	wall := b - a
	area := linalg.cross(direction, wall)
	if abs(area) < 1e-12 {
		return math.INF_F64
	}
	distance := linalg.cross(a - from, wall) / area
	along := linalg.cross(a - from, direction) / area
	return distance if distance > 1e-9 && along >= 0 && along <= 1 else math.INF_F64
}
