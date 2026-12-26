// The concourse under the platform, from the stairs to the ticket gates.
#+private file
package model

import "../stairs"
import "core:math"

ORANGE :: Paint{0xc4602a, .36, .05, 0}
PANEL :: Paint{0xc7c7be, .7, .08, 0}
STEEL :: Paint{0xa3a7a5, .32, .72, 0}
DARK :: Paint{0x2a2e2f, .5, .2, 0}
YELLOW :: Paint{0xdba61c, .55, .06, 0}
TUBE :: Paint{0xf4fbf4, .3, .05, 5}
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
	TILES_WIDTH :: 2.1 // Of the whole picture.
	face := group(g, x, 0, z, yaw)
	box(face, DARK, 0, HEIGHT / 2, -.08, length, HEIGHT, .15)
	front := sheet(face, tiles, 0, HEIGHT / 2, 0, length, HEIGHT)
	for &uv in front.geometry.uvs {
		uv.x *= f32(length / TILES_WIDTH)
	}
	box(face, DARK, 0, .06, .012, length, .12, .03)
}

shell :: proc(g: ^Node) {
	LENGTH :: stairs.BOTTOM - BACK
	MIDDLE :: (stairs.BOTTOM + BACK) / 2
	WIDTH :: CONCOURSE_HALF_WIDTH * 2
	floor := concrete("concrete_floor", 0xbcd8ff, .55, .3)
	tiles := new_material({
		color_map = picture(.Stairwell_Tiles, repeats = true, anisotropy = 8),
		roughness = .36,
	})
	box(g, DARK, 0, -.11, MIDDLE, WIDTH, .2, LENGTH)
	paving(g, floor, 0, MIDDLE, WIDTH, LENGTH, 3.54)
	box(g, PANEL, 0, HEIGHT + .05, MIDDLE, WIDTH, .1, LENGTH)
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
		slab(g, PANEL, x, .5, GATES, .24, 1, 1.7, .03)
		slab(g, STEEL, x, 1.01, GATES, .25, .04, 1.72, .015)
		box(g, DARK, x, .3, GATES, .246, .02, 1.6)
		for s in ([?]f64{-1, 1}) {
			slab(g, DARK, x, 1.045, GATES + s * .6, .17, .035, .24, .01, .2 * s)
			box(g, READER, x, 1.066, GATES + s * .6, .1, .006, .1, .2 * s)
			box(g, CLOSED, x, .78, GATES + s * .853, .11, .025, .008)
		}
		if i == CABINETS - 1 {
			break
		}
		for s in ([?]f64{-1, 1}) {
			slab(g, ORANGE, x + PITCH / 2 + s * .22, .74, GATES + s * .02, .43, .42, .03, .012)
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
		sheet(g, front if s > 0 else back, 0, y, z + s * .063, width, height, 0 if s > 0 else math.PI)
		rod(g, STEEL, s * width * .35, y + height / 2, z, s * width * .35, HEIGHT, z, .016)
	}
}

// Both ways out lead round a corner beyond the gates.
exits :: proc(g: ^Node) {
	for s in ([?]f64{-1, 1}) {
		x := s * (CONCOURSE_HALF_WIDTH - .02)
		box(g, DAYLIGHT, x, 1.1, -35.8, .02, 2.2, 2.4)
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
	tickets, platforms := label(.Ticket_Gates, .7), label(.To_Platforms, .7)
	hanging(g, tickets, tickets, GATES + 1.6, 2.9, .58)
	hanging(g, tickets, platforms, stairs.BOTTOM - .5, 2.2, .45)
	for poster, i in posters {
		z := -24.2 - f64(i) * 1.35
		x := CONCOURSE_HALF_WIDTH - .03
		box(g, STEEL, x, 1.5, z, .04, 1.38, 1.02)
		sheet(g, poster, x - .022, 1.5, z, .93, 1.28, -math.PI / 2)
	}
	// Only the half that tells the way to either exit.
	box(g, DARK, 0, 1.9, BACK + .06, 2.06, .86, .1)
	ways := sheet(g, tickets, 0, 1.9, BACK + .113, 2, .8)
	for &uv in ways.geometry.uvs {
		uv.x = .51 + uv.x * .49
	}
	return g
}
