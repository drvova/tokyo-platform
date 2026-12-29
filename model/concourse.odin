// The concourse under the platform, from the stairs to the ticket gates.
#+private file
package model

import "../stairs"
import "../vending"
import "core:math"

ORANGE :: Paint{0xc4602a, .36, .05, 0}
PANEL :: Paint{0xc7c7be, .46, .08, 0}
STEEL :: Paint{0xa3a7a5, .32, .72, 0}
DARK :: Paint{0x2a2e2f, .5, .2, 0}
YELLOW :: Paint{0xdba61c, .55, .06, 0}
TUBE :: Paint{0xf4fbf4, .3, .05, 5}
TUBE_LIGHT :: [3]f64{1.12, 1.17, 1.1}
READER :: Paint{0x2e9fe0, .3, .1, 1.6}
CLOSED :: Paint{0xe2492c, .3, .1, 1.4}
@(private="package")
DAYLIGHT :: Paint{0xffe3b4, .8, 0, 1.7}

@(private="package")
CONCOURSE_HALF_WIDTH :: 3.7
BACK :: -38.0
GATES :: -32.4
HEIGHT :: CONCOURSE_HEIGHT
@(private="package")
CONCOURSE_HEIGHT :: stairs.CEILING - .1 - stairs.FLOOR // Up to the panels under the platform.

// Tiled from `base` up to the ceiling. `x` and `z` are the middle of its face.
wall :: proc(g: ^Node, tiles: ^Material, x, z, length, yaw: f64, base := 0.0) {
	TILES_WIDTH :: 2.1 // Of the whole picture, as in scripts/relief.js.
	face := group(g, x, 0, z, yaw)
	height := HEIGHT - base
	box(face, DARK, 0, base + height / 2, -.08, length, height, .15)
	front := sheet(face, tiles, 0, base + height / 2, 0, length, height)
	for &uv in front.geometry.uvs {
		// The shader makes the tiles of each picture differ, and so those of each wall.
		uv.x = uv.x * f32(length / TILES_WIDTH) + f32(math.mod(math.floor(abs(x * 31 + z * 17 + yaw * 7)), 64))
		uv.y = f32(1 - (1 - f64(uv.y)) * height / HEIGHT)
	}
	if base == 0 {
		box(face, DARK, 0, .06, .012, length, .12, .03)
	}
}

shell :: proc(g: ^Node) {
	LENGTH :: stairs.BOTTOM - BACK
	MIDDLE :: (stairs.BOTTOM + BACK) / 2
	WIDTH :: CONCOURSE_HALF_WIDTH * 2
	// Polished stone, in which the lamps show.
	floor := new_material({tint = linear(0xb9b7ae), roughness = .24, scan = scan(.Metal, 29)})
	JOINT :: Paint{0x77766f, .7, .05, 0}
	tiles := new_material({
		color_map     = File("wall-tiles"),
		normal_map    = File("wall-tiles-normal"),
		relief        = 1,
		roughness_map = File("wall-tiles-depth"),
		depth         = .012,
		cells         = {6, 16},
		roughness     = 1,
		scan          = scan(.Metal, 29),
	})
	ceiling := new_material({
		tint      = linear(PANEL.color),
		roughness = .7,
		metalness = PANEL.metalness,
		scan      = scan(.Metal, 29),
	})
	box(g, DARK, 0, -.11, MIDDLE, WIDTH, .2, LENGTH)
	paving(g, floor, 0, MIDDLE, WIDTH, LENGTH, 3.54)
	TILE :: .6
	for i in -6 ..= 6 {
		box(g, JOINT, f64(i) * TILE, .0005, MIDDLE, .005, .002, LENGTH)
	}
	for z := stairs.BOTTOM - TILE; z > BACK; z -= TILE {
		box(g, JOINT, 0, .0005, z, WIDTH, .002, .005)
	}
	box(g, ceiling, 0, HEIGHT + .05, MIDDLE, WIDTH, .1, LENGTH)
	// Under the platform, over the last of the stairs.
	box(g, ceiling, 0, HEIGHT + .085, (stairs.OPENING_END + stairs.BOTTOM) / 2, 1.94, .03, stairs.OPENING_END - stairs.BOTTOM)
	for z := stairs.BOTTOM - 1.2; z > BACK; z -= 1.2 {
		box(g, DARK, 0, HEIGHT - .001, z, WIDTH, .006, .014)
	}
	for i in -3 ..= 3 {
		box(g, DARK, f64(i) * 1.2, HEIGHT - .001, MIDDLE, .014, .006, LENGTH)
	}
	for s in ([?]f64{-1, 1}) {
		if s > 0 {
			wall(g, tiles, CONCOURSE_HALF_WIDTH, MIDDLE, LENGTH, -math.PI / 2)
		} else {
			// Up to the shop, and from there on.
			for ends in ([?][2]f64{{SHOP_ENDS[1], stairs.BOTTOM}, {BACK, SHOP_ENDS[0]}}) {
				wall(g, tiles, -CONCOURSE_HALF_WIDTH, (ends[0] + ends[1]) / 2, ends[1] - ends[0], math.PI / 2)
			}
		}
		block(s * (CONCOURSE_HALF_WIDTH + .5), MIDDLE, 1, LENGTH + 2, HEIGHT, stairs.FLOOR)
		// Beside the stairs, looking away from them.
		width: f64 = CONCOURSE_HALF_WIDTH - 1.05
		if s > 0 {
			wall(g, tiles, 1.05 + width / 2, stairs.BOTTOM, width, math.PI)
		} else {
			left, right := -CONCOURSE_HALF_WIDTH, -1.05
			for ends in ([?][2]f64{{left, TOILETS - TOILETS_WIDTH / 2}, {TOILETS + TOILETS_WIDTH / 2, right}}) {
				wall(g, tiles, (ends[0] + ends[1]) / 2, stairs.BOTTOM, ends[1] - ends[0], math.PI)
			}
			wall(g, tiles, TOILETS, stairs.BOTTOM, TOILETS_WIDTH, math.PI, TOILETS_HEIGHT)
			toilets(g)
		}
		for z := stairs.BOTTOM - 1.4; z > BACK + 1; z -= 2.6 {
			put(g, carving(.Batten), PANEL, {s * 1.85, HEIGHT, z})
			rod(g, TUBE, s * 1.85, HEIGHT - .075, z - .69, s * 1.85, HEIGHT - .075, z + .69, .02, 10)
			for end in ([?]f64{-1, 1}) {
				box(g, DARK, s * 1.85, HEIGHT - .07, z + end * .71, .06, .06, .04)
			}
			shine(g, {s * 1.85, HEIGHT - .08, z - .69}, {s * 1.85, HEIGHT - .08, z + .69}, TUBE_LIGHT, 7)
		}
	}
	wall(g, tiles, 0, BACK, WIDTH, 0)
	block(0, BACK - .5, WIDTH, 1, HEIGHT, stairs.FLOOR)
}

// Next to the foot of the stairs, along X.
TOILETS :: -2.4
TOILETS_WIDTH :: 1.9
TOILETS_HEIGHT :: 2.16

// A lit recess, with a door for men and one for women.
toilets :: proc(g: ^Node) {
	DEPTH :: .85
	t := group(g, TOILETS, 0, stairs.BOTTOM, math.PI)
	back := group(t, 0, 0, -DEPTH)
	box(back, PANEL, 0, TOILETS_HEIGHT / 2, -.05, TOILETS_WIDTH, TOILETS_HEIGHT, .1)
	box(t, PANEL, 0, TOILETS_HEIGHT + .03, -DEPTH / 2, TOILETS_WIDTH, .06, DEPTH)
	box(t, DARK, 0, .004, -DEPTH / 2, TOILETS_WIDTH, .01, DEPTH)
	signs := label(.Toilet_Doors, .3)
	for s, i in ([?]f64{-1, 1}) {
		box(t, PANEL, s * (TOILETS_WIDTH / 2 + .02), TOILETS_HEIGHT / 2, -DEPTH / 2, .04, TOILETS_HEIGHT, DEPTH)
		door := Paint{0x35648f, .42, .06, 0} if i == 0 else Paint{0xa8463c, .42, .06, 0}
		x := s * .25
		slab(back, door, x, 1, .02, .4, 2, .05, .006)
		put(back, carving(.Handle), STEEL, {x + s * .14, 1, .06})
		box(back, DARK, x, 2.03, .015, .46, .05, .05)
		face(back, signs, s * .69, 1.12, .006, .44, 1.056, i, 2, 1)
	}
	box(back, PANEL, 0, TOILETS_HEIGHT / 2, .2, .07, TOILETS_HEIGHT, .4)
	box(back, STEEL, 0, TOILETS_HEIGHT / 2, .402, .076, TOILETS_HEIGHT, .01)
	rod(t, TUBE, -.7, TOILETS_HEIGHT - .04, -.3, .7, TOILETS_HEIGHT - .04, -.3, .016, 10)
	shine(g, {TOILETS - .7, TOILETS_HEIGHT - .06, stairs.BOTTOM + .3}, {TOILETS + .7, TOILETS_HEIGHT - .06, stairs.BOTTOM + .3}, {.5, .52, .5}, 2)
	slab(t, DARK, 0, TOILETS_HEIGHT + .22, .05, 1.76, .36, .09, .01)
	raise(sheet(t, label(.Toilet_Sign, .6), 0, TOILETS_HEIGHT + .22, .097, 1.7, .319))
}

// Along the right wall, from the stairs on.
lockers :: proc(g: ^Node) {
	WIDTH, HEIGHT, DEPTH :: .42, .455, .5
	ROWS :: LOCKERS / LOCKER_COLUMNS
	BLUE :: Paint{0x2f6b9e, .38, .06, 0}
	FREE :: Paint{0x43d67a, .3, .05, 1.1}
	MIDDLE :: stairs.BOTTOM - .1 - WIDTH * LOCKER_COLUMNS / 2
	l := group(g, CONCOURSE_HALF_WIDTH, 0, MIDDLE, -math.PI / 2)
	numbers := label(.Locker_Numbers)
	box(l, DARK, 0, .05, DEPTH / 2 - .02, WIDTH * LOCKER_COLUMNS, .1, DEPTH - .04)
	box(l, PANEL, 0, .1 + HEIGHT * ROWS / 2, DEPTH / 2, WIDTH * LOCKER_COLUMNS, HEIGHT * ROWS, DEPTH)
	slab(l, DARK, 0, .1 + HEIGHT * ROWS + .115, DEPTH / 2, WIDTH * LOCKER_COLUMNS, .23, DEPTH + .02, .008)
	raise(sheet(l, label(.Locker_Sign, .6), 0, .1 + HEIGHT * ROWS + .115, DEPTH + .012, 1.9, .2))
	for i in 0 ..< LOCKERS {
		x := (f64(i % LOCKER_COLUMNS) - (LOCKER_COLUMNS - 1) / 2.) * WIDTH
		y := .1 + (f64(ROWS - 1 - i / LOCKER_COLUMNS) + .5) * HEIGHT
		is_taken := i % 7 == 2 || i % 5 == 4
		put(l, carving(.Locker_Door), BLUE if i % LOCKER_COLUMNS % 2 == 0 else PANEL, {x, y, DEPTH + .009})
		put(l, carving(.Lock), STEEL, {x + .15, y - .02, DEPTH + .012})
		box(l, CLOSED if is_taken else FREE, x + .15, y + .035, DEPTH + .014, .03, .012, .004)
		face(l, numbers, x - .12, y + .16, DEPTH + .0195, .096, .048, i, LOCKER_COLUMNS, ROWS)
		if !is_taken {
			// Its key, with the number on a tag.
			box(l, STEEL, x + .15, y - .02, DEPTH + .032, .004, .016, .03)
			box(l, ORANGE, x + .15, y - .045, DEPTH + .044, .022, .036, .005)
		}
	}
	block(CONCOURSE_HALF_WIDTH - DEPTH / 2, MIDDLE, DEPTH, WIDTH * LOCKER_COLUMNS, 2.2, stairs.FLOOR)
}

// They light up the ways to both ends of the hall.
screens :: proc(g: ^Node) {
	WIDTH, HEIGHT :: .82, 1.458
	picture := label(.Screens, .95)
	picture.slides = SLIDES
	picture.roughness = .2
	Place :: struct {
		x, z, yaw: f64,
	}
	for at, i in ([?]Place{{-2.4, BACK, 0}, {2.4, BACK, 0}, {1.85, stairs.BOTTOM, math.PI}, {2.9, stairs.BOTTOM, math.PI}}) {
		s := group(g, at.x, 1.52, at.z, at.yaw)
		slab(s, DARK, 0, 0, .05, WIDTH + .07, HEIGHT + .07, .1, .012)
		front := sheet(s, picture, 0, 0, .102, WIDTH, HEIGHT)
		// Those next to each other do not show the same.
		for &uv in front.geometry.uvs {
			uv.x += f32(i)
		}
	}
}

// Warning studs at the foot of the stairs, and bars from there to the gates.
guide :: proc(g: ^Node) {
	for i in 0 ..< 6 {
		box(g, YELLOW, (f64(i) - 2.5) * .3, .004, stairs.BOTTOM - .45, .294, .009, .294)
		for a in -2 ..= 2 {
			for b in -2 ..= 2 {
				x := (f64(i) - 2.5) * .3 + f64(a) * .054
				rod(g, YELLOW, x, .008, stairs.BOTTOM - .45 + f64(b) * .054, x, .014, stairs.BOTTOM - .45 + f64(b) * .054, .012, 8)
			}
		}
	}
	for z := stairs.BOTTOM - .75; z > GATES + 1; z -= .3 {
		box(g, YELLOW, 0, .004, z, .294, .009, .294)
		for a in -2 ..< 2 {
			box(g, YELLOW, .035 + f64(a) * .069, .011, z, .034, .006, .27)
		}
	}
}

// Leaving takes a ticket, so the flaps stay shut.
gates :: proc(g: ^Node) {
	CABINETS :: 6
	PITCH :: 1.12
	for i in 0 ..< CABINETS {
		x := (f64(i) - (CABINETS - 1) / 2.) * PITCH
		put(g, carving(.Gate_Plinth), DARK, {x, 0, GATES})
		put(g, carving(.Gate_Body), PANEL, {x, 0, GATES})
		put(g, carving(.Gate_Top), STEEL, {x, 0, GATES})
		box(g, DARK, x, .3, GATES, .246, .02, 1.56)
		for s in ([?]f64{-1, 1}) {
			put(g, carving(.Reader), DARK, {x, 1.045, GATES + s * .6}, {.2 * s, 0, 0})
			box(g, READER, x, 1.066, GATES + s * .6, .1, .006, .1, .2 * s)
			box(g, CLOSED, x, .78, GATES + s * .853, .11, .025, .008)
		}
		if i == CABINETS - 1 {
			break
		}
		for s in ([?]f64{-1, 1}) {
			put(g, carving(.Flap), ORANGE, {x + PITCH / 2 + s * .435, .74, GATES + s * .02}, {0, 0 if s < 0 else math.PI, 0})
		}
	}
	for s in ([?]f64{-1, 1}) {
		x := s * (CONCOURSE_HALF_WIDTH + (CABINETS - 1) / 2. * PITCH) / 2
		width := CONCOURSE_HALF_WIDTH - (CABINETS - 1) / 2. * PITCH - .12
		for y in ([?]f64{.14, .58, 1}) {
			box(g, STEEL, x + s * .06, y, GATES, width, .04, .04)
		}
	}
	block(0, GATES, CONCOURSE_HALF_WIDTH * 2, 1.76, 1.1, stairs.FLOOR)
}

hanging :: proc(g: ^Node, front, back: ^Material, z, width, height: f64) {
	y := HEIGHT - .12 - height / 2
	slab(g, DARK, 0, y, z, width + .06, height + .06, .12, .012)
	for s in ([?]f64{-1, 1}) {
		raise(sheet(g, front if s > 0 else back, 0, y, z + s * .063, width, height, 0 if s > 0 else math.PI))
		rod(g, STEEL, s * width * .35, y + height / 2, z, s * width * .35, HEIGHT, z, .016)
	}
}

// What runs along the ceiling and hangs from it.
fittings :: proc(g: ^Node) {
	LENGTH :: stairs.BOTTOM - BACK
	for s in ([?]f64{-1, 1}) {
		for pipe, i in ([?]f64{.034, .022, .022}) {
			x := s * (CONCOURSE_HALF_WIDTH - .1 - f64(i) * .085)
			rod(g, PANEL if i == 0 else STEEL, x, HEIGHT - .1, stairs.BOTTOM, x, HEIGHT - .1, BACK, pipe, 10)
		}
		for z := stairs.BOTTOM - .7; z > BACK; z -= 1.3 {
			x := s * (CONCOURSE_HALF_WIDTH - .185)
			put(g, carving(.Pipe_Hanger), STEEL, {x, HEIGHT - .145, z}, {0, 0 if s > 0 else math.PI, 0})
		}
		// Steel on the corners that people brush past.
		put(g, carving(.Corner_Guard), STEEL, {s * 1.055, .62, stairs.BOTTOM - .008}, {0, math.PI, 0})
	}
	rod(g, STEEL, -CONCOURSE_HALF_WIDTH + .06, .92, stairs.BOTTOM - .3, -CONCOURSE_HALF_WIDTH + .06, .92, -22.6, .02, 10)
	for z in ([?]f64{-24.4, -29.4, -34.6}) {
		put(g, carving(.Dome_Base), PANEL, {0, HEIGHT, z})
		ball(g, DARK, 0, HEIGHT - .04, z, .062, .055, .062)
	}
	for z in ([?]f64{-23.1, -26.9, -31.9}) {
		put(g, carving(.Speaker), PANEL, {.8, HEIGHT, z})
	}
}

ticket_machines :: proc(g: ^Node) {
	WIDTH :: vending.TICKET_FRONT.x
	YELLOW_BAND :: Paint{0xf0b51e, .36, .05, 0}
	tickets, fares := label(.Ticket_Machine, .9), label(.Fare_Machine, .9)
	for machine in vending.ticket_machines {
		sells := machine.side < 0
		m := group(g, machine.position.x, 0, machine.position.z, machine.side * math.PI / 2)
		put(m, carving(.Ticket_Body), PANEL, {0, .98, .2})
		box(m, DARK, 0, .04, .19, WIDTH - .06, .08, .36)
		put(m, carving(.Ticket_Shelf), STEEL, {0, 1.02, .43})
		put(m, carving(.Screen), DARK, {-.1, 1.38, .4})
		sheet(m, tickets if sells else fares, -.1, 1.38, .406, .54, .405)
		// Notes, cards and coins, then the tray that tickets fall into.
		for slot, j in ([?]Paint{CLOSED, READER, READER}) {
			y := 1.52 - f64(j) * .14
			put(m, carving(.Slot), DARK, {.33, y, .4025})
			box(m, STEEL, .33, y - .012, .416, .12, .012, .008)
			box(m, slot, .33, y + .028, .416, .1, .008, .006)
		}
		put(m, carving(.Tray), STEEL, {-.05, .82, .4})
		box(m, DARK, -.05, .82, .4, .44, .12, .006)
		box(m, ORANGE if sells else YELLOW_BAND, 0, 1.78, .403, WIDTH - .1, .1, .008)
	}
	block(CONCOURSE_HALF_WIDTH - .24, -30.05, .48, WIDTH * 2 + .02, 1.9, stairs.FLOOR)
	block(-CONCOURSE_HALF_WIDTH + .24, -30.55, .48, WIDTH, 1.9, stairs.FLOOR)
}

// Both ways out lead round a corner beyond the gates.
exits :: proc(g: ^Node) {
	for s in ([?]f64{-1, 1}) {
		x := s * (CONCOURSE_HALF_WIDTH - .02)
		box(g, DAYLIGHT, x, 1.1, -35.8, .02, 2.2, 2.4)
		shine(g, {x, 1.1, -36.6}, {x, 1.1, -35}, {2, 1.6, 1.05}, 6, is_day = true)
		put(g, carving(.Exit_Frame), STEEL, {x, 1.17, -35.8}, {0, -s * math.PI / 2, 0})
	}
}

// Returns the group at the height of its floor. `posters` line one of the walls.
@(private="package", require_results)
build_concourse :: proc(scene: ^Node, posters: [4]^Material) -> ^Node {
	g := group(scene, 0, stairs.FLOOR, 0)
	shell(g)
	guide(g)
	gates(g)
	exits(g)
	fittings(g)
	ticket_machines(g)
	lockers(g)
	screens(g)
	// The lamp over the stairs, and the machines on the left.
	shine(g, {-.8, -.8 - stairs.FLOOR, -19.3}, {.8, -.8 - stairs.FLOOR, -19.3}, TUBE_LIGHT * .7, 5)
	shine(g, {-CONCOURSE_HALF_WIDTH + .75, 1.4, -24.9}, {-CONCOURSE_HALF_WIDTH + .75, 1.4, -23.2}, {.3, .34, .36}, 3)
	tickets, platforms := label(.Ticket_Gates, .7), label(.To_Platforms, .7)
	hanging(g, tickets, tickets, GATES + 1.6, 2.9, .58)
	hanging(g, tickets, platforms, stairs.BOTTOM - .5, 2.2, .45)
	hanging(g, label(.Ways_Out, .7), label(.Ways_Up, .7), -26.1, 3.4, .39)
	for poster, i in posters {
		z := -24.2 - f64(i) * 1.35
		x := CONCOURSE_HALF_WIDTH - .03
		box(g, STEEL, x, 1.5, z, .04, 1.34, .98)
		put(g, carving(.Poster_Frame), STEEL, {CONCOURSE_HALF_WIDTH, 1.5, z}, {0, -math.PI / 2, 0})
		relief(g, Carving(int(Carving.Journey) + i), poster, x - .022, 1.5, z, .93, 1.28, -math.PI / 2)
	}
	// Beyond the gates too.
	for i in 0 ..< 2 {
		s := f64(2 * i - 1)
		put(g, carving(.Poster_Frame), STEEL, {s * CONCOURSE_HALF_WIDTH, 1.5, -33.9}, {0, -s * math.PI / 2, 0})
		relief(g, Carving(int(Carving.Journey) + 2 * i), posters[2 * i], s * (CONCOURSE_HALF_WIDTH - .02), 1.5, -33.9, .93, 1.28, -s * math.PI / 2)
	}
	// Only the half that tells the way to either exit.
	box(g, DARK, 0, 1.9, BACK + .06, 2.06, .86, .1)
	ways := sheet(g, tickets, 0, 1.9, BACK + .113, 2, .8)
	for &uv in ways.geometry.uvs {
		uv.x = .51 + uv.x * .49
	}
	raise(ways)
	return g
}
