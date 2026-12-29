#+build !js
package model

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:math/linalg"
import "core:reflect"
import "core:slice"
import "core:strings"
import "core:testing"

import "../benches"
import "../restroom"
import "../sim"
import "../stairs"

@(private = "file")
expect_covered :: proc(t: ^testing.T, points: [][2]f64, area: f64, loc := #caller_location) {
	triangles := triangulate(points)
	sum: f64
	for i := 0; i < len(triangles); i += 3 {
		a, b, c := points[triangles[i]], points[triangles[i + 1]], points[triangles[i + 2]]
		size := ((b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)) / 2
		testing.expect(t, size > 0, "A triangle is turned around", loc = loc)
		sum += size
	}
	testing.expectf(t, abs(sum - area) < 1e-9, "Covers %v, not %v", sum, area, loc = loc)
}

@(test)
polygons_are_covered_once :: proc(t: ^testing.T) {
	expect_covered(t, {{0, 0}, {3, 0}, {3, 1}, {1, 1}, {1, 2}, {3, 2}, {3, 3}, {0, 3}}, 7)
	expect_covered(t, {{0, 3}, {3, 3}, {3, 2}, {1, 2}, {1, 1}, {3, 1}, {3, 0}, {0, 0}}, 7)
	// Closed, as outlines can be.
	expect_covered(t, {{0, 0}, {2, 0}, {2, 2}, {1, .5}, {0, 2}, {0, 0}}, 2.5)
}

@(test)
plants_and_feet_agree_where_puddles_are :: proc(t: ^testing.T) {
	for i in 0 ..< 4000 {
		state := Random(i * 7919)
		x, z := range(&state, -4.2, 4.2), range(&state, -54, 54)
		near: [dynamic; len(hollows)]Hollow
		for hollow in hollows {
			if reaches(hollow, z) {
				append(&near, hollow)
			}
		}
		testing.expect_value(t, puddle_margin(x, z, near[:]), puddle_margin(x, z))
	}
}

@(private = "file")
expect_sound :: proc(t: ^testing.T, root: ^Node, most_batches: int, loc := #caller_location) {
	batches, copied := gather(root)
	for part in copied {
		for p in part.node.geometry.positions {
			testing.expect(t, max(abs(p.x), abs(p.y), abs(p.z)) < .02, "A stud is too large", loc = loc)
		}
	}
	testing.expectf(t, len(batches) <= most_batches, "%v batches", len(batches), loc = loc)
	for batch, i in batches {
		mesh := combine(batch)
		defer delete_mesh(mesh)
		testing.expect(t, len(mesh.indices) > 0 && len(mesh.indices) % 3 == 0, loc = loc)
		for index in mesh.indices {
			if int(index) >= len(mesh.positions) {
				testing.fail_now(t, "An index is past the vertices", loc)
			}
		}
		for p in mesh.positions {
			if !(max(abs(p.x), abs(p.y), abs(p.z)) < 1000) {
				testing.expectf(t, false, "Batch %v has a vertex at %v", i, p, loc = loc)
				break
			}
		}
		if sheet, ok := batch.sheet.?; ok {
			testing.expect(t, max(sheet.size.x, sheet.size.y) <= i32(atlas_size), loc = loc)
		}
	}
}

// Every lamp hangs in the concourse or over its stairs, and none leaves a dark stretch.
@(private = "file")
expect_concourse_is_lit :: proc(t: ^testing.T) {
	for lamp in lamps {
		for end in ([?][3]f64{lamp.from, lamp.to}) {
			testing.expect(t, end.x < CONCOURSE_HALF_WIDTH && end.x > -CONCOURSE_HALF_WIDTH - SHOP_DEPTH && end.z < stairs.TOP && end.z > -38)
			testing.expect(t, end.y > stairs.FLOOR && end.y < 0)
		}
		testing.expect(t, lamp.from != lamp.to, "A lamp without a length has no direction")
	}
	for z := stairs.BOTTOM; z > -38; z -= .5 {
		nearest := max(f64)
		for lamp in lamps {
			along := lamp.to - lamp.from
			floor := [3]f64{0, stairs.FLOOR, z}
			share := clamp(linalg.dot(floor - lamp.from, along) / linalg.dot(along, along), 0, 1)
			nearest = min(nearest, linalg.length(lamp.from + along * share - floor) / lamp.reach)
		}
		testing.expect(t, nearest < .6, "Part of the concourse is dark")
	}
}

// Walk down to the ticket gates and back up between the obstacles of the model.
@(private = "file")
expect_stairs_lead_somewhere :: proc(t: ^testing.T) {
	FRAME :: 1. / 60
	world := new(sim.World)
	sim.world_init(world)
	for o in obstacles {
		append(&world.obstacles, sim.Obstacle{o.x, o.z, o.half_width, o.half_depth, o.height, o.base})
	}
	p, out := &world.player, &world.output
	walk :: proc(t: ^testing.T, world: ^sim.World, yaw: f64, seconds: int) {
		p := &world.player
		p.aim, p.yaw = yaw, yaw
		world.input = {forward = 1, fov = 61}
		for frame in 0 ..< seconds * 60 {
			before := p.height
			sim.world_update(world, FRAME, f64(frame) * FRAME)
			testing.expect(t, abs(p.height - before) < .05, "The player falls")
			lens := [3]f64{world.output.camera_x, world.output.camera_y, world.output.camera_z}
			is_under_slab := lens.z < stairs.OPENING_END && lens.y < stairs.CEILING
			testing.expect(t, lens.y > stairs.slope(lens.z) + .1, "The camera is below the ground")
			testing.expect(t, lens.y > .1 || is_under_slab || lens.z > stairs.OPENING_END - .1, "The camera is in the platform")
		}
	}
	for mode, i in ([?]sim.Mode{.First_Person, .Third_Person, .First_Person, .Third_Person}) {
		world.chase.mode = mode
		world.timeline.future = i > 1
		p.position = {0, -10.5}
		p.height = 0
		walk(t, world, 0, 24)
		testing.expect_value(t, out.y, stairs.FLOOR)
		testing.expect(t, out.z < -31 && out.z > -32)
		walk(t, world, 3.14159265, 24)
		testing.expect_value(t, out.y, 0)
		testing.expect(t, out.z > -11)

		// Nobody comes in over the parapet, from any side.
		p.position = {0, -21}
		walk(t, world, 3.14159265, 3)
		testing.expect_value(t, out.y, 0)
	}
}

// Walk from the concourse around the wall behind each doorway, along the room, and out again.
@(private = "file")
expect_toilets_to_be_open :: proc(t: ^testing.T) {
	FRAME :: 1. / 60
	world := new(sim.World)
	sim.world_init(world)
	for o in obstacles {
		append(&world.obstacles, sim.Obstacle{o.x, o.z, o.half_width, o.half_depth, o.height, o.base})
	}
	p, out := &world.player, &world.output
	// Meters across, and behind the front of the room.
	WAY :: [?][2]f64{{1.8, -1}, {1.8, .6}, {2.95, .7}, {2.95, 1.6}, {2.85, 4.4}, {2.95, 1.6}, {2.95, .7}, {1.8, .6}, {1.8, -1}}
	INTO_A_STALL :: [?][2]f64{{1.8, .6}, {2.95, .7}, {2.9, 1.6}, {2.85, 4.43}, {2.1, 4.43}}
	walk :: proc(t: ^testing.T, world: ^sim.World, side: f64, way: [][2]f64) {
		p, out := &world.player, &world.output
		for to in way {
			at := [2]f64{side * to.x, stairs.BOTTOM + to.y}
			arrived := false
			for frame in 0 ..< 8 * 60 {
				away := at - p.position
				if linalg.length(away) < .12 {
					arrived = true
					break
				}
				p.aim = math.atan2(-away.x, -away.y)
				p.yaw = p.aim
				world.input = {forward = .6, fov = 61}
				sim.world_update(world, FRAME, f64(frame) * FRAME)
				testing.expect_value(t, out.y, stairs.FLOOR)
				is_under_platform := out.camera_y > stairs.FLOOR + .1 && out.camera_y < stairs.CEILING
				testing.expectf(t, is_under_platform, "The camera is at %v", out.camera_y)
			}
			testing.expectf(t, arrived, "Nobody gets to %v from %v", at, p.position)
		}
	}
	for mode in ([?]sim.Mode{.First_Person, .Third_Person}) {
		for side in ([?]f64{-1, 1}) {
			world.chase.mode = mode
			p.position = {side * 1.8, stairs.BOTTOM - 2}
			p.height = stairs.FLOOR
			way, stall := WAY, INTO_A_STALL
			walk(t, world, side, way[:])
			walk(t, world, side, stall[:])
		}
	}
	// Whatever works there is within reach, wherever they look from.
	for mode in ([?]sim.Mode{.First_Person, .Third_Person}) {
		for f, i in restroom.fixtures {
			AWAY := [restroom.Kind]f64{.Tap = .78, .Toilet = 1.02, .Urinal = .85}
			sim.world_restart(world)
			world.chase.mode = mode
			world.input = {fov = 61}
			p.position = restroom.place(f, {.05, 0, AWAY[f.kind]}).xz
			p.height = stairs.FLOOR
			low, high := restroom.room_of(f)
			for _ in 0 ..< 90 {
				sim.world_update(world, FRAME, 0)
				to := (low + high) / 2 - {out.camera_x, out.camera_y, out.camera_z}
				p.aim, p.tilt = math.atan2(-to.x, -to.z), math.atan2(to.y, math.hypot(to.x, to.z))
			}
			offer: restroom.Offer
			switch f.kind {
			case .Tap:    offer = .Open_Tap
			case .Toilet: offer = .Flush
			case .Urinal: offer = .Go
			}
			testing.expectf(t, out.fixture_offer == offer, "%v offers %v in %v", f, out.fixture_offer, mode)
			sim.world_use(world)
			flushed: int
			for _ in 0 ..< 60 * 13 {
				sim.world_update(world, FRAME, 0)
				flushed += int(out.flows[i] > .9)
			}
			testing.expectf(t, flushed > 60 * 2, "%v stays dry in %v", f, mode)
		}
	}
	// The platform over them is as solid as ever.
	p.position, p.height = {2.6, -18}, 0
	sim.world_update(world, FRAME, 0)
	testing.expect_value(t, out.y, 0)
}

// One test, because `painter` and what is gathered from it are shared.
@(test)
both_years_and_the_train_are_built :: proc(t: ^testing.T) {
	arena: runtime.Arena
	defer runtime.arena_destroy(&arena)
	context.allocator = runtime.arena_allocator(&arena)
	defer forget()
	@(static) pictures: i32
	painter = {
		paint = proc(artwork: Artwork, seed: ^Random) -> (id: Picture_Id, size: [2]i32) {
			pictures += 1
			return Picture_Id(pictures), {200 + i32(artwork) * 10, 100 + pictures * 37 % 900}
		},
		new_sheet = proc(size: [2]i32) -> Picture_Id {
			pictures += 1
			return Picture_Id(pictures)
		},
		place = proc(sheet, picture: Picture_Id, at, size: [2]i32, margin: i32) {},
		prints = proc(picture: Picture_Id) -> []Print {
			letter, _ := find_letter('高', true)
			return slice.clone([]Print{{letter, {40, 80}, {60, 70}}})
		},
	}
	scene := Scene{root = new_node()}
	for step in station {
		step(&scene)
	}
	expect_sound(t, scene.root, 60)
	expect_bevels_leave_no_gap(t)
	expect_letters_stand_on_their_print(t)
	expect_depth_to_vary(t)
	expect_every_scan(t, scene.root)
	testing.expect(t, len(obstacles) > 0)
	expect_stairs_lead_somewhere(t)
	expect_toilets_to_be_open(t)
	expect_concourse_is_lit(t)
	for step in ruins {
		step(&scene)
	}
	expect_sound(t, scene.root, 60)
	expect_every_scan(t, scene.root)
	expect_seats_are_where_they_are_said_to_be(t, scene.root)
	moving := Scene{root = new_node()}
	for step in train {
		step(&moving)
	}
	expect_sound(t, moving.root, 10)

	testing.expect(t, len(slots) > 1)
	for id_a, a in slots {
		testing.expect(t, min(a.x, a.y) >= ATLAS_MARGIN)
		for id_b, b in slots {
			if id_a == id_b || a.sheet.id != b.sheet.id {
				continue
			}
			GAP :: 2 * ATLAS_MARGIN
			apart := a.x + a.width + GAP <= b.x || b.x + b.width + GAP <= a.x ||
				a.y + a.height + GAP <= b.y || b.y + b.height + GAP <= a.y
			testing.expect(t, apart, "Two pictures overlap on a sheet")
		}
	}
}

// Each lies on paint somewhere, and is of the kind that the list of them says.
@(private = "file")
expect_every_scan :: proc(t: ^testing.T, root: ^Node, loc := #caller_location) {
	SCANS :: #load("../texture-sources/wear/textureholic.txt", string)
	used: map[Scan]int
	batches, _ := gather(root)
	for batch in batches {
		for part in batch.parts {
			paint := part.node.finish.(Paint) or_continue
			if paint.glow == 0 {
				used[scan_of(paint, part.placement.origin)] += 1
			}
		}
	}
	lines := SCANS
	number: Scan
	listed: [Scan_Kind]u32
	for line in strings.split_lines_iterator(&lines) {
		number += 1
		kind, ok := reflect.enum_from_name(Scan_Kind, line[strings.index_byte(line, ' ') + 1:])
		testing.expect(t, ok, loc = loc)
		testing.expect_value(t, scan(kind, listed[kind]), number, loc)
		listed[kind] += 1
		testing.expectf(t, used[number] > 0, "Nothing has scan %v, %v", number, kind, loc = loc)
	}
	testing.expect_value(t, number, 104, loc)
}

// In 2126, when some are gone.
@(private = "file")
expect_seats_are_where_they_are_said_to_be :: proc(t: ^testing.T, root: ^Node) {
	batches, _ := gather(root)
	remaining: [len(benches.places)][2]bit_set[0 ..< benches.SEATS]
	for batch in batches {
		for part in batch.parts {
			// Pieces of others lie flat.
			if !is_shape(part.node, .Other) || part.node.scale != 1 {
				continue
			}
			at := part.placement.origin
			for _, bench in benches.places {
				for i in 0 ..< 2 * benches.SEATS {
					seat := benches.Seat{bench, i / 2, 1 if i % 2 == 1 else -1}
					to := at.xz - [2]f64{seat.side * .041, benches.front_of(seat).y}
					if abs(at.y) < .001 && linalg.length(to) < .001 {
						remaining[bench][i % 2] += {seat.index}
					}
				}
			}
		}
	}
	for _, bench in benches.places {
		for i in 0 ..< 2 * benches.SEATS {
			seat := benches.Seat{bench, i / 2, 1 if i % 2 == 1 else -1}
			testing.expectf(t, benches.is_missing(seat) == (seat.index not_in remaining[bench][i % 2]), "%v, remaining %v", seat, remaining[bench][i % 2])
			front := benches.front_of(seat)
			for o in obstacles {
				away := linalg.abs(front - [2]f64{o.x, o.z}) - {o.half_width, o.half_depth}
				testing.expectf(t, o.base != 0 || linalg.length(linalg.max(away, [2]f64{})) >= sim.PLAYER_RADIUS, "Nobody can stand before %v", seat)
			}
		}
	}
}

// The hole that drinks drop into is seen from inside, closed but for its front, and darker the
// deeper it is.
@(test)
the_tray_is_a_hollow :: proc(t: ^testing.T) {
	context.allocator = context.temp_allocator
	g := tray_geometry()
	middle := [3]f32{-.223, .4, .4}
	for i := 0; i < len(g.indices); i += 3 {
		a, b, c := g.positions[g.indices[i]], g.positions[g.indices[i + 1]], g.positions[g.indices[i + 2]]
		normal := linalg.normalize(linalg.cross(b - a, c - a))
		testing.expectf(t, linalg.dot(normal, g.normals[g.indices[i]]) > .99, "%v %v %v is inside out", a, b, c)
		if max(a.y, b.y, c.y) < .478 {
			testing.expect(t, linalg.dot(normal, middle - a) > 0)
		}
	}
	deepest, shallowest: f32 = 1, 0
	for uv, i in g.uvs {
		testing.expectf(t, uv.x >= 0 && uv.x <= .8 && uv.y >= 0 && uv.y < 3, "%v at %v", uv, g.positions[i])
		if g.positions[i].y > .55 {
			deepest = min(deepest, uv.x)
		} else if g.normals[i].y > .7 {
			shallowest = max(shallowest, uv.x)
		}
	}
	testing.expectf(t, deepest < .05 && shallowest > .4, "%v %v", deepest, shallowest)
}

// What ages does so once, however many parts share it.
@(test)
paper_ages_once :: proc(t: ^testing.T) {
	context.allocator = context.temp_allocator
	print := new_material({opacity = .2, relief = .5, aging = 3, transparent = true})
	root := new_node()
	for _ in 0 ..< 3 {
		sheet(root, print, 0, 0, 0, 1, 1)
	}
	switch_off(root)
	testing.expectf(t, abs(print.opacity - .6) < 1e-9 && abs(print.relief - 1.5) < 1e-9, "%v %v", print.opacity, print.relief)
}

// The shader knows the kind of a scan by its number.
@(test)
shader_knows_the_kinds_of_scans :: proc(t: ^testing.T) {
	SHADER :: #load("../render/scans.wgsl", string)
	metal := scan_counts[.Metal]
	testing.expect(t, strings.contains(SHADER, fmt.tprintf("SCAN_LAST_METAL = %du;", metal)))
	testing.expect(t, strings.contains(SHADER, fmt.tprintf("SCAN_LAST_ENAMEL = %du;", metal + scan_counts[.Enamel])))
	testing.expect(t, strings.contains(SHADER, fmt.tprintf("SCAN_SCULPTED = %du;", sculpt(.Boards))))
}

// Its strips and corners close the box again, facing outwards.
@(private = "file")
expect_bevels_leave_no_gap :: proc(t: ^testing.T) {
	root := new_node()
	box(root, Paint{0xffffff, .5, 0, 0}, 1, 2, 3, .4, .1, .7, .3, .2)
	batches, _ := gather(root)
	mesh := combine(batches[0])
	defer delete_mesh(mesh)
	volume: f64
	sum: [3]f64
	for i := 0; i < len(mesh.indices); i += 3 {
		a, b, c := mesh.indices[i], mesh.indices[i + 1], mesh.indices[i + 2]
		p, q, r := widen(mesh.positions[a]), widen(mesh.positions[b]), widen(mesh.positions[c])
		face := linalg.cross(q - p, r - p) / 2
		sum += face
		volume += linalg.dot(face, p - {1, 2, 3}) / 3
		for corner in ([?]u32{a, b, c}) {
			n := mesh.normals[corner]
			testing.expect(t, linalg.dot(face, [3]f64{f64(n.x), f64(n.y), f64(n.z)}) > 0, "A triangle is turned around")
		}
	}
	testing.expect(t, linalg.length(sum) < 1e-6, "The box is open")
	testing.expect(t, volume < .028 && volume > .0275)
}

// Each place has its own depth, but the same whenever it is built.
@(private = "file")
expect_depth_to_vary :: proc(t: ^testing.T) {
	root := new_node()
	print := label(.Exit)
	depths: [12]f64
	for &depth, i in depths {
		sign := sheet(root, print, f64(i) * .3, 0, 0, 2, .5)
		raise(sign)
		depth = sign.children[0].scale.z
		for other in depths[:i] {
			testing.expect(t, depth != other, "Two signs are as deep")
		}
	}
	again := sheet(root, print, 0, 0, 0, 2, .5)
	raise(again)
	testing.expect_value(t, again.children[0].scale.z, depths[0])
	testing.expect(t, slice.max(depths[:]) > 1.25 * slice.min(depths[:]), "The depths hardly differ")
}

// Both on a sheet and on a poster that is not flat, with its triangles turned the right way and their
// paint from the place of the picture that they are over.
@(private = "file")
expect_letters_stand_on_their_print :: proc(t: ^testing.T) {
	for serif in ([?]bool{false, true}) {
		kanji, ok := find_letter('高', serif)
		testing.expect(t, ok && abs(kanji.advance - 1) < .001, "An em is not the width of a kanji")
		// The print is the front of the letter and nothing between its strokes.
		inside :: proc(letter: ^Letter, p: [2]f64) -> bool {
			for c in letter.front {
				sides := [3]f64{linalg.cross(c[1] - c[0], p - c[0]), linalg.cross(c[2] - c[1], p - c[1]), linalg.cross(c[0] - c[2], p - c[2])}
				if min(sides[0], sides[1], sides[2]) >= 0 {
					return true
				}
			}
			return false
		}
		yen, _ := find_letter('円', serif)
		testing.expect(t, inside(yen, {.5, .6}) && !inside(yen, {.5, .1}) && !inside(yen, {.3, .6}))
	}
	WIDTH, HEIGHT :: 2, .5
	print := label(.Exit)
	root := new_node()
	signs := [2]^Node{sheet(root, print, 0, 0, 0, WIDTH, HEIGHT), relief(root, .Festival, print, 0, 0, 0, WIDTH, HEIGHT)}
	raise(signs[0])
	for sign in signs {
		testing.expect_value(t, len(sign.children), 1)
		letters := sign.children[0]
		g := letters.geometry
		at := placement(letters)
		highest, front, turned: f64
		for i := 0; i < len(g.indices); i += 3 {
			p: [3][3]f64
			for &corner, k in p {
				index := g.indices[i + k]
				corner = at.axes * widen(g.positions[index]) + at.origin
				highest = max(highest, corner.z)
				place := widen(g.positions[index]).xy + .5
				uv := [2]f64{f64(g.uvs[index].x), f64(g.uvs[index].y)}
				testing.expect(t, linalg.length(uv - place) < .02, "The paint is from elsewhere")
			}
			face := linalg.cross(p[1] - p[0], p[2] - p[0]) / 2
			front += face.z
			normal := linalg.transpose(linalg.inverse(at.axes)) * widen(g.normals[g.indices[i]])
			if linalg.dot(face, normal) < 0 {
				turned += linalg.length(face)
			}
		}
		// Letters of 70 pixels are about .07 of that deep, on top of a poster that may be flatter than usual.
		depth := HEIGHT * 70 * .07 / f64(print.color_map.(Picture).size.y)
		on_flat := highest > .549 * depth && highest < 1.001 * depth
		testing.expectf(t, on_flat if sign == signs[0] else highest > .75 * depth, "%v high, not %v", highest, depth)
		// Slivers in the narrowest corners are.
		testing.expectf(t, front > .001 && turned < front * .01, "%v of %v is turned around", turned, front)
	}
}
