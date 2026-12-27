#+private file
package model

import "core:math"

GROUND :: -7.5
HALF_TURN :: math.PI * .5

METAL :: Paint{0x696966, .48, .6, 0}
BUFF :: Paint{0xd2cfc0, .7, .21, 0}
SHADE :: Paint{0x47423d, .82, .1, 0}
SILVER :: Paint{0xb8b8b0, .35, .67, 0}
ROOF :: Paint{0x8c9190, .73, .15, 0}
GLASS :: Paint{0x41505b, .3, .42, 0}
RAILING :: Paint{0x555758, .47, .47, 0}

// Of each kind of building, like the pictures of their fronts in art/city.odin.
@(rodata)
walls := [8]Paint{
	{0xc6b9a8, .85, .04, 0},
	{0xb0afa7, .85, .04, 0},
	{0x927965, .85, .04, 0},
	{0xd6d1c7, .85, .04, 0},
	{0x814f42, .85, .04, 0},
	{0xbdbdb2, .85, .04, 0},
	{0x8c9592, .85, .04, 0},
	{0xd2bf9f, .85, .04, 0},
}

City :: struct {
	rand:                                              Random,
	facades, bays, far_bays, boards, projecting_signs: Tiles,
	fan:                                               ^Material,
	next_board:                                        int,
}

billboard :: proc(city: ^City, g: ^Node, w: f64, h: f64, index: int) {
	width := min(9, w * .92)
	height := width * .25
	for k in ([?]f64{-.43, 0, .43}) {
		x := k * width
		box(g, METAL, x, h + height * .5 + .42, -.6, .095, height + .92, .11)
		rod(g, METAL, x, h + height + .68, -.6, x, h, -2.4, .048, 4)
		rod(g, RAILING, x, h + height + .79, -.56, x, h + height + 1.14, .12, .032, 5)
		box(g, SHADE, x, h + height + 1.07, .16, .44, .1, .18, -.35)
	}
	box(g, METAL, 0, h + height * .5 + .78, -.46, width + .09, height + .09, .2)
	raise(panel(g, city.boards, index, 0, h + height * .5 + .78, -.349, width, height))
}

equipment :: proc(rand: ^Random, g: ^Node, w: f64, d: f64, h: f64, style: int) {
	x := (1 if random(rand) < .5 else -1) * w * .24
	if random(rand) < .72 {
		top := range(rand, 1.85, 2.65)
		box(g, walls[style], x, h + top / 2, -.62 * d, w * .32, top, 3.25)
		box(g, ROOF, x, h + top, -.62 * d, w * .32 + .22, .12, 3.46)
		box(g, METAL, x, h + .93, -.62 * d + 1.67, .88, 1.86, .09)
		if random(rand) < .44 {
			// Stack the water tank and its steel bands without intersecting shells.
			base := h + top
			z := -.62 * d
			bottom := .2
			for t in ([?]f64{.25, 1.05, 1.85}) {
				rod(g, BUFF, x, base + bottom, z, x, base + t, z, .93, 12)
				bottom = t + .08
				rod(g, SILVER, x, base + t, z, x, base + bottom, z, .97, 12)
			}
			rod(g, BUFF, x, base + bottom, z, x, base + 2, z, .93, 12)
		}
	}
	if random(rand) < .65 {
		rod(g, METAL, -x, h, -d * .53, -x, h + 2.8, -d * .53, .04)
		for y in ([?]f64{h + 1.9, h + 2.5}) {
			z := -.53 * d
			rod(g, METAL, -x - .81, y, z, -x + .59, y, z, .026, 4)
			for i in 0 ..< 6 {
				rod(g, METAL, -x - .75 + f64(i) * .24, y, z - .43, -x - .75 + f64(i) * .24, y, z + .43, .014, 4)
			}
		}
	}
	for i in 0 ..< 3 {
		box(g, ROOF, -x, h + .44, -1.6 - 1.15 * f64(i), 1.5, .9, .88)
		box(g, SHADE, -x, h + .9, -1.6 - 1.15 * f64(i), 1.32, .06, .71)
	}
}

balcony :: proc(rand: ^Random, g: ^Node, w: f64, bays: int, y: f64, story: f64, style: int) {
	// End the slab at the facade plane so its ends never cover the side walls.
	DEPTH :: 1.155
	box(g, walls[style], 0, y + .05, DEPTH / 2, w, .21, DEPTH)
	box(g, GLASS if style == 0 || style == 2 else walls[style], 0, y + .68, 1.105, w, .84, .115)
	box(g, SILVER, 0, y + 1.24, 1.1, w + .06, .06, .07)
	for k in 0 ..= bays {
		x := (f64(k) / f64(bays) - .5) * w
		box(g, RAILING, x, y + .72, 1.165, .06, 1.09, .059)
		if k == 0 || k == bays {
			box(g, walls[style], x, y + story / 2, .54, .15, story, 1.14)
		} else {
			box(g, BUFF, x, y + story * .4, .56, .04, story * .77, .95)
		}
		if k == bays || random(rand) > .26 {
			continue
		}
		TOWELS := [3]Paint{BUFF, GLASS, walls[7]}
		// A clothes pole and towels peeking out above the balcony screen
		box(g, SILVER, x + 1.2, y + 1.79, .74, 1.82, .05, .05)
		for j in 0 ..< 3 {
			box(g, TOWELS[pick(rand, 3)], x + .67 + .53 * f64(j), y + 1.44, .77, .45, .74, .055, range(rand, -.15, .15))
		}
	}
}

building :: proc(city: ^City, scene: ^Node, side: f64, x: f64, z: f64, w: f64, floors: int, detailed: bool) {
	rand := &city.rand
	g := group(scene, side * x, GROUND, z, -side * HALF_TURN)
	style := pick(rand, len(walls))
	office := style == 1 || style == 3 || style == 6
	story := range(rand, 3.2, 3.48) if office else range(rand, 2.84, 3.14)
	h := f64(floors) * story
	d := range(rand, 8, 13)
	bays := max(2, int(nearest(w / range(rand, 2.45, 3.46))))
	across := int(nearest(d / 3.43))
	terrace := !office && random(rand) < .72
	shop := !terrace && random(rand) < .8
	// The atlas already contains the wall around each window. Use those
	// panels as the building envelope, with a blind panel closing the rear.
	// A second wall behind the glazing consumes the same depth values at range.
	panel(g, city.facades, style * 8 + 7, 0, h / 2, -d, w, h, math.PI)
	box(g, ROOF, 0, h + .045, -.5 * d, w + .45, .21, d + .38)
	if detailed {
		box(g, walls[style], 0, h + .33, .02, w + .1, .54, .17)
		box(g, METAL, 0, h + .59, .02, w + .17, .079, .22)
		if random(rand) < .91 {
			equipment(rand, g, w, d, h, style)
		}
		rod(g, METAL, -.48 * w, .14, .11, -.48 * w, h + .37, .11, .078)
		rod(g, SILVER, .478 * w, .14, .1, .478 * w, h + .4, .1, .05)
		if office {
			for col in 0 ..= bays {
				cx := w * (f64(col) / f64(bays) - .5)
				box(g, SILVER if style == 6 else walls[style], cx, h / 2, .094, .153, h + .12, .32)
			}
		}
	} else {
		box(g, ROOF, .21 * w, h + .98, -.61 * d, .37 * w, 1.96, 4)
	}
	fronts := city.bays if detailed else city.far_bays
	for floor in 0 ..< floors {
		y := story * f64(floor)
		cy := y + story / 2
		for col in 0 ..< bays {
			cx := w * ((f64(col) + .5) / f64(bays) - .5)
			variant := 5 if !office && random(rand) < .12 else pick(rand, 5)
			panel(g, fronts, style * 8 + variant, cx, cy, 0, w / f64(bays), story)
			if detailed && !terrace && floor > 0 && !office && random(rand) < .27 {
				ax := cx + w / f64(bays) * .2
				box(g, BUFF, ax, y + .39, .21, .83, .58, .41)
				box(g, city.fan, ax, y + .39, .421, .78, .54, .02)
				rod(g, BUFF, ax + .4, y + .36, .22, ax + .62, y + 1.55, .08, .047)
			}
		}
		for edge in ([?]f64{-1, 1}) {
			for i in 0 ..< across {
				variant := pick(rand, 5) if office || i == 0 else (6 if i % 2 == 0 else 7)
				panel(g, fronts, style * 8 + variant, edge * w / 2, cy, -d * (f64(i) + .5) / f64(across), d / f64(across), story, edge * HALF_TURN)
			}
		}
		if detailed {
			if terrace && floor > 0 {
				balcony(rand, g, w, bays, y, story, style)
			} else {
				box(g, walls[4] if style == 4 else ROOF, 0, y + .17, .12, w + .2, .25, .31)
				box(g, SILVER, 0, y + story - .38, .11, w + .12, .08, .28)
			}
		}
	}
	if detailed && shop {
		index := city.next_board % 12
		city.next_board += 1
		roof_board := h < 14 && random(rand) < .62
		if (roof_board && !(side > 0 && z < -8 && z > -45)) || (side > 0 && z > -20 && z < -12) {
			billboard(city, g, w, h, index)
		} else {
			width := min(w - .32, 6)
			y := min((3 + f64(index % 2)) * story, h - 1.04)
			box(g, METAL, 0, y, .46, width + .1, width * .25 + .1, .28)
			raise(panel(g, city.boards, index, 0, y, .612, width, width * .25))
		}
		direction := 1.0 if random(rand) < .5 else -1
		tip := direction * (w * .5 - .23)
		anchor := min(h - 1.05, 8.5 + .41 * f64(index % 4))
		for delta in ([?]f64{-1.7, 1.7}) {
			box(g, METAL, tip, anchor + delta, .23, .11, .1, .56)
		}
		box(g, METAL, tip, anchor, .82, .28, 4.67, 1.14)
		for face in ([?]f64{1, -1}) {
			raise(panel(g, city.projecting_signs, index, tip + face * .149, anchor, .82, 1.08, 4.52, face * HALF_TURN))
		}
	}
}

Tower :: struct {
	shape:   ^Geometry,
	surface: ^Material,
}

// With a parapet around its roof, and a machine room, a tank and a mast on it.
high_rise :: proc(scene: ^Node, tower: Tower, x, z, w, h, d: f64) {
	g := group(scene, x, GROUND, z)
	put(g, tower.shape, tower.surface, {0, h / 2, 0}).scale = {w, h, d}
	for side in ([?]f64{-1, 1}) {
		box(g, ROOF, 0, h + .45, side * (d / 2 - .15), w, .9, .3)
		box(g, ROOF, side * (w / 2 - .15), h + .45, 0, .3, .9, d - .6)
	}
	box(g, ROOF, w * .14, h + 2, d * .08, w * .42, 4, d * .6)
	box(g, SHADE, w * .14, h + 4.1, d * .08, w * .42 + .5, .2, d * .6 + .5)
	rod(g, BUFF, -w * .27, h + .6, -d * .2, -w * .27, h + 3.1, -d * .2, 1.3, 12)
	rod(g, METAL, w * .2, h + 4.2, 0, w * .2, h + 11, 0, .11, 5)
	for y in ([?]f64{8, 9.4}) {
		box(g, METAL, w * .2, h + y, 0, 1.5, .09, .09)
	}
}

@(private="package")
build_city :: proc(scene: ^Node) {
	city := City{
		rand             = 8715,
		facades          = facade_tiles(),
		boards           = billboard_tiles(),
		projecting_signs = projecting_sign_tiles(),
		fan              = label(.Air_Conditioner),
	}
	city.bays, city.far_bays = bay_tiles(city.facades, false), bay_tiles(city.facades, true)
	rand := &city.rand
	// A whole building per part beyond the first two blocks. This keeps the
	// disappearing silhouettes dense without thousands of tiny panes.
	towers: [4]Tower
	for artwork, i in ([4]Artwork{.High_Rise_1, .High_Rise_4, .High_Rise_5, .High_Rise_6}) {
		towers[i] = {
			carving(.Ribbon_Tower if artwork == .High_Rise_6 else .Tower),
			new_material({color_map = picture(artwork, rand), roughness = .48, metalness = .24, scan = scan(.Mineral, u32(i))}),
		}
	}
	for side in ([?]f64{1, -1}) {
		// North plaza and the low-rise blocks west of it leave a view of the
		// setting sun along the track. Tallest buildings line the south street.
		for row in 0 ..< 2 {
			z := -139.0
			for z < 129 {
				w := range(rand, 10, 18) if row != 0 else range(rand, 6.84, 13.92)
				plaza := side > 0 && row == 0 && z < 3 && z + w > -11
				if !plaza {
					x := (19 if side > 0 else 26.3) + range(rand, .2, 3.6) + f64(row) * 23
					north_rise := side > 0 && z < 6 && z > -122
					floors := (4 + pick(rand, 3) if row != 0 else 3 + pick(rand, 2)) if north_rise else (4 + pick(rand, 6) if row != 0 else 3 + pick(rand, 4 if side > 0 else 5))
					building(&city, scene, side, x, z + w / 2, w, floors, row == 0 && abs(z) < 85)
				}
				z += w + (range(rand, 5.35, 9.62) if random(rand) < .31 else range(rand, .36, 1.65))
			}
		}
		for row in 0 ..< 3 {
			for z := -196.0; z < 196; z += range(rand, 18, 27) {
				x := (76 if side > 0 else 85) + f64(row) * 38 + range(rand, 0, 9)
				h := range(rand, 12, .397 * x) if side > 0 else range(rand, 17, 46 + 13 * f64(row))
				tower := towers[pick(rand, len(towers))]
				high_rise(scene, tower, side * x, z, range(rand, 14, 24), h, range(rand, 11, 17))
			}
		}
	}
	for end in ([?]f64{-1, 1}) {
		for i in -3 ..= 3 {
			h := range(rand, 18, 46)
			tower := towers[pick(rand, len(towers))]
			high_rise(scene, tower, f64(i) * 18, end * range(rand, 201, 246), range(rand, 12, 16), h, range(rand, 11, 19))
		}
	}
	// Slender buildings enclosing the pedestrian street behind the arch.
	for side in ([?]f64{-1, 1}) {
		wing := group(scene, 30.1 if side == -1 else 31.7, GROUND, -2.88 + side * 6.03, -HALF_TURN)
		style := 3 if side == -1 else 4
		stories := 5 if side == -1 else 4
		h := f64(stories) * 3.1
		panel(wing, city.facades, style * 8 + 7, 0, h / 2, -9, 5.24, h, math.PI)
		panel(wing, city.facades, style * 8 + 7, side * 2.62, h / 2, -4.5, 9, h, side * HALF_TURN)
		box(wing, ROOF, 0, h, -4.51, 5.52, .25, 9.34)
		box(wing, walls[style], 1, h + 1.14, -5.2, 2.41, 2.28, 3.1)
		box(wing, METAL, -2.45, h / 2, .06, .12, h + .1, .24)
		for floor in 0 ..< stories {
			y := f64(floor) * 3.1 + 1.55
			for bay in ([?]f64{-1, 1}) {
				panel(wing, city.bays, style * 8 + pick(rand, 5), 1.31 * bay, y, 0, 2.62, 3.1)
			}
			for col in 0 ..< 3 {
				panel(wing, city.bays, style * 8 + pick(rand, 5), -side * 2.62, y, -1.5 - 3 * f64(col), 3, 3.1, -side * HALF_TURN)
			}
			box(wing, walls[style], 0, y - 1.37, .16, 5.28, .28, .54)
		}
		box(wing, METAL, 0, 6.8, .42, 5.13, 1.31, .14)
		raise(panel(wing, city.boards, 3 if side == -1 else 10, 0, 6.8, .5, 5.01, 1.23))
		box(wing, METAL, -side * 2.36, 9, .64, 1.02, 4.12, .37)
		raise(panel(wing, city.projecting_signs, 3 if side == -1 else 10, -side * 2.36, 9, .848, .94, 4.02))
	}

	// Two late-Showa houses with a deep eave and standing-seam roofs.
	SLATE :: Paint{0x475055, .54, .43, 0}
	gable := flat_geometry({{-3.25, 0}, {3.25, 0}, {0, 1.14}})
	// A single folded roof avoids overlapping end caps along the ridge.
	pitched_roof := extruded_geometry({{-3.88, 6.38}, {0, 7.74}, {3.88, 6.38}, {3.88, 6.58}, {0, 7.94}, {-3.88, 6.58}}, 6.03)
	for z in ([?]f64{-65.58, 16.37}) {
		house := group(scene, 23.7, GROUND, z, -HALF_TURN)
		style := 2 if z < 0 else 7
		panel(house, city.facades, style * 8 + 7, 0, 3.32, -6.5, 5.56, 6.64, math.PI)
		put(house, pitched_roof, SLATE, {3.015, 0, -3.25}, {0, -HALF_TURN, 0})
		for side in ([?]f64{-1, 1}) {
			for i in -5 ..= 5 {
				box(house, METAL, .54 * f64(i), 7.26, -3.25 + side * 1.94, .047, .11, 4.02, side * .337)
			}
			put(house, gable, walls[style], {side * 2.78, 6.64, -3.25}, {0, side * HALF_TURN, 0})
			for i in 0 ..< 2 {
				y := 1.66 + f64(i) * 3.32
				panel(house, city.bays, style * 8 + pick(rand, 5), 1.39 * side, y, 0, 2.78, 3.32)
				panel(house, city.facades, style * 8 + 7, side * 2.78, y, -1.27, 2.54, 3.32, side * HALF_TURN)
				panel(house, city.bays, style * 8 + 6, side * 2.78, y, -3.9, 2.72, 3.32, side * HALF_TURN)
				panel(house, city.facades, style * 8 + 7, side * 2.78, y, -5.88, 1.24, 3.32, side * HALF_TURN)
			}
		}
		rod(house, METAL, -3, 7.87, -3.25, 3, 7.87, -3.25, .11)
		rod(house, METAL, -2.9, 6.43, .68, 2.9, 6.43, .68, .082)
		rod(house, METAL, -1.5, 7.7, -3.25, -1.5, 10.07, -3.25, .037)
		rod(house, METAL, -2.45, 9.91, -3.25, -.65, 9.91, -3.25, .019)
		for i in 0 ..< 8 {
			rod(house, METAL, -2.43 + f64(i) * .24, 9.91, -3.74, -2.43 + f64(i) * .24, 9.91, -2.76, .017, 5)
		}
	}
}
