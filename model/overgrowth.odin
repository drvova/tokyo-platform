#+private file
package model

import "../stairs"
import "core:math"
import "core:math/linalg"

// Leaves of all plants that root in the station, as one mesh.
Growth :: struct {
	root:   ^Node,
	rand:   Random,
	stem:   ^Material,
	leaves: Mold,
}

// Cells of `Artwork.Foliage`.
Species :: enum {
	Ivy,
	Shrub,
	Fern,
	Grass,
}

// Each leaf has its own color, rake, curvature and roll.
blade :: proc(
	g: ^Growth,
	at: [3]f64,
	species: Species,
	angle, length, width, elevation, bend, tint: f64,
	roll := 0.0,
	is_straw := false,
) {
	PALETTE := [9]Color{
		0x89ad2b, 0x3b701d, 0x86ae26, 0xa6c639, 0x548e14, 0x639d2a, 0x287133, 0xc4c946, 0x4c8f23,
	}
	base := len(g.leaves.positions)
	direction := [3]f64{math.cos(angle) * math.cos(elevation), math.sin(elevation), math.sin(angle) * math.cos(elevation)}
	side := linalg.mul(linalg.quaternion_angle_axis_f64(roll, direction), [3]f64{-math.sin(angle), 0, math.cos(angle)})
	color := linear(0xe8c784 if is_straw else PALETTE[int(tint * len(PALETTE)) % len(PALETTE)])
	color *= .59 + random(&g.rand) * .72
	segments := 1 if species == .Grass else 2
	column, row := f64(int(species) % 2), f64(int(species) / 2)
	for i in 0 ..= segments {
		t := f64(i) / f64(segments)
		position := at + direction * (length * t)
		position.y -= length * bend * t * t
		for s in ([?]f64{-1, 1}) {
			vertex(&g.leaves, position + side * (s * width * .5))
			append(&g.leaves.colors, narrow(color * (.69 + t * .45)))
			append(&g.leaves.uvs, [2]f32{f32((column + .5 + .49 * s) * .5), f32(1 - (row + .994 - t * .988) * .5)})
		}
		if i > 0 {
			a := base + (i - 1) * 2
			triangle(&g.leaves, a, a + 1, a + 2)
			triangle(&g.leaves, a + 1, a + 3, a + 2)
		}
	}
}

leaf :: proc(g: ^Growth, at: [3]f64, size, angle, tint: f64) {
	rand := &g.rand
	length := size * range(rand, .72, 1.38)
	width := length * range(rand, .79, 1.04)
	elevation := range(rand, -1.1, .12)
	blade(g, at, .Ivy, angle, length, width, elevation, .27, tint, range(rand, -.86, .86))
}

strand :: proc(g: ^Growth, x, y, z, length: f64, size := .124) {
	SPREAD :: .07
	rand := &g.rand
	n := int(math.ceil(length / .066))
	at := [3]f64{x, y, z}
	phase := random(rand) * math.TAU
	lean := range(rand, -.19, .19)
	tint := random(rand)
	for j in 1 ..= n {
		t := f64(j) / f64(n)
		next := [3]f64{
			x + lean * length * t + SPREAD * math.sin(t * 8 + phase),
			y - length * t,
			z + SPREAD * math.cos(t * 9 + phase),
		}
		if j % 3 == 0 || j == n {
			rod(g.root, g.stem, at.x, at.y, at.z, next.x, next.y, next.z, .0045 * (1.18 - t * .81), 4)
			at = next
		}
		if random(rand) < .08 {
			continue
		}
		a := phase + f64(j) * 2.32
		h := size * (1.25 - t * .63)
		leaf(g, next, h, a, tint + .28 * random(rand))
		if random(rand) < .43 {
			leaf(g, next, h * .86, a + 2.7, tint + .33 * random(rand))
		}
	}
}

curtain :: proc(g: ^Growth, x, y, z, width, length: f64, count: int) {
	rand := &g.rand
	for _ in 0 ..< count {
		from := [3]f64{x + range(rand, -.12, .12), y + range(rand, -.04, .06), z + range(rand, -width, width)}
		reach := length * range(rand, .22, 1.14)
		strand(g, from.x, from.y, from.z, reach, range(rand, .088, .18))
	}
}

crown :: proc(g: ^Growth, x, y, z, height: f64, is_fern := false) {
	rand := &g.rand
	tint := random(rand)
	n := 10 if is_fern else 13
	for k in 0 ..< n {
		length := height * range(rand, .77, 1.45)
		bend := range(rand, .18, .38)
		tone := tint + random(rand) * .19
		blade(
			g,
			{x, y, z},
			.Fern if is_fern else .Shrub,
			f64(k) * 2.399 + z,
			length,
			length * (.47 if is_fern else .34),
			.59 + .94 * f64(k) / f64(n),
			bend,
			tone,
			range(rand, -.65, .65),
		)
	}
}

spray :: proc(g: ^Growth, x, y, z, height: f64) {
	rand := &g.rand
	angle := random(rand) * math.TAU
	tint := random(rand)
	is_dry := random(rand) < .042
	for i in 0 ..< 3 {
		at := [3]f64{x + range(rand, -.06, .06), y - .034, z + range(rand, -.06, .06)}
		length := height * range(rand, .7, 1.31)
		width := min(.56, height) * range(rand, .74, 1.24)
		elevation := range(rand, .94, 1.54)
		blade(g, at, .Grass, angle + f64(i) * 2.08, length, width, elevation, .02, tint + f64(i) * .04, 0, is_dry)
	}
}

// Ivy on the tops of the cabinets that still stand.
drape_gate :: proc(g: ^Growth, node: ^Node, side: f64) {
	if node.hidden {
		return
	}
	rand := &g.rand
	if !is_group(node) && node.position.y == 1.246 && random(rand) >= .2 {
		p := world_position(node)
		if p.y >= .6 {
			curtain(g, p.x - .09 * side, p.y, p.z, .24, range(rand, .45, 1.18), 5)
			for _ in 0 ..< 5 {
				z := p.z + range(rand, -.22, .22)
				crown(g, p.x, p.y - .03, z, range(rand, .12, .38))
			}
		}
	}
	for child in node.children {
		drape_gate(g, child, side)
	}
}

cover_side :: proc(g: ^Growth, side: f64) {
	sin, cos := math.sin_f64, math.cos_f64
	rand := &g.rand
	// Airborne roots descend through the missing skylights. Keep clear space
	// over the walking line; long curtains cling to the two edges instead.
	for _ in 0 ..< 41 {
		z := range(rand, -48, 48)
		x := side * range(rand, 4.045, 4.1)
		length := range(rand, .6, 2.96)
		curtain(g, x, 4.066, z, .79, length, int(range(rand, 3, 9)))
	}
	for _ in 0 ..< 22 {
		z := range(rand, -48, 48)
		curtain(g, side * 1.32, 3.35, z, .54, range(rand, .48, 1.18), 4)
	}
	for gate in snapshot(g.root) {
		if is_group(gate) && gate.position.x == 3.9 * side {
			drape_gate(g, gate, side)
		}
	}
	for i in 0 ..< 1620 {
		z := range(rand, -54, 54)
		x := side * range(rand, 3.51, 4.21)
		pond := puddle_margin(x, z)
		if pond > .23 {
			continue
		}
		is_open := z > -2 && z < 13
		h := max(.084, .3 + .21 * sin(z * 1.37) + .17 * sin(z * 3.6) + .1 * sin(z * 5.8))
		h *= .39 if is_open else .52 if pond > -.1 else .84
		spray(g, x, 0, z, h * range(rand, .55, 1.4))
		if i % 4 == 0 {
			crown(g, x, 0, z, h * range(rand, .6, 1.45), i % 12 == 0)
		}
	}
	// Tall sedges occupy the outside bank. Leave the rails visible below.
	for i in 0 ..< 1300 {
		z := range(rand, -77, 77)
		x := side * range(rand, 7.57, 8.31)
		h := range(rand, .13, .85) + max(0, sin(z * .91)) * .48
		spray(g, x, TRACK_WATER - .1, z, h + .12)
		if i % 6 == 0 {
			crown(g, x, TRACK_WATER - .082, z, min(.91, h * .94))
		}
	}
	for _ in 0 ..< 390 {
		x := range(rand, -15.4, -8.55)
		z := range(rand, -53, 53)
		patch := .45 + .29 * sin(z * 1.14 + cos(x * 1.89)) + .21 * cos(x * 2.62 - z * .42)
		spray(g, x, 0, z, range(rand, .12, 1.2) * patch)
	}
	for i in 0 ..< 170 {
		z := range(rand, -52, 52)
		x := side * (range(rand, .22, .94) if random(rand) < .5 else range(rand, 2.64, 3.63))
		if puddle_margin(x, z) > .06 || abs(x) < 1.1 && z > -20 && z < -11.7 {
			continue
		}
		h := range(rand, .08, .65)
		for _ in 0 ..< 7 {
			u := x + range(rand, -.2, .2)
			v := z + range(rand, -.56, .56)
			spray(g, u, 0, v, h * range(rand, .31, 1.13))
		}
		if i % 2 == 0 {
			crown(g, x, 0, z, h * range(rand, .51, 1.22), i % 4 == 0)
		}
	}
	for _ in 0 ..< 66 {
		x := side * range(rand, 1.01, 2.8)
		z := range(rand, -52.7, 52.7)
		if puddle_margin(x, z) > 0 {
			continue
		}
		for k in 0 ..< 6 {
			v := z + range(rand, -.031, .031)
			spray(g, x + .07 * f64(k), 0, v, range(rand, .06, .21))
		}
	}
}

// Column-climbing stems and roots erupting from the joints of the paving.
climb_column :: proc(g: ^Growth, z: f64) {
	sin, cos := math.sin_f64, math.cos_f64
	rand := &g.rand
	for j in 0 ..< 6 {
		phase := random(rand) * math.TAU
		at := [3]f64{0, 0, z}
		for k in 0 ..< 50 {
			t := f64(k) / 50
			angle := phase + t * 5.2 + .3 * sin(10 * t + f64(j))
			r := .242 + .074 * math.pow(sin(t * 17 + f64(j)), 2)
			next := [3]f64{r * cos(angle), t * 3.55, z + r * sin(angle)}
			rod(g.root, g.stem, at.x, at.y, at.z, next.x, next.y, next.z, .012 * (1.7 - t), 5)
			if random(rand) < .87 {
				size := range(rand, .07, .186)
				turn := angle + range(rand, -1.25, 1.25)
				leaf(g, next, size, turn, f64(j) * .2 + .35 * random(rand))
			}
			at = next
		}
		length := range(rand, .48, 1.92)
		at = {.21 * cos(phase), .082, z + .21 * sin(phase)}
		for k in 1 ..= 15 {
			t := f64(k) / 15
			angle := phase + .12 * sin(f64(k) * .85)
			next := [3]f64{(.21 + length * t) * cos(angle), .012 + .06 * math.pow(1 - t, 4), z + (.21 + length * t) * sin(angle)}
			rod(g.root, g.stem, at.x, at.y, at.z, next.x, next.y, next.z, .036 * (1 - t) + .005, 6)
			if random(rand) < .58 {
				spray(g, next.x, 0, next.z, range(rand, .12, .32))
			}
			at = next
		}
		x := range(rand, -.36, .36)
		v := z + range(rand, -.52, .52)
		crown(g, x, 0, v, range(rand, .32, .91), j % 2 == 0)
	}
}

@(private="package")
grow_over :: proc(root: ^Node) {
	growth := Growth{
		root   = root,
		rand   = 832177,
		leaves = new_mold(),
		stem   = new_material({tint = linear(0x494125), roughness = .95, scan = scan(.Mineral, 1), organic = true}),
	}
	g := &growth
	rand := &g.rand
	cover_side(g, -1)
	cover_side(g, 1)
	for z in ([?]f64{-7.25, -12.25, -17.25, -27.25, -32.25, -38, -43}) {
		curtain(g, -4.53, 2.4, z, 1.43, 2.26, 16)
		for _ in 0 ..< 17 {
			x := range(rand, -5.9, -4.63)
			v := z + range(rand, -1.52, 1.52)
			crown(g, x, 2.41, v, range(rand, .23, .73))
		}
	}
	for x in ([?]f64{-4.98, -6.96}) {
		for _ in 0 ..< 12 {
			u := x + range(rand, -.37, .37)
			strand(g, u, 2.36, -2.22, range(rand, .46, 2.35))
		}
	}
	for i in 0 ..< 40 {
		x := range(rand, -7.28, -4.71)
		z := range(rand, -3.66, -2.49)
		crown(g, x, 2.42, z, range(rand, .23, .62), i % 3 == 0)
	}
	// A low, continuous fringe, with large leaf clusters in the deeper pockets.
	for i in 0 ..< 5400 {
		x := range(rand, -4.2, 4.2)
		z := range(rand, -53.9, 53.9)
		d := puddle_margin(x, z)
		if d > .028 || d < -.39 || abs(x) < 1 && z < -11.8 && z > -19.7 {
			continue
		}
		h := range(rand, .088, .226) * (.84 + .33 * math.sin(z * 4.52))
		spray(g, x, 0, z, h)
		if i % 5 == 0 {
			crown(g, x, 0, z, h * 1.12, i % 4 == 0)
		}
	}
	for z := -48.0; z <= 48; z += 8 {
		if z != -16 {
			climb_column(g, z)
		}
	}
	curtain(g, .48, 1.86, 4.33, 1.44, 1.86, 12)
	curtain(g, -.49, 1.85, -28.45, .69, 1.7, 8)
	curtain(g, .05, 3.09, 6.53, .26, 1.1, 6)
	// Over the end of the stairwell, and down both sides of the way in.
	for z in ([?]f64{-19.8, -12.18, -11.96}) {
		for _ in 0 ..< 19 {
			x := range(rand, -1.05, 1.05)
			if z > stairs.OPENING_END {
				x = math.lerp(math.sign(x) * .9, x, .15)
			}
			strand(g, x, 1.06, z, range(rand, .9, 2.64))
		}
	}
	for _ in 0 ..< 70 {
		// On the steps, beside those who walk down the middle.
		x := range(rand, -.9, .9)
		x = math.lerp(math.sign(x) * .9, x, .2)
		z := range(rand, -19.4, -12.4)
		spray(g, x, stairs.tread(z), z, range(rand, .1, .36))
	}
	// Seed banks run along the far platform curb, with smaller tufts around
	// their edges. Leave some stretches of old paving completely exposed.
	for i in 0 ..< 92 {
		x := range(rand, -14.97, -8.83)
		z := range(rand, -51, 51)
		h := range(rand, .29, 1.14)
		for j in 0 ..< 21 {
			s := f64(j) / 21
			sin, cos := math.sincos(random(rand) * math.TAU)
			spray(g, x + cos * s * .58, 0, z + sin * s * 1.85, (1 - s * .73) * h * range(rand, .42, 1.12))
		}
		crown(g, x, 0, z, h, i % 2 == 0)
	}
	foliage := new_material({
		color_map        = picture(.Foliage),
		roughness        = .8,
		cutoff           = .34,
		look             = .Ground_Cover,
		organic          = true,
		sways            = true,
		two_sided        = true,
		colored_vertices = true,
	})
	put(root, cast_mold(g.leaves), foliage, 0)
}
