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
DAYLIGHT :: Paint{0xffe3b4, .8, 0, 1.7}

@(private="package")
CONCOURSE_HALF_WIDTH :: 3.7
BACK :: -38.0
GATES :: -32.4
HEIGHT :: stairs.CEILING - .1 - stairs.FLOOR // Up to the panels under the platform.

// Tiled up to the ceiling. `x` and `z` are the middle of its face.
wall :: proc(g: ^Node, tiles: ^Material, x, z, length, yaw: f64) {
	TILES_WIDTH :: 2.1 // Of the whole picture, as in scripts/relief.js.
	face := group(g, x, 0, z, yaw)
	box(face, DARK, 0, HEIGHT / 2, -.08, length, HEIGHT, .15)
	front := sheet(face, tiles, 0, HEIGHT / 2, 0, length, HEIGHT)
	for &uv in front.geometry.uvs {
		// The shader makes the tiles of each picture differ, and so those of each wall.
		uv.x = uv.x * f32(length / TILES_WIDTH) + f32(math.mod(math.floor(abs(x * 31 + z * 17 + yaw * 7)), 64))
	}
	box(face, DARK, 0, .06, .012, length, .12, .03)
}

shell :: proc(g: ^Node) {
	LENGTH :: stairs.BOTTOM - BACK
	MIDDLE :: (stairs.BOTTOM + BACK) / 2
	WIDTH :: CONCOURSE_HALF_WIDTH * 2
	floor := concrete("concrete_floor", 0xbcd8ff, .55, .3, sculpt(.Trowel))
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
	// Bark or rock would make a cave of it.
	ceiling := new_material({
		tint      = linear(PANEL.color),
		roughness = .7,
		metalness = PANEL.metalness,
		scan      = scan(.Mineral, 4),
	})
	box(g, DARK, 0, -.11, MIDDLE, WIDTH, .2, LENGTH)
	paving(g, floor, 0, MIDDLE, WIDTH, LENGTH, 3.54)
	box(g, ceiling, 0, HEIGHT + .05, MIDDLE, WIDTH, .1, LENGTH)
	// Under the platform, over the last of the stairs.
	box(g, ceiling, 0, HEIGHT + .085, (stairs.OPENING_END + stairs.BOTTOM) / 2, 1.94, .03, stairs.OPENING_END - stairs.BOTTOM)
	for z := stairs.BOTTOM - 1.2; z > BACK; z -= 1.2 {
		box(g, DARK, 0, HEIGHT - .001, z, WIDTH, .006, .03)
	}
	for s in ([?]f64{-1, 1}) {
		wall(g, tiles, s * CONCOURSE_HALF_WIDTH, MIDDLE, LENGTH, -s * math.PI / 2)
		block(s * (CONCOURSE_HALF_WIDTH + .5), MIDDLE, 1, LENGTH + 2, HEIGHT, stairs.FLOOR)
		// Beside the stairs, looking away from them.
		width: f64 = CONCOURSE_HALF_WIDTH - 1.05
		wall(g, tiles, s * (1.05 + width / 2), stairs.BOTTOM, width, math.PI)
		for z := stairs.BOTTOM - 1.4; z > BACK + 1; z -= 2.6 {
			box(g, PANEL, s * 1.85, HEIGHT - .03, z, .2, .06, 1.5)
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
			slab(g, DARK, x, 1.045, GATES + s * .6, .17, .035, .24, .01, .2 * s)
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
			box(g, STEEL, x, HEIGHT - .145, z, .33, .012, .045)
			rod(g, STEEL, x - s * .15, HEIGHT - .145, z, x - s * .15, HEIGHT, z, .006)
		}
		// Steel on the corners that people brush past.
		box(g, STEEL, s * 1.055, .62, stairs.BOTTOM - .008, .07, 1, .012)
		rod(g, STEEL, s * (CONCOURSE_HALF_WIDTH - .06), .92, stairs.BOTTOM - .3, s * (CONCOURSE_HALF_WIDTH - .06), .92, -23, .02, 10)
	}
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
	screen := label(.Ticket_Machine, .9)
	for machine in vending.ticket_machines {
		m := group(g, machine.position.x, 0, machine.position.z, machine.side * math.PI / 2)
		slab(m, PANEL, 0, .98, .2, WIDTH, 1.8, .4, .02)
		box(m, DARK, 0, .04, .19, WIDTH - .06, .08, .36)
		slab(m, STEEL, 0, 1.02, .43, WIDTH - .04, .05, .14, .015)
		put(m, carving(.Screen), DARK, {-.1, 1.38, .4})
		sheet(m, screen, -.1, 1.38, .406, .54, .405)
		// Notes, cards and coins, then the tray that tickets fall into.
		for slot, j in ([?]Paint{CLOSED, READER, READER}) {
			y := 1.52 - f64(j) * .14
			slab(m, DARK, .33, y, .402, .17, .1, .025, .01)
			box(m, STEEL, .33, y - .012, .416, .12, .012, .008)
			box(m, slot, .33, y + .028, .416, .1, .008, .006)
		}
		put(m, carving(.Tray), STEEL, {-.05, .82, .4})
		box(m, DARK, -.05, .82, .4, .44, .12, .006)
		box(m, ORANGE, 0, 1.78, .403, WIDTH - .1, .1, .008)
	}
	block(CONCOURSE_HALF_WIDTH - .24, -30.05, .48, WIDTH * 2 + .02, 1.9, stairs.FLOOR)
}

// Both ways out lead round a corner beyond the gates.
exits :: proc(g: ^Node) {
	for s in ([?]f64{-1, 1}) {
		x := s * (CONCOURSE_HALF_WIDTH - .02)
		box(g, DAYLIGHT, x, 1.1, -35.8, .02, 2.2, 2.4)
		shine(g, {x, 1.1, -36.6}, {x, 1.1, -35}, {2, 1.6, 1.05}, 6)
		for z in ([?]f64{-34.55, -37.05}) {
			box(g, STEEL, x, 1.12, z, .08, 2.24, .1)
		}
		box(g, STEEL, x, 2.27, -35.8, .08, .1, 2.6)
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
	// The lamp over the stairs, and the machines on the left.
	shine(g, {-.8, -.8 - stairs.FLOOR, -19.3}, {.8, -.8 - stairs.FLOOR, -19.3}, TUBE_LIGHT * .7, 5)
	shine(g, {-CONCOURSE_HALF_WIDTH + .75, 1.4, -24.9}, {-CONCOURSE_HALF_WIDTH + .75, 1.4, -23.2}, {.3, .34, .36}, 3)
	tickets, platforms := label(.Ticket_Gates, .7), label(.To_Platforms, .7)
	hanging(g, tickets, tickets, GATES + 1.6, 2.9, .58)
	hanging(g, tickets, platforms, stairs.BOTTOM - .5, 2.2, .45)
	for poster, i in posters {
		z := -24.2 - f64(i) * 1.35
		x := CONCOURSE_HALF_WIDTH - .03
		box(g, STEEL, x, 1.5, z, .04, 1.34, .98)
		put(g, carving(.Poster_Frame), STEEL, {CONCOURSE_HALF_WIDTH, 1.5, z}, {0, -math.PI / 2, 0})
		relief(g, Carving(int(Carving.Journey) + i), poster, x - .022, 1.5, z, .93, 1.28, -math.PI / 2)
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
