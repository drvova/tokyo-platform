// Where rain stands on the paving in 2126. The renderer draws it, plants grow around it
// and feet splash in it.
package model

import "core:math"

// An ellipse sheared along the platform.
Hollow :: struct {
	x, z, radius, squeeze, lean: f64,
}

hollows: [99]Hollow

@(private, init)
dig_hollows :: proc "contextless" () {
	count := 0
	hollow :: proc "contextless" (count: ^int, x, z, radius, length, lean: f64) {
		hollows[count^] = {x, z, radius, radius / length, lean}
		count^ += 1
	}
	for side in ([2]f64{-1, 1}) {
		for i in -8 ..= 8 {
			if i == 0 || i == 1 {
				continue
			}
			phase := f64(i) * 4.41 + side * 2.5
			z := f64(i) * 6.32 + math.sin(phase) * .87 + (1.14 if side < 0 else 0)
			x := side * (2.13 + .54 * math.sin(phase * 1.62))
			hollow(&count, x, z, .75 + .26 * math.cos(phase * 1.41), 1.63 + .48 * math.sin(phase), .2 * math.cos(phase))
			// Satellites along the same cracks.
			hollow(&count, x - .67 * side, z + .82, .34, .83, -.31)
			hollow(&count, x + .44 * side, z - 2.41, .34, .44, .17)
		}
	}
	hollow(&count, 2.08, 5.24, 1.06, 2.14, -.14)
	hollow(&count, 1.29, 6.31, .47, .55, .11)
	hollow(&count, 2.53, 9.17, .61, .68, 0)
	hollow(&count, 1.78, .1, .72, 1.17, .23)
	hollow(&count, 2.64, -.43, .33, .58, .09)
	hollow(&count, -2.17, 6.44, 1.02, 1.72, .32)
	hollow(&count, -2.76, 8.34, .57, .47, .02)
	hollow(&count, -1.45, 3.55, .38, .51, 0)
	hollow(&count, -2.53, .15, .91, 1.92, -.25)
}

// Whether a hollow matters to `puddle_margin` within a meter of `z`.
@(require_results)
reaches :: proc "contextless" (h: Hollow, z: f64) -> bool {
	return abs(z - h.z) <= (h.radius + .7) / h.squeeze + 1
}

// How far a point is inside a puddle, or how far from one if negative. `near` can leave
// out hollows that do not reach `z`.
@(require_results)
puddle_margin :: proc "contextless" (x, z: f64, near: []Hollow = nil) -> f64 {
	sin, cos := math.sin_f64, math.cos_f64
	shore := -.66
	for h in near if near != nil else hollows[:] {
		dx := x - h.x - (z - h.z) * h.lean
		dz := (z - h.z) * h.squeeze
		shore = max(shore, h.radius - math.sqrt(dx * dx + dz * dz))
	}
	if abs(shore) < .56 {
		shore += .123 * sin(z * 4.34 + x * 3.2) + .081 * cos(x * 11.53 - z * 6.48) +
			.046 * sin(z * 13.7 + sin(x * 17.9) * 2.6) + .033 * cos(x * 29.4 + z * 24.6)
	}
	// Not over the curb, the ends of the platform or the stairs.
	return min(shore, 3.98 - abs(x), 53.57 - abs(z), max(abs(x) - 1.19, z + 11.81, -19.93 - z))
}
