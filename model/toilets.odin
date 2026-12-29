// The toilets, in a room to either side of the stairs: the men's at negative X, the women's at
// positive.
#+private file
package model

import "../restroom"
import "../stairs"
import "core:math"

CERAMIC :: Paint{0xf4f5f2, .12, 0, 0}
PLASTIC :: Paint{0xe9eae5, .34, 0, 0}
PAPER :: Paint{0xf6f5ef, .95, 0, 0}
PANEL :: Paint{0xe3e2da, .4, 0, 0}
STEEL :: Paint{0xc4c9c8, .24, .3, 0} // Chromed, which mirrors a bright room.
DARK :: Paint{0x2a2e2f, .5, .2, 0}
POOL :: Paint{0x9fc4cc, .04, 0, 0}
TUBE :: Paint{0xf4fbf4, .3, .05, 5}
READY :: Paint{0x43d67a, .3, .05, 1.1}
TUBE_LIGHT :: [3]f64{1.12, 1.17, 1.12}

// Across, both rooms run from the wall of the stairs to that of the concourse. Along the
// platform, they run from the foot of the stairs back under them.
NEAR :: restroom.NEAR
FAR :: restroom.FAR
#assert(FAR == CONCOURSE_HALF_WIDTH)
ACROSS :: (NEAR + FAR) / 2
DEPTH :: 5.0
END :: stairs.BOTTOM + DEPTH
HEIGHT :: CONCOURSE_HEIGHT
WALL :: .16 // Thickness of the one to the concourse.

DOOR :: (TOILET_DOORWAY[0] + TOILET_DOORWAY[1]) / 2
DOOR_WIDTH :: TOILET_DOORWAY[1] - TOILET_DOORWAY[0]
DOOR_HEIGHT :: 2.16

// A wall to walk around keeps the rooms out of sight.
SCREEN :: 1.2 // Behind the doorway.
SCREEN_END :: 2.6
SCREEN_HEIGHT :: 2.3

STALL :: restroom.STALL
STALL_DEPTH :: 1.3

Side :: struct {
	at:        f64, // -1 on the left, 1 on the right.
	trim:      Paint,
	is_womens: bool,
}

// Places `z` meters behind the front of the room.
behind :: proc(z: f64) -> f64 {
	return stairs.BOTTOM + z
}

// On the wall by the stairs or, if `is_far`, on the one across. It faces the room.
on_wall :: proc(g: ^Node, side: Side, z: f64, is_far := false) -> ^Node {
	return group(
		g, side.at * (FAR if is_far else NEAR), 0, behind(z),
		side.at * (-math.PI / 2 if is_far else math.PI / 2),
	)
}

// An obstacle from `near` to `far` across, and from `front` to `back` into the room.
solid :: proc(side: Side, near, far, front, back, height: f64, base := 0.0) {
	block(
		side.at * (near + far) / 2, behind((front + back) / 2),
		far - near, back - front, height, stairs.FLOOR + base,
	)
}

room :: proc(g: ^Node, side: Side, linings: Linings) {
	WIDTH :: FAR - NEAR
	JOINT :: Paint{0x6d6c66, .7, .05, 0}
	TILE :: .3
	s, middle := side.at, behind(DEPTH / 2)
	left, right := s * TOILET_DOORWAY[0], s * TOILET_DOORWAY[1]

	box(g, DARK, s * ACROSS, -.11, middle, WIDTH, .2, DEPTH)
	paving(g, linings.floor, s * ACROSS, middle, WIDTH, DEPTH, 3.54)
	for x := NEAR + TILE; x < FAR; x += TILE {
		box(g, JOINT, s * x, .0005, middle, .004, .002, DEPTH)
	}
	for z := TILE; z < DEPTH; z += TILE {
		box(g, JOINT, s * ACROSS, .0005, behind(z), WIDTH, .002, .004)
	}
	box(g, linings.ceiling, s * ACROSS, HEIGHT + .05, middle, WIDTH, .1, DEPTH)

	wall(g, linings.tiles, s * NEAR, middle, DEPTH, s * math.PI / 2)
	wall(g, linings.tiles, s * FAR, middle, DEPTH, -s * math.PI / 2)
	wall(g, linings.tiles, s * ACROSS, END, WIDTH, math.PI)
	// Beside the doorway and over it, tiled on both sides.
	for face in ([?][2]f64{{0, math.PI}, {WALL, 0}}) {
		z, yaw := behind(face[0]), face[1]
		start := NEAR if face[0] > 0 else 1.05
		wall(g, linings.tiles, (s * start + left) / 2, z, abs(left) - start, yaw)
		wall(g, linings.tiles, (right + s * FAR) / 2, z, FAR - abs(right), yaw)
		wall(g, linings.tiles, s * DOOR, z, DOOR_WIDTH, yaw, DOOR_HEIGHT)
	}
	put(g, carving(.Doorway), STEEL, {s * DOOR, 0, stairs.BOTTOM}, {0, math.PI, 0})
	put(g, carving(.Cooler_Grille), PANEL, {s * ACROSS, HEIGHT - .3, END}, {0, math.PI, 0})

	solid(side, NEAR, TOILET_DOORWAY[0], 0, WALL, HEIGHT)
	solid(side, TOILET_DOORWAY[1], FAR, 0, WALL, HEIGHT)
	solid(side, TOILET_DOORWAY[0], TOILET_DOORWAY[1], 0, WALL, HEIGHT - DOOR_HEIGHT, DOOR_HEIGHT)
	solid(side, FAR, FAR + 1, 0, DEPTH, HEIGHT)
	solid(side, NEAR, FAR, DEPTH, stairs.TOP - stairs.BOTTOM, HEIGHT)
	// The platform over it, from where the slab over the concourse ends.
	solid(side, 1.06, 4.2, stairs.OPENING_END - stairs.BOTTOM, DEPTH, -.01 - stairs.CEILING, stairs.CEILING - stairs.FLOOR)

	for z in ([?]f64{1.9, 3.9}) {
		x := s * 2.7
		put(g, carving(.Batten), PANEL, {x, HEIGHT, behind(z)})
		rod(g, TUBE, x, HEIGHT - .075, behind(z - .6), x, HEIGHT - .075, behind(z + .6), .02, 10)
		shine(g, {x, HEIGHT - .08, behind(z - .6)}, {x, HEIGHT - .08, behind(z + .6)}, TUBE_LIGHT, 5)
	}
}

// Who it is for, over the doorway and behind it.
entrance :: proc(g: ^Node, side: Side) {
	LENGTH :: SCREEN_END - NEAR
	cell := int(side.is_womens)
	board := group(g, side.at * DOOR, DOOR_HEIGHT + .3, stairs.BOTTOM, math.PI)
	put(board, carving(.Toilet_Sign_Case), DARK, 0)
	raise(face(board, label(.Toilet_Sign, .6), 0, 0, .084, 1.02, .4, cell, 1, 2))

	screen := group(g, side.at * (NEAR + LENGTH / 2), 0, behind(SCREEN), math.PI)
	slab(screen, PANEL, 0, SCREEN_HEIGHT / 2, -.05, LENGTH, SCREEN_HEIGHT, .1, .01)
	box(screen, side.trim, 0, .06, -.05, LENGTH + .004, .12, .106)
	SEEN_AT :: 2.12 // From the foot of the stairs, in the middle of the doorway.
	x := (NEAR + LENGTH / 2 - SEEN_AT) * side.at
	face(screen, label(.Toilet_Doors, .3), x, 1.4, .003, .62, 1.488, cell, 2, 1)
	solid(side, NEAR, SCREEN_END, SCREEN, SCREEN + .1, SCREEN_HEIGHT)
}

// A pan with a heated seat, below a cistern that is filled through a small basin.
toilet :: proc(w: ^Node) {
	put(w, carving(.Toilet_Pan), CERAMIC, 0)
	put(w, carving(.Toilet_Tank), CERAMIC, 0)
	put(w, carving(.Tank_Spout), STEEL, 0)
	put(w, carving(.Washlet), PLASTIC, 0)
	put(w, carving(.Toilet_Seat), PLASTIC, 0)
	put(w, carving(.Toilet_Lid), PLASTIC, {0, .452, .205}, {-1.62, 0, 0})
	pool := rod(w, POOL, 0, .2, .425, 0, .235, .425, .07, 16)
	pool.scale.z = .092
}

// `count` of them from `start` on, with their doors open.
stalls :: proc(g: ^Node, side: Side, start: f64, count: int) {
	THICKNESS :: .028
	RAISED :: .1
	POST :: (STALL - .62) / 2
	fence := proc(g: ^Node, side: Side, z: f64) {
		put(g, carving(.Stall_Wall), PANEL, {side.at * (NEAR + STALL_DEPTH / 2), RAISED + .95, behind(z)}, {0, math.PI / 2, 0})
		put(g, carving(.Stall_Foot), STEEL, {side.at * (NEAR + .25), 0, behind(z)})
		solid(side, NEAR, NEAR + STALL_DEPTH, z - THICKNESS / 2, z + THICKNESS / 2, 2)
	}
	for i in 0 ..< count {
		front := start + f64(i) * STALL
		fence(g, side, front)
		w := on_wall(g, side, front + STALL / 2)
		toilet(w)
		solid(side, NEAR, NEAR + .64, front + STALL / 2 - .19, front + STALL / 2 + .19, .82)

		for s in ([?]f64{-1, 1}) {
			x := s * (STALL - POST) / 2
			put(w, carving(.Stall_Post), side.trim, {x, RAISED + .97, STALL_DEPTH})
			put(w, carving(.Stall_Foot), STEEL, {x, 0, STALL_DEPTH - .02})
		}
		solid(side, NEAR + STALL_DEPTH - .02, NEAR + STALL_DEPTH + .02, front, front + POST, 2)
		solid(side, NEAR + STALL_DEPTH - .02, NEAR + STALL_DEPTH + .02, front + STALL - POST, front + STALL, 2)
		// Doors stand open while nobody is inside.
		put(w, carving(.Stall_Door), side.trim, {-.31, RAISED + .93, STALL_DEPTH - .02}, {0, 1.48 - .06 * f64(i), 0})
		box(w, STEEL, 0, 2.05, STALL_DEPTH, STALL, .03, .034)

		// What is within reach, on the wall between this one and the next.
		reach := group(w, STALL / 2 - .015, 0, .66, -math.PI / 2)
		put(reach, carving(.Washlet_Panel), PLASTIC, {0, .98, 0})
		for color, j in ([?]Paint{{0xd9553f, .4, 0, .15}, {0x3f8fd0, .4, 0, .15}, {0xe58fa8, .4, 0, .15}}) {
			box(reach, color, -.11 + .065 * f64(j), .968, .018, .044, .034, .006)
		}
		box(reach, READY, .1, .985, .0225, .012, .012, .002)
		put(reach, carving(.Paper_Holder), STEEL, {0, .72, 0})
		for x in ([?]f64{-.066, .066}) {
			put(reach, carving(.Paper_Roll), PAPER, {x, .715, .062})
		}
		sheet(reach, PAPER, -.066, .64, .1165, .1, .12)
	}
	fence(g, side, start + f64(count) * STALL)
	last := start + f64(count) * STALL
	box(g, STEEL, side.at * (NEAR + STALL_DEPTH), 2.05, behind((start + last) / 2), .034, .03, last - start)
}

// Two basins under a mirror.
vanity :: proc(g: ^Node, side: Side, z: f64, is_far: bool) {
	WIDTH, DEEP :: 1.5, .42
	w := on_wall(g, side, z, is_far)
	put(w, carving(.Vanity), CERAMIC, 0)
	slab(w, side.trim, 0, .4, .16, WIDTH - .08, .6, .32, .006)
	box(w, DARK, 0, .05, .14, WIDTH - .1, .1, .28)
	for x in ([?]f64{-restroom.BASIN, restroom.BASIN}) {
		put(w, carving(.Tap), STEEL, {x, .84, .055})
		put(w, carving(.Soap), PLASTIC, {x + .27, .84, .1})
		rod(w, STEEL, x, .735, .21, x, .7365, .21, .022, 14)
	}
	put(w, carving(.Mirror_Frame), STEEL, {0, 1.47, 0})
	facing := -side.at if is_far else side.at
	append(&looking_glasses, Looking_Glass{
		middle = {w.position.x + facing * .012, stairs.FLOOR + 1.47, w.position.z},
		size   = {1.46, .86},
		side   = facing,
	})
	near, far := (FAR - DEEP) if is_far else NEAR, FAR if is_far else (NEAR + DEEP)
	solid(side, near, far, z - WIDTH / 2, z + WIDTH / 2, .93)
}

urinals :: proc(g: ^Node, side: Side, count: int) {
	PITCH :: restroom.URINAL_PITCH
	for i in 0 ..< count {
		z := restroom.URINALS + f64(i) * PITCH
		w := on_wall(g, side, z, is_far = true)
		put(w, carving(.Urinal), CERAMIC, 0)
		put(w, carving(.Sensor_Plate), STEEL, {0, 1.3, 0})
		box(w, READY, 0, 1.32, .009, .012, .006, .002)
		rod(w, STEEL, 0, .262, .19, 0, .268, .19, .035, 14)
		solid(side, FAR - .33, FAR, z - .2, z + .2, 1.14)
		for s in ([?]f64{-1, 1}) {
			if s > 0 || i == 0 {
				put(on_wall(g, side, z + s * PITCH / 2, is_far = true), carving(.Urinal_Screen), side.trim, {0, .95, 0})
				solid(side, FAR - .4, FAR, z + s * PITCH / 2 - .015, z + s * PITCH / 2 + .015, 1.4)
			}
		}
	}
}

// To dry hands with, and a bin.
dryer :: proc(g: ^Node, side: Side, z: f64, is_far: bool) {
	w := on_wall(g, side, z, is_far)
	put(w, carving(.Hand_Dryer), PLASTIC, {0, 1.02, 0})
	box(w, READY, .09, 1.28, .1505, .014, .008, .002)
	near, far := (FAR - .21) if is_far else NEAR, FAR if is_far else (NEAR + .21)
	solid(side, near, far, z - .15, z + .15, .7, .69)
}

bin :: proc(g: ^Node, side: Side, z: f64, is_far: bool) {
	w := on_wall(g, side, z, is_far)
	put(w, carving(.Waste_Bin), STEEL, 0)
	box(w, DARK, 0, .54, .18, .2, .07, .004)
	near, far := (FAR - .24) if is_far else NEAR, FAR if is_far else (NEAR + .24)
	solid(side, near, far, z - .15, z + .15, .64)
}

// `linings` are those of the concourse.
@(private="package")
build_toilets :: proc(g: ^Node, linings: Linings) {
	mens := Side{-1, {0x6f93ad, .4, .04, 0}, false}
	womens := Side{1, {0xc98f7c, .4, .04, 0}, true}
	for side in ([?]Side{mens, womens}) {
		room(g, side, linings)
		entrance(g, side)
	}

	vanity(g, mens, restroom.MENS_VANITY, is_far = false)
	stalls(g, mens, restroom.MENS_STALLS, 2)
	dryer(g, mens, 1.62, is_far = true)
	urinals(g, mens, 3)
	bin(g, mens, 4.8, is_far = true)

	dryer(g, womens, 1.62, is_far = false)
	stalls(g, womens, restroom.WOMENS_STALLS, 3)
	vanity(g, womens, restroom.WOMENS_VANITY, is_far = true)
	// For changing babies, folded against the wall.
	table := on_wall(g, womens, 4.1, is_far = true)
	put(table, carving(.Baby_Table), PLASTIC, {0, 1.05, 0})
	solid(womens, FAR - .11, FAR, 3.67, 4.53, .5, .8)
	bin(g, womens, 4.8, is_far = true)
}
