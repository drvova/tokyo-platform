#+private file
package model

import "../stairs"
import "core:math"
import "core:math/linalg"

STEEL :: Paint{0x999997, .3, .78, 0}
OFFWHITE :: Paint{0xdddacb, .65, .1, 0}
BLACK :: Paint{0x242728, .65, .1, 0}
OXIDE :: Paint{0x4e463c, .84, .21, 0}
CAUTION :: Paint{0xe9b229, .61, .08, 0}
TAU :: math.PI * 2

tactile :: proc(root: ^Node) {
	rnd := Random(121)
	TILES := [?]Paint{{0xe0ab26, .5, .08, 0}, {0xd19a1b, .5, .08, 0}, {0xdaa418, .5, .08, 0}, {0xe6af25, .5, .08, 0}, {0xeab334, .5, .08, 0}}
	// These only cast shadows in this shape. The renderer draws its own, in
	// render/studs.odin. It leaves out rows that are out of sight, so keep them short.
	Studs :: struct {
		shape:   ^Geometry,
		copies:  [dynamic]matrix[4, 4]f32,
		surface: Paint,
	}
	studs := Studs{shape = cylinder_geometry(.0105, .013, .0055, 10), surface = {0xf7be36, .41, .12, 0}}
	flush :: proc(studs: ^Studs, root: ^Node) {
		row := put(root, studs.shape, studs.surface, 0)
		row.copies = studs.copies[:]
		studs.copies = nil
	}
	plate :: proc(studs: ^Studs, root: ^Node, tile: Paint, x, z: f64) {
		PLATES_IN_ROW :: 40
		if len(studs.copies) == PLATES_IN_ROW * 25 {
			flush(studs, root)
		}
		box(root, tile, x, .002, z, .298, .01, .298)
		for a in -2 ..= 2 {
			for b in -2 ..= 2 {
				at := [3]f64{x + f64(a) * .054, .0097, z + f64(b) * .054}
				at.y -= seeded(at, 0, .0018) // Worn down.
				append(&studs.copies, linalg.matrix4_translate_f32(narrow(at)))
			}
		}
	}
	for sign in ([?]f64{-1, 1}) {
		for i in 0 ..< 360 {
			z := -53.85 + f64(i) * .3
			plate(&studs, root, TILES[pick(&rnd, 5)], 3.18 * sign, z)
			box(root, TILES[i % 4], 2.997 * sign, .002, z, .062, .01, .298)
			box(root, TILES[i % 4], 2.992 * sign, .009, z, .028, .005, .278)
		}
		for i in 0 ..< 7 {
			x := sign * (1.047 + .295 * f64(i))
			box(root, TILES[0], x, .002, -11.25, .293, .01, .298)
			for j in -2 ..< 2 {
				box(root, TILES[4], x, .009, -11.217 + f64(j) * .069, .271, .005, .034)
			}
		}
		for z in ([?]f64{-11.25, -11.55}) {
			for x in ([?]f64{.15, .45, .75}) {
				plate(&studs, root, TILES[pick(&rnd, 5)], sign * x, z)
			}
		}
		flush(&studs, root)
	}
}

markings :: proc(root: ^Node) {
	rand := Random(3978)
	arrow := label(.Boarding_Arrow, seed = &rand)
	mark := label(.Boarding_Mark, seed = &rand)
	for m in ([?]^Material{mark, arrow}) {
		m.transparent = true
		m.opacity = .8
		m.roughness = .82
	}
	for s in ([?]f64{-1, 1}) {
		for z: f64 = -50; z <= 50; z += 5 {
			angles := [3]f64{-math.PI / 2, 0, -s * math.PI / 2}
			put(root, plane_geometry(.62, .18), mark, {s * 2.766, .002, z}, angles)
			for d in ([?]f64{-.54, .54}) {
				put(root, plane_geometry(.17, .17), arrow, {s * 2.766, .002, z + d}, angles)
			}
			for d in ([?]f64{-.74, .74}) {
				box(root, OFFWHITE, s * 2.49, .001, z + d, .72, .001, .035)
				box(root, OFFWHITE, s * 2.05, .001, z + d, .078, .001, .035)
			}
		}
	}
}

stairwell :: proc(root: ^Node) {
	LEDGE :: Paint{0x9fa4a3, .45, .38, 0}
	for i in 0 ..< stairs.COUNT {
		y := -stairs.RISE * (f64(i) + 1)
		z := stairs.TOP - stairs.RUN * (f64(i) + .5)
		box(root, Paint{0x79766c, .65, .1, 0}, 0, y - .097, z, 2, .194, stairs.RUN)
		put(root, carving(.Nosing), STEEL, {0, y, z - .125}, {0, math.PI, 0})
		box(root, CAUTION, 0, y + .004, z - .08, 1.994, .008, .033)
		box(root, BLACK, 0, y + .003, z - .044, 1.994, .006, .031)
	}
	// The end of the platform's slab over the stairs.
	box(root, Paint{0xd3cfc1, .5, .05, 0}, 0, -.905, -19.5, 2, 1.73, .25)
	box(root, OXIDE, 0, -.676, -19.274, 1.99, .148, .245)
	box(root, Paint{0xf3edc6, .5, 0, 3}, 0, -.761, -19.224, 1.8, .075, .125)
	for s in ([?]f64{-1, 1}) {
		box(root, LEDGE, s * 1, -1.31, -15.82, .1, 4.38, 7.72)
		box(root, LEDGE, s * 1, -4.2, -15.84, .1, 1.4, 7.68)
		box(root, LEDGE, s * 1, -3.335, -20.4, .1, 3.13, 1.44)
		for i in 0 ..< 13 {
			z := -12.25 - .596 * f64(i)
			put(root, carving(.Parapet_Panel), OFFWHITE, {s * 1.052, .501, z}, {0, s * math.PI / 2, 0})
			box(root, STEEL, s * 1.05, .075, z, .05, .15, .596)
		}
		for y in ([?]f64{.87, 1.04}) {
			rod(root, STEEL, s * 1.02, y, -11.97, s * 1.02, y, -19.69, .044, 12)
		}
		rod(root, STEEL, s * .852, .91, -11.8, s * .852, -3.838, -21.025, .035, 14)
		rod(root, STEEL, s * .852, .91, -11.8, s * 1.022, .91, -11.996, .035, 14)
		for i in 0 ..< 6 {
			z := -12.03 - f64(i) * 1.52
			put(root, carving(.Stair_Post), STEEL, {s * 1.02, .04, z})
		}
		for i in 0 ..< 7 {
			z := -12.03 - f64(i) * 1.48
			y := .91 + (z + 11.8) * .5147
			put(root, carving(.Rail_Bracket), STEEL, {s * .852, y, z}, {0, 0 if s > 0 else math.PI, 0})
		}
		// The parapet and the handrail, then what is left and right of them below.
		block(s * .945, -15.85, .23, 7.95, 1.1 - stairs.FLOOR, stairs.FLOOR)
		width := CONCOURSE_HALF_WIDTH - stairs.CLEAR_HALF_WIDTH
		length: f64 = stairs.TOP - stairs.BOTTOM
		block(
			s * (stairs.CLEAR_HALF_WIDTH + width / 2), stairs.TOP - length / 2,
			width, length, stairs.CEILING - stairs.FLOOR, stairs.FLOOR,
		)
	}
	box(root, LEDGE, 0, .49, -19.72, 2.12, 1, .12)
	put(root, carving(.Parapet_Cap), STEEL, {0, 1, -19.72})
	block(0, -19.7125, 2.12, .225, 1.1)
	block(0, stairs.OPENING_END - 17.2, 8.4, 34.4, -.01 - stairs.CEILING, stairs.CEILING)
	exit := label(.Exit, .38)
	put(root, carving(.Exit_Case), BLACK, {0, 2.68, -11.79})
	raise(box(root, exit, 0, 2.68, -11.701, 2.05, .515, .012))
	raise(box(root, exit, 0, -1.456, -19.315, 1.821, .466, .067))
	for s in ([?]f64{-1, 1}) {
		rod(root, STEEL, .72 * s, 2.9, -11.79, .72 * s, 4, -11.79, .021)
	}
}

ends :: proc(root: ^Node) {
	stop := label(.Platform_End)
	for s in ([?]f64{-1, 1}) {
		z := s * 53.72
		for i in -4 ..= 4 {
			rod(root, STEEL, f64(i), 0, z, f64(i), 1.25, z, .043, 12)
			box(root, OXIDE, f64(i), .04, z, .21, .08, .19)
		}
		for j in 0 ..= 3 {
			rod(root, STEEL, -4, .163 + f64(j) * .36, z, 4, .163 + f64(j) * .36, z, .036, 12)
		}
		for j in -31 ..= 31 {
			rod(root, STEEL, f64(j) * .125, .14, z, f64(j) * .125, 1.22, z, .012, 6)
		}
		for x in ([?]f64{-2.5, .5, 2.5}) {
			raise(box(root, stop, x, .858, z, .68, .34, .12), back = s > 0)
		}
	}
}

// Debris collects at posts and drainage channels, more rarely on the footway.
traces :: proc(root: ^Node) {
	rnd := Random(7530)
	colors := [?]Paint{{0x946336, .78, 0, 0}, {0xad7e35, .78, 0, 0}, {0x6d5832, .78, 0, 0}, {0x978448, .78, 0, 0}}
	leaf: Outline
	append(&leaf, ..[][2]f64{{-.03, 0}, {-.011, .012}, {.014, .01}, {.045, -.001}, {0, -.013}})
	geometry := flat_geometry(leaf[:])
	for i in 0 ..< 285 {
		x := (-1 if random(&rnd) < .5 else 1) * (3.47 + random(&rnd) * .16 if random(&rnd) < .75 else .32 + random(&rnd) * 2.5)
		m := new_mesh(geometry, colors[i % 4])
		m.angles = {-1.54, 0, random(&rnd) * TAU}
		m.position = {x, .003, random(&rnd) * 105 - 52}
		m.scale = .32 + random(&rnd) * .95
		add(root, m)
	}
	ticket := label(.Dropped_Ticket)
	for entry in ([?][2]f64{{.51, 6.78}, {-1.196, -14.6}, {2.81, 25.6}}) {
		x, z := expand_values(entry)
		box(root, ticket, x, .002, z, .086, .046, .001, -math.PI / 2, 0, -.57)
		ball(root, BLACK, x + .019, .003, z + .002, .0016, .0007, .0016)
	}
}

@(private="package")
build_deck :: proc(root: ^Node) {
	base := concrete("concrete_floor", 0x747b84, .92, .8, sculpt(.Boards))
	deck := concrete("concrete_floor", 0xbcd8ff, .68, .6, sculpt(.Trowel), .Floor)
	edge := concrete("concrete_floor_worn_001", 0xffffff, 1.18, .74, sculpt(.Dressed), .Edge)
	edge.tint *= 2.35
	for entry in ([?][4]f64{{0, 8.5, 21, 66}, {0, 8.5, -36.84, 34.32}, {2.625, 3.25, -15.84, 7.68}, {-2.625, 3.25, -15.84, 7.68}}) {
		x, w, z, d := expand_values(entry)
		box(root, base, x, -.892, z, w, 1.754, d)
		side := math.sign(x)
		paving(root, deck, side * 1.985 if x != 0 else 0, z, 1.97 if x != 0 else 5.94, d, 3.54)
	}
	for s in ([?]f64{-1, 1}) {
		paving(root, edge, s * 3.61, 0, 1.28, 108, 2.32)
		for z in ([?]f64{-41.25, -28, -11.97, 3.8, 18.01, 38.4, 49}) {
			box(root, OXIDE, s * 2.01, .0008, z, 1.91, .001, .013)
		}
		box(root, BLACK, s * 3.58, .001, 0, .052, .002, 108)
		box(root, Paint{0xc47134, .65, .1, 0}, s * 4.127, .003, 0, .077, .005, 108)
		box(root, STEEL, s * 4.22, .002, 0, .047, .005, 108)
		for i in -53 ..< 54 {
			for d in ([?]f64{-.017, .017}) {
				box(root, STEEL, s * 3.58 + d, .003, f64(i) + .5, .009, .007, .998)
			}
			for j in 0 ..< 16 {
				box(root, OXIDE, s * 3.58, .004, f64(i) + f64(j) / 16, .046, .006, .01)
			}
		}
	}
	tactile(root)
	markings(root)
	stairwell(root)
	ends(root)
	traces(root)
}
