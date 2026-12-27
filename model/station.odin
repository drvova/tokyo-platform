#+private file
package model

import "core:math"

import "../benches"

METAL :: Paint{0x989c9a, .34, .72, 0}
STEEL :: Paint{0x575b59, .55, .53, 0}
ENAMEL :: Paint{0xb8b6a9, .52, .31, 0}
RUBBER :: Paint{0x282928, .6, .12, 0}
OCHRE :: Paint{0xc47732, .34, .055, 0}
AMBER :: Paint{0xd38f43, .35, .05, 0}
STRAW :: Paint{0xcead79, .4, .055, 0}

display :: proc(parent: ^Node, z: f64, papers: [4]^Material, index: int) {
	if parent.position.x == 0 {
		block(0, z, .55, 1.997, 2.2)
	}
	g := group(parent, 0, 0, z, math.PI / 2)
	box(g, STEEL, 0, 1.434, 0, 1.978, 1.462, .125)
	slab(g, METAL, 0, 2.167, 0, 2.023, .063, .192, .011)
	box(g, STEEL, 0, .688, 0, 1.976, .039, .156)
	for side in ([?]f64{-1, 1}) {
		x := .941 * side
		box(g, METAL, x, 1.076, 0, .069, 2.152, .16)
		box(g, STEEL, x, .023, 0, .139, .045, .505)
		box(g, METAL, x, .108, 0, .084, .143, .197)
		for dir in ([?]f64{-1, 1}) {
			rod(g, METAL, x, .045, .19 * dir, x, .063, .19 * dir, .019, 6)
		}
		face := group(g, 0, 1.436, .067 * side, 0 if side == 1 else math.PI)
		box(face, RUBBER, 0, 0, 0, 1.814, 1.395, .024)
		box(face, ENAMEL, 0, 0, .012, 1.793, 1.366, .018)
		box(face, METAL, 0, 0, .032, .024, 1.371, .023)
		box(face, METAL, 0, -.661, .027, 1.82, .033, .031)
		box(face, METAL, 0, .661, .027, 1.82, .033, .031)
		for dir in ([?]f64{-1, 1}) {
			paper := (index + (0 if side > 0 else 2) + (0 if dir < 0 else 1)) % len(papers)
			cx := dir * .449
			relief(face, Carving(int(Carving.Journey) + paper), papers[paper], cx, .006, .024, .856, 1.205, 0, 0, .003 * side * dir)
			for corner in ([?]f64{-1, 1}) {
				rod(face, METAL, cx + corner * .375, .578, .024, cx + corner * .375, .578, .03, .009, 6)
			}
			box(face, STEEL, cx, .636, .043, .121, .018, .011)
		}
	}
}

// Sweep a closed side profile across a shallow bowl, turning the edges of
// the moulded seat forward along the backrest and up along the cushion.
shell :: proc() -> ^Geometry {
	path := [?][2]f64{{.337, .537}, {.37, .552}, {.427, .547}, {.447, .514}, {.451, .447}, {.422, .244}, {.43, .171}, {.469, .13}, {.525, .128}, {.613, .105}, {.729, .068}, {.783, .052}, {.799, .031}, {.793, .008}, {.77, .002}, {.686, .024}, {.568, .065}, {.46, .082}, {.411, .106}, {.384, .179}, {.39, .373}, {.407, .478}, {.387, .504}, {.328, .508}}
	columns := [?]f64{-1, -.962, -.82, -.5, 0, .5, .82, .962, 1}
	m := new_mold()
	for point, i in path {
		y, z := expand_values(point)
		back := clamp((y - .43) / .13, 0, 1)
		for p, j in columns {
			edge := p * p
			wobble := (back * .057 + (1 - back) * .029) * edge
			lip := -.012 if abs(p) == 1 else 0
			w := .239 - .022 * back - .015 * (max(.75, y) - .75) / .05
			vertex(&m, {
				w * p,
				y + (wobble + lip) * (1 - back) - .028 * math.pow(edge, 4) * back,
				z + (wobble + lip) * back - .019 * math.pow(edge, 3) * (1 - back),
			})
			if j == 0 {
				continue
			}
			a := i * len(columns) + j - 1
			b := ((i + 1) % len(path)) * len(columns) + j - 1
			triangle(&m, a, a + 1, b)
			triangle(&m, b, a + 1, b + 1)
		}
	}
	// Duplicate the perimeter for a sharp edge and triangulate the curved end caps.
	for side in ([?]int{0, len(columns) - 1}) {
		base := len(m.positions)
		outline: [len(path)][2]f64
		for &point, i in outline {
			corner := m.positions[i * len(columns) + side]
			append(&m.positions, corner)
			point = {f64(corner.y), f64(corner.z)}
		}
		corners := triangulate(outline[:])
		for i := 0; i < len(corners); i += 3 {
			a, b, c := base + corners[i], base + corners[i + 1], base + corners[i + 2]
			if side == 0 {
				triangle(&m, a, c, b)
			} else {
				triangle(&m, a, b, c)
			}
		}
	}
	return cast_mold(m)
}

seating :: proc(parent: ^Node, z: f64, count: int, seat: ^Geometry, tint: Paint) {
	length := f64(count) * benches.PITCH
	if parent.position.x == 0 {
		block(0, z, 2 * benches.HALF_DEPTH, length + .11, benches.HEIGHT)
	}
	g := group(parent, 0, 0, z, math.PI / 2)
	for x in ([?]f64{length * .382, -length * .382}) {
		slab(g, STEEL, x, .052, 0, .104, .098, .955, .024)
		for side in ([?]f64{-1, 1}) {
			box(g, RUBBER, x, .016, side * .425, .126, .031, .169)
			rod(g, METAL, x, .086, side * .421, x, .112, side * .421, .015, 6)
			box(g, STEEL, x, .211, side * .232, .069, .322, .126, -.225 * side)
		}
		box(g, STEEL, x, .302, 0, .067, .072, .988)
	}
	for side in ([?]f64{-1, 1}) {
		row := group(g, 0, 0, side * .041, math.PI if side < 0 else 0)
		box(row, STEEL, 0, .34, .266, length + .047, .079, .193)
		box(row, METAL, 0, .342, .373, length + .038, .019, .025)
		for i in 0 ..< count {
			x := (f64(i) - (f64(count) - 1) * .5) * benches.PITCH
			middle := AMBER if i % 2 == 1 else OCHRE
			put(row, seat, tint if i == 0 || i == count - 1 else middle, {x, 0, 0})
			box(row, STEEL, x, .386, .245, .285, .044, .199)
			for sx in ([?]f64{-1, 1}) {
				rod(row, METAL, x + .135 * sx, .68, .056, x + .135 * sx, .68, .108, .009)
			}
		}
		for i in 0 ..= count {
			if i != 0 && i != count && i % 2 == 1 {
				continue
			}
			x := (f64(i) - f64(count) * .5) * benches.PITCH
			box(row, STEEL, x, .403, .271, .039, .124, .138)
			rod(row, METAL, x, .401, .24, x, .608, .129, .019)
			rod(row, METAL, x, .421, .309, x, .614, .405, .019)
			slab(row, RUBBER, x, .618, .266, .05, .045, .355, .02)
		}
	}
}

newspaper :: proc(g: ^Node) {
	print := label(.Newspaper)
	print.normal_map, print.relief, print.aging = File("paper-normal"), .7, 2
	box(g, Paint{0xaf9d7e, .65, .1, 0}, .374, .449, -3.97, .22, .012, .165, 0, .17, .142)
	sheet(g, print, .374, .458, -3.97, .165, .22, math.PI / 2 + .17, -math.PI / 2 - .142)
}

umbrella :: proc(g: ^Node, x: f64, z: f64, rotation: f64) {
	u := group(g, x, .016, z, rotation)
	u.angles.z = .216
	BLUE :: Paint{0x253251, .71, 0, 0}
	TIP :: Paint{0x685846, .48, .12, 0}
	rod(u, METAL, 0, 0, 0, 0, .761, 0, .006)
	rod(u, RUBBER, 0, -.012, 0, 0, .038, 0, .008)
	for i in 0 ..< 9 {
		a := f64(i) * 2 * math.PI / 9
		dx := .034 * math.cos(a)
		dz := .034 * math.sin(a)
		rod(u, BLUE, dx * .17, .077, dz * .17, dx * .84, .626, dz * .84, .014, 6)
		rod(u, BLUE, dx * .84, .626, dz * .84, dx, .718 + math.cos(a * 7) * .013, dz, .017, 6)
	}
	rod(u, TIP, 0, .59, 0, 0, .617, 0, .047)
	handle := [?][3]f64{{0, .744, 0}, {0, .84, 0}, {.012, .871, 0}, {.057, .88, 0}, {.081, .863, 0}, {.081, .834, 0}}
	tube(u, TIP, handle[:], 16, .012, 8)
}

@(private="package")
build_station :: proc(scene, local: ^Node) -> (equipment: ^Node) {
	prints := [4]^Material{poster(.Poster_Journey, .14), poster(.Poster_Noodles, .13), poster(.Poster_Festival, .11), poster(.Poster_Fares, .16)}
	g := group(scene, 0, 0, 0)
	install_signs(g)
	install_vending(g, build_concourse(scene, prints))
	seat := shell()
	for z in ([?]f64{-44, -20, -4, 28, 44}) {
		seating(local, z, 6, seat, STRAW)
	}
	for z, i in ([?]f64{-35, -28, -11, 5, 12, 20, 35}) {
		display(local, z, prints, i % 4)
	}
	for z in benches.places {
		seating(g, z, benches.SEATS, seat, STRAW if z < 0 else AMBER)
	}
	newspaper(g)
	umbrella(g, .394, 7.917, -.3)
	umbrella(g, -.171, -2.483, -math.PI / 2)
	for z, i in ([?]f64{-38.12, -21.67, -6.56, 1.52, 12.68, 27.4, 42.41}) {
		display(g, z, prints, (i * 3 + 2) % 4)
	}
	return g
}
