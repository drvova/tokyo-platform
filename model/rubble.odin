#+private file
package model

import "core:math"

RUST :: Paint{0x5d3d26, .94, .43, 0}

@(rodata)
cement := [4]Paint{{0x56534a, .96, .01, 0}, {0x857b6d, .96, .01, 0}, {0x585749, .96, .01, 0}, {0x928675, .96, .01, 0}}

@(private="package")
build_rubble :: proc(root: ^Node) {
	rand := new_clone(Random(2416), context.temp_allocator)
	stones: [9]^Geometry
	for &stone in stones {
		m := new_mold()
		for corner in dodecahedron_corners() {
			at := widen(corner)
			vertex(&m, at * (.84 + .27 * math.sin((at.x + at.y * 29 + at.z * 53) * 12)))
		}
		stone = cast_mold(m)
	}
	for _ in 0 ..< 315 {
		x, z := range(rand, -4.02, 4.02), range(rand, -53, 53)
		if abs(x) < 1.6 && z > -21 && z < -11 {
			continue
		}
		is_heap := abs(x) > 3 || abs(x) < .62
		scale := range(rand, .12, .34) if is_heap else range(rand, .034, .12)
		for i in 0 ..< 13 {
			r := scale * range(rand, .12, 1) * (1 - f64(i) / 16)
			a := random(rand) * 6.283
			away := f64(i) * .055
			stone := stones[pick(rand, len(stones))]
			tone := cement[pick(rand, len(cement))]
			angles := [3]f64{range(rand, -.41, .41), a, range(rand, -.6, .6)}
			part := put(root, stone, tone, {x + math.cos(a) * away, .003 + r * .17, z + math.sin(a) * away}, angles)
			part.scale = {r, r * range(rand, .28, .73), r * range(rand, .46, 1.54)}
		}
		if is_heap && random(rand) < .46 {
			length := range(rand, .48, 1.57)
			turn := range(rand, -.7, .7)
			for j in 0 ..< 4 {
				box(root, RUST, x + f64(j) * .058, .053 + f64(j) * .005, z, .061, .017, length, range(rand, -.056, .086), turn, .43 if j % 2 != 0 else -.43)
			}
		}
	}
	for z in ([?]f64{-45, -26, -6.82, 2.08, 18, 37}) {
		side := 1.0 if math.mod(z, 2) != 0 else -1
		box(root, RUST, side * 3.06, .12, z, .11, .14, 2.45, .036, .28)
		rod(root, RUST, side * 3.29, .03, z - 1.05, side * 2.53, .24, z + .83, .018)
		for i in 0 ..< 4 {
			box(root, cement[1], side * 3.03, .106, z + .216 * f64(i), .773, .024, .213, 0, .45, .22)
		}
	}
}
