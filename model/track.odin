#+private file
package model

import "core:math"

AGED :: Paint{0x605b52, .92, .015, 0}
RUST :: Paint{0x6e432b, .83, .31, 0}
OIL :: Paint{0x302521, .75, .25, 0}
HEAD :: Paint{0xc8c5b8, .22, .86, 0}
STEEL :: Paint{0x635749, .49, .53, 0}
FLEX :: Paint{0x211f1d, .83, .05, 0}
CAB :: Paint{0x817f71, .73, .32, 0}
YELLOW :: Paint{0xc89235, .61, .17, 0}



bed :: proc(group: ^Node, mat: ^Material, x: f64, z: f64, w: f64, d: f64, y: f64, seed: Random) {
	rand := seed
	geometry := plane_geometry(w, d, 9, int(math.ceil(d * 1.6)))
	for &position, i in geometry.positions {
		slope := min(0, w / 2 - .68 - abs(f64(position.x)))
		position.z = f32(slope * .3 + (random(&rand) - .5) * .04)
		geometry.uvs[i] = {f32((x + f64(position.x)) / 3), f32((f64(position.y) - z) / 3)}
	}
	geometry.normals = average_normals(geometry.positions, geometry.indices)
	put(group, geometry, mat, {x, y, z}, {-math.PI / 2, 0, 0})
}

// Rails are rolled in several profiles. The wear band alone is reflective.
rails :: proc(group: ^Node, x: f64) {
	GAUGE :: 1.067
	for direction in ([?]f64{-1, 1}) {
		center := x + direction * (GAUGE / 2 + .034)
		box(group, STEEL, center, -1.109, 0, .069, .018, 360)
		box(group, HEAD, center, -1.099, 0, .063, .004, 360)
		box(group, RUST, center, -1.131, 0, .064, .026, 360)
		box(group, RUST, center, -1.194, 0, .018, .104, 360)
		box(group, OIL, center, -1.247, 0, .095, .019, 360)
		box(group, RUST, center, -1.258, 0, .144, .016, 360)
		for i in -5 ..= 5 {
			z := 12.5 * f64(i) + 4.5
			box(group, STEEL, center, -1.194, z, .047, .079, .67)
			for j in -2 ..= 2 {
				rod(group, OIL, center - .036, -1.19, z + f64(j) * .128, center + .036, -1.19, z + f64(j) * .128, .019, 6)
			}
		}
	}
}

sleepers :: proc(group: ^Node, x: f64) {
	TIES := [?]Paint{AGED, {0x6d6657, .91, .04, 0}, {0x545047, .95, .02, 0}}
	rand := Random(43299)
	for i in -288 ..< 288 {
		z := (f64(i) + .5) * .625
		box(group, TIES[pick(&rand, 3)], x, -1.365, z, 2.08, .16, .246, 0, (random(&rand) - .5) * .019)
		if abs(z) > 61 {
			continue
		}
		for direction in ([?]f64{-1, 1}) {
			base := x + direction * .5675
			box(group, OIL, base, -1.274, z, .325, .024, .187)
			for side in ([?]f64{-1, 1}) {
				bx := base + side * .112
				box(group, STEEL, bx - .025 * side, -1.236, z, .093, .023, .097, 0, 0, -.29 * side)
				rod(group, RUST, bx, -1.244, z, bx, -1.207, z, .024, 6)
			}
		}
	}
}

// Irregular loose ballast above the scanned surface.
ballast :: proc(group: ^Node, x: f64) {
	dice := Random(52642)
	corners := octahedron_corners()
	for tone in ([?]Color{0x6c6256, 0x494242, 0x88817a}) {
		stones := new_mold()
		for _ in 0 ..< 1050 {
			cx := x + (random(&dice) - .5) * 2.86
			cz := (random(&dice) - .5) * 112
			if abs(cz - nearest(cz / .625) * .625) > .21 && abs(cx - x) < 1.06 {
				continue
			}
			sin, cos := math.sincos(random(&dice) * 6.283)
			rx := .017 + random(&dice) * .037
			rz := .02 + random(&dice) * .042
			ry := .014 + random(&dice) * .035
			slope := (random(&dice) - .5) * .025
			floor := -1.372 + random(&dice) * .022
			for corner in corners {
				px := rx * corner.x + slope * corner.y
				pz := rz * corner.z
				vertex(&stones, {cx + px * cos - pz * sin, floor + ry * corner.y, cz + pz * cos + px * sin})
			}
		}
		put(group, cast_mold(stones), Paint{tone, .91, .025, 0}, 0)
	}
}

equipment :: proc(group: ^Node, side: f64) {
	x := 7.58 * side
	box(group, AGED, x, -1.382, 0, .391, .32, 360)
	box(group, CAB, x, -1.202, 0, .397, .042, 360)
	for offset in ([?]f64{-.13, -.04, .037}) {
		rod(group, FLEX, x + offset, -1.142, -180, x + offset, -1.142, 180, .04, 7)
	}
	for i in -25 ..= 25 {
		z := f64(i) * 2.5
		box(group, STEEL, x, -1.092, z, .354, .016, .038)
		box(group, OIL, x, -1.179, z + .05, .391, .009, .018)
		if i % 3 == 0 {
			ex := 7.166 * side
			box(group, AGED, ex, -1.267, z, .314, .216, .516)
			box(group, CAB, ex, -1.11, z, .274, .164, .429)
			box(group, STEEL, ex, -1.028, z, .309, .031, .459)
			box(group, YELLOW, ex, -1.009, z, .144, .009, .257)
			for s in ([?]f64{-1, 1}) {
				rod(group, FLEX, ex, -1.113, z + s * .191, x, -1.133, z + s * .854, .022)
			}
		}
	}
	for i in -3 ..= 3 {
		cx := 5.99 * side
		z := f64(i) * 15 + 2
		box(group, OIL, cx, -1.242, z, .51, .082, .451)
		box(group, YELLOW, cx, -1.189, z, .483, .049, .414)
		box(group, CAB, cx, -1.161, z, .202, .012, .158)
		for s in ([?]f64{-1, 1}) {
			rod(group, FLEX, cx + .123 * s, -1.24, z, cx + .267 * s, -1.296, z + .416, .018)
		}
	}
}

@(private="package")
build_track :: proc(group: ^Node) {
	gravel := new_material({
		color_map  = File("ballast"),
		normal_map = File("ballast-normal"),
		relief     = 1.23,
		roughness  = .92,
		scan       = scan(.Mineral, 0),
	})
	for side in ([?]f64{-1, 1}) {
		x := 5.99 * side
		box(group, AGED, 6.285 * side, -1.965, 0, 4.13, .57, 360)
		bed(group, gravel, 6.285 * side, 0, 4.13, 360, -1.351, 141 if side < 0 else 143)
		box(group, AGED, 0, -1.965, side * 117, 8.44, .57, 126)
		bed(group, gravel, 0, side * 117, 8.44, 126, -1.36, 838 if side < 0 else 840)
		// Inspection path, expansion joints and conduit runs beyond the end fences.
		box(group, AGED, 0, -1.297, side * 117.36, 1.45, .34, 125.23)
		for edge in ([?]f64{-1, 1}) {
			box(group, CAB, edge * 1.08, -1.267, side * 117.36, .44, .29, 125.23)
			for j in 0 ..< 3 {
				rod(group, FLEX, edge * (1.01 + .106 * f64(j)), -1.095, side * 54.72, edge * (1.01 + .106 * f64(j)), -1.095, side * 179.98, .05)
			}
		}
		for j in 0 ..< 79 {
			az := side * (55.58 + f64(j) * 1.58)
			box(group, CAB, 0, -1.096, az, 1.385, .077, 1.549)
			if j % 8 == 1 {
				box(group, STEEL, 1.125, -1.03, az, .511, .046, .078)
				box(group, STEEL, -1.125, -1.03, az, .511, .046, .078)
			}
			if j % 19 == 2 {
				box(group, STEEL, -2.81, -1.177, az, 1.341, .499, .91)
				box(group, CAB, -2.81, -.38, az, 1.168, 1.143, .735)
				box(group, STEEL, -2.81, .229, az, 1.26, .086, .847)
				box(group, OIL, -2.81, -.38, az + side * .37, .018, 1.048, .021)
				for dx in ([?]f64{-.047, .047}) {
					box(group, HEAD, -2.81 + dx, -.417, az + side * .385, .021, .137, .051)
				}
			}
		}
		rails(group, x)
		sleepers(group, x)
		ballast(group, x)
		equipment(group, side)
	}
}
