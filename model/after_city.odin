#+private file
package model

import "core:math"

CONCRETE :: Paint{0x716b5e, .91, .06, 0}
IRON :: Paint{0x4b3426, .76, .52, 0}
VOID_WALL :: Paint{0x292821, .93, .03, 0}

// The original buildings are hollow: individual wall bays, a rear plane and
// a roof. Add depth behind torn panels to retain the silhouettes of rooms.
broken_bay :: proc(wall: ^Node, rand: ^Random, open: bool) {
	w := wall.scale.x
	h := wall.scale.y
	recess := group(wall.parent, wall.position.x, wall.position.y, wall.position.z, wall.angles.y)
	wall.hidden = true
	box(recess, VOID_WALL, 0, 0, -1.61, w, h, .17)
	box(recess, CONCRETE, 0, -h / 2 + .11, -.78, w, .22, 1.72)
	for sign in ([?]f64{-1, 1}) {
		box(recess, VOID_WALL, sign * (w * .5 - .09), 0, -.88, .16, h, 1.48)
		if !open || random(rand) < .58 {
			box(recess, CONCRETE, sign * (w * .5 - .09), 0, -.09, .18, h, .26)
		}
	}
	remains := .12 if open else .38
	m := new_mold()
	for i in 0 ..= 10 {
		x := (f64(i) / 10 - .5) * w
		top := h * (-.42 + random(rand) * remains + .064 * abs(f64(i) - 5))
		vertex(&m, {x, -.49 * h, 0})
		vertex(&m, {x, top, -.08 * random(rand)})
		if i > 0 {
			triangle(&m, i * 2 - 2, i * 2, i * 2 + 1)
			triangle(&m, i * 2 - 2, i * 2 + 1, i * 2 - 1)
		}
	}
	put(recess, cast_mold(m), CONCRETE, 0)
	if !open {
		box(recess, IRON, 0, h * .31, -.05, w, .094, .11)
		box(recess, IRON, random(rand) - .5, .12, -.06, .08, h * .68, .08, -.19, 0, random(rand) * .27)
	}
	for _ in 0 ..< 3 {
		x := (random(rand) - .5) * w
		rod(recess, IRON, x, -.38 * h, -.072, x + random(rand) * .37, -.51 + random(rand) * 1.16, .33 * random(rand), .019, 4)
	}
}

cut_roof :: proc(g: ^Node, w, d, h, side, gap, depth: f64, rand: ^Random) {
	edge := w * .5
	corner := (edge - gap) * side
	slab: Outline
	line_to(&slab, -edge * side, 0)
	line_to(&slab, corner, 0)
	for i in 1 ..= 12 {
		step := f64(i) / 12
		x := corner + side * (gap * step + (random(rand) - .5) * .51)
		y := depth * (.53 * math.sqrt(step) + .47 * step) + random(rand) * .37
		line_to(&slab, x, y)
		if i % 2 == 1 {
			rod(g, IRON, x, h, -y - .42, x + .04, h + random(rand) * .5 - .3, -y + .54, .022, 4)
		}
	}
	line_to(&slab, edge * side, depth + .41)
	line_to(&slab, edge * side, d)
	line_to(&slab, -edge * side, d)
	put(g, extruded_geometry(slab[:], .24), CONCRETE, {0, h - .13, 0}, {-math.PI / 2, 0, 0})
	box(g, CONCRETE, corner, h - 1.38, -.066, .22, 2.79, .28)
	box(g, CONCRETE, edge * side, h - 1.35, -depth, .29, 2.84, .33)
	for _ in 0 ..< 4 {
		x := corner + random(rand) * .15
		rod(g, IRON, x, h - .05, -.04, x + random(rand) * .28, h + .32 + random(rand) * .75, -.16, .02, 4)
	}
}

ruin_building :: proc(g: ^Node, grove: ^Grove, rand: ^Random) {
	rear := g.children[0]
	facades, has_facades := rear.finish.(^Material)
	if !has_facades || facades.metalness_map == nil || abs(rear.angles.y - math.PI) > .01 {
		return
	}
	w := rear.scale.x
	h := rear.scale.y
	d := -rear.position.z
	near := abs(g.position.x) < 38
	old := snapshot(g)
	front: ^Node
	for m in old {
		if m.finish == facades && abs(m.position.z) < .001 && m != rear {
			front = m
			break
		}
	}
	if front == nil || d < 7 {
		return
	}
	floor := front.scale.y
	side := -1.0 if random(rand) < .5 else 1
	missing := front.scale.x * (2 if w > 9 && random(rand) < .4 else 1)
	depth := d / nearest(d / 3.43)
	broken := random(rand) < .46
	z := g.position.z
	sun_gap := g.position.x > 0 && z > -55 && z < -9
	outage := random(rand) < .76
	for m in old {
		x, y, local_z := expand_values(m.position)
		if m == rear || is_group(m) {
			continue
		}
		by_corner := side * x > w / 2 - missing - .04 && local_z > -depth - .02
		if m.finish == facades {
			if broken && by_corner && y > h - floor {
				broken_bay(m, rand, true)
			} else if near && y > 4 && abs(x) <= w / 2 && random(rand) < .13 {
				broken_bay(m, rand, false)
			}
			continue
		}
		if broken && (y >= h || (y > h - floor && by_corner)) {
			m.hidden = true
			continue
		}
		// Lose the printed face first, leaving the corroded steel lightbox.
		if material, ok := m.finish.(^Material); ok && outage && material.decal && m.geometry.shape == .Plane {
			m.hidden = true
		}
		if broken && y + m.scale.y / 2 >= h && by_corner && m.scale.y > floor + .2 {
			cut := min(floor, m.scale.y - .13)
			m.scale.y -= cut
			m.position.y -= cut * .5
		}
	}
	if broken {
		cut_roof(g, w, d, h, side, missing, depth, rand)
	}

	// Vegetation roots in the roof slab and spreads down the rain paths.
	roof := h + g.position.y
	at := placement(g)
	if random(rand) < (.73 if near else .42) {
		point := at.axes * [3]f64{-side * w * .27, h + .07, -d * .39} + at.origin
		height := 1.1 + random(rand) * 1.2 if sun_gap else 2.2 + random(rand) * 4.35
		plant_tree(grove, point.x, point.y, point.z, height, true)
	}
	if !near {
		return
	}
	for i in 0 ..< 8 {
		x := (random(rand) - .5) * (w - .36)
		lost := broken && side * x > w / 2 - missing
		top := h - floor + .15 if lost else h + .34
		size := .72 + random(rand) * 1.29
		p := at.axes * [3]f64{x, top, -.17} + at.origin
		plant_cluster(grove, p, size, false, 6)
		if i % 2 == 0 {
			continue
		}
		count := int(3 + 6 * random(rand))
		mouth := at.axes * [3]f64{x, top, .35} + at.origin
		tendril := make([dynamic][3]f64, context.temp_allocator)
		append(&tendril, p, mouth)
		for j in 0 ..< count {
			mouth.x -= math.sign(g.position.x) * .071
			mouth.y = min(roof + .33, mouth.y) - .52
			mouth.z += random(rand) * .37 - .185
			append(&tendril, mouth)
			plant_cluster(grove, mouth, size * (1 - .69 * f64(j) / f64(count)), false, 4, 1.72)
		}
		plant_vine(grove, tendril[:])
	}
}

concrete_garden :: proc(grove: ^Grove, rand: ^Random) {
	for side in ([?]f64{1, -1}) {
		x := 8.51 if side > 0 else -16
		for j in 0 ..< 2 {
			for z := -86.0; z < 92; z += 4.3 + random(rand) * 6.7 {
				offset := 1.57 + f64(j) * 3.95 + random(rand) * 1.93
				gap := side > 0 && z < 3.5 && z > -13
				height := 9.82 + random(rand) * 2.93 if gap else 11.75 + random(rand) * 7.53
				plant_tree(grove, x + side * offset, -7.5, z, height, j > 0 || abs(z) > 56)
			}
		}
		// Small colonies along the expansion joints in the viaduct. Low plants
		// on the sun side preserve openings below the overhanging tree crowns.
		for z := -66.0; z < 66; z += 1.43 + random(rand) * 3.89 {
			tall := random(rand) < .21 && !(side > 0 && z > -7 && z < 9)
			p := [3]f64{x, .04, z}
			if tall {
				plant_tree(grove, p.x, p.y, p.z, 1.86 + random(rand) * 2.89, true)
			}
			for _ in 0 ..< 3 {
				plant_cluster(grove, p, .56 + random(rand) * 1.1, true, 6)
				p.z += .33 + random(rand) * .49
			}
			if tall || random(rand) < .37 {
				p.x -= .21 * side
				plant_cluster(grove, p, 1.27, true, 5, 1.65)
			}
		}
	}
}

@(private="package")
after_city :: proc(root: ^Node) {
	forest := new_node()
	grove := plant_grove(forest)
	rand := Random(991877)
	plant_track_tree(&grove, 7.84, -.85, 1, 1)
	plant_track_tree(&grove, 7.91, -12.84, 1.15, -1)
	for item in root.children {
		if item.geometry == nil && item.position.y == -7.5 && abs(item.position.x) > 17 {
			ruin_building(item, &grove, &rand)
		}
	}
	concrete_garden(&grove, &rand)
	// Where each stands in x and z, and how high it grows.
	saplings := [?][3]f64{
		{7.5, -47.25, 8.56}, {7.72, -28.08, 5.6}, {7.89, 24.63, 8.92}, {7.14, 41.45, 6.45},
		{-7.47, 11.52, 7.82}, {-7.11, 34.05, 8.04}, {2.6, -60.3, 12.04}, {-3.27, -62.6, 9.34},
		{.35, -73, 15.5}, {3.87, 58, 9.58}, {-4.63, 63.2, 11.32}, {.08, 70.1, 14.5},
	}
	for entry in saplings {
		x, z, height := expand_values(entry)
		plant_tree(&grove, x, -1.47, z, height)
	}
	add(root, forest)
}
