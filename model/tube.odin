package model

import "core:math"
import "core:math/linalg"

// Runs smoothly through each point, without loops where they are close together: a
// centripetal Catmull-Rom spline.
@(private)
Curve :: struct {
	points:  [][3]f64,
	lengths: [201]f64, // From the start, at equal steps between the points.
}

@(private, require_results)
new_curve :: proc(points: [][3]f64) -> (curve: Curve) {
	curve.points = points
	last := points[0]
	for i in 1 ..< len(curve.lengths) {
		next := curve_point(curve, f64(i) / f64(len(curve.lengths) - 1))
		curve.lengths[i] = curve.lengths[i - 1] + linalg.length(next - last)
		last = next
	}
	return
}

@(private, require_results)
curve_point :: proc(curve: Curve, share: f64) -> [3]f64 {
	points := curve.points
	last := len(points) - 1
	i := min(int(f64(last) * share), last - 1)
	t := f64(last) * share - f64(i)
	p1, p2 := points[i], points[i + 1]
	p0 := points[i - 1] if i > 0 else 2 * p1 - p2
	p3 := points[i + 2] if i + 2 <= last else 2 * p2 - p1

	knot :: proc(a, b: [3]f64) -> f64 {
		return math.pow(linalg.length2(b - a), .25)
	}
	d0, d1, d2 := knot(p0, p1), knot(p1, p2), knot(p2, p3)
	d1 = d1 if d1 >= 1e-4 else 1
	d0 = d0 if d0 >= 1e-4 else d1
	d2 = d2 if d2 >= 1e-4 else d1
	leave := ((p1 - p0) / d0 - (p2 - p0) / (d0 + d1) + (p2 - p1) / d1) * d1
	arrive := ((p2 - p1) / d1 - (p3 - p1) / (d1 + d2) + (p3 - p2) / d2) * d1
	c2 := -3 * p1 + 3 * p2 - 2 * leave - arrive
	c3 := 2 * p1 - 2 * p2 + leave + arrive
	return p1 + leave * t + c2 * t * t + c3 * t * t * t
}

// What `curve_point` takes for a `reach` along the length, from 0 to 1.
@(private, require_results)
curve_at :: proc(curve: Curve, reach: f64) -> f64 {
	STEPS :: len(curve.lengths) - 1
	target := reach * curve.lengths[STEPS]
	low, high := 0, STEPS
	for high - low > 1 {
		middle := (low + high) / 2
		if curve.lengths[middle] <= target {
			low = middle
		} else {
			high = middle
		}
	}
	return (f64(low) + (target - curve.lengths[low]) / (curve.lengths[high] - curve.lengths[low])) / f64(STEPS)
}

// Sweep a circle along the points.
@(private, require_results)
tube_geometry :: proc(points: [][3]f64, segments: int, radius: f64, sides: int) -> ^Geometry {
	curve := new_curve(points)
	m := new_mold()
	tangent, normal: [3]f64
	for i in 0 ..= segments {
		t := curve_at(curve, f64(i) / f64(segments))
		before := tangent
		tangent = linalg.normalize(curve_point(curve, min(t + .0001, 1)) - curve_point(curve, max(t - .0001, 0)))
		if i == 0 {
			// Start from the axis that the tube follows least, the last of equals.
			least := 0
			for axis in 1 ..= 2 {
				if abs(tangent[axis]) <= abs(tangent[least]) {
					least = axis
				}
			}
			axis: [3]f64
			axis[least] = 1
			normal = linalg.cross(tangent, linalg.normalize(linalg.cross(tangent, axis)))
		} else if bend := linalg.cross(before, tangent); linalg.length(bend) > math.F64_EPSILON {
			// Turn along with the tube, without twisting.
			angle := math.acos(clamp(linalg.dot(before, tangent), -1, 1))
			normal = linalg.mul(linalg.quaternion_angle_axis_f64(angle, linalg.normalize(bend)), normal)
		}
		binormal := linalg.cross(tangent, normal)
		center := curve_point(curve, t)
		for j in 0 ..= sides {
			sin, cos := math.sincos(f64(j) / f64(sides) * math.PI * 2)
			outwards := linalg.normalize(sin * binormal - cos * normal)
			append(&m.positions, narrow(center + radius * outwards))
			append(&m.normals, narrow(outwards))
		}
	}
	for i in 1 ..= segments {
		for j in 1 ..= sides {
			c := (sides + 1) * i + j
			d := c - sides - 1
			triangle(&m, d - 1, c - 1, d)
			triangle(&m, c - 1, c, d)
		}
	}
	return cast_mold(m)
}
