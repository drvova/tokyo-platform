#+build !js
package model

import "base:runtime"
import "core:testing"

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

// One test, because `page` and what is gathered from it are shared.
@(test)
both_years_and_the_train_are_built :: proc(t: ^testing.T) {
	arena: runtime.Arena
	defer runtime.arena_destroy(&arena)
	context.allocator = runtime.arena_allocator(&arena)
	defer forget()
	@(static) pictures: i32
	page = {
		paint = proc "contextless" (name: string, seed: ^Random, size: ^[2]i32) -> Picture_Id {
			pictures += 1
			size^ = {i32(len(name)) * 40, 100 + pictures * 37 % 900}
			return Picture_Id(pictures)
		},
		new_sheet = proc "contextless" (width, height: i32) -> Picture_Id {
			pictures += 1
			return Picture_Id(pictures)
		},
		place = proc "contextless" (sheet, picture: Picture_Id, x, y, margin: i32) {},
	}
	scene := Scene{root = new_node()}
	for step in station {
		step(&scene)
	}
	expect_sound(t, scene.root, 60)
	testing.expect(t, len(obstacles) > 0)
	for step in ruins {
		step(&scene)
	}
	expect_sound(t, scene.root, 60)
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
