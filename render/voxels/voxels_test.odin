#+build !js
package voxels

import "core:math/linalg"
import "core:testing"

@(private = "file")
add_square :: proc(g: ^Grid, corner, along, across: [3]f32, color: [3]f32) {
	add_triangle(g, {corner, corner + along, corner + along + across}, color, 0)
	add_triangle(g, {corner, corner + along + across, corner + across}, color, 0)
}

@(test)
all_of_a_surface_is_counted :: proc(t: ^testing.T) {
	g := make_grid({-1, -1, -1}, .25, 8)
	defer delete_grid(g)
	add_square(&g, {-.9, -.3, -.8}, {1.7, 0, .2}, {0, .3, 1.5}, {.5, .25, 1})
	area, red: f32
	normal: [3]f32
	for c in g.cells {
		area += c.area
		red += c.color.r
		normal += c.normal
	}
	expected := linalg.cross([3]f32{1.7, 0, .2}, [3]f32{0, .3, 1.5})
	testing.expect(t, abs(area - linalg.length(expected)) < 1e-4)
	testing.expect(t, abs(red - area / 2) < 1e-4)
	testing.expect(t, linalg.distance(normal, expected) < 1e-4)
}

@(test)
a_wall_stops_everything_and_a_wire_little :: proc(t: ^testing.T) {
	g := make_grid(0, .25, 8)
	defer delete_grid(g)
	add_square(&g, {0, 0, .6}, {2, 0, 0}, {0, 2, 0}, 1)
	add_square(&g, {0, 1.1, 1.6}, {2, 0, 0}, {0, .01, 0}, 1)
	for y in 0 ..< 8 {
		for x in 0 ..< 8 {
			// Along the diagonal the rows of the two halves do not line up.
			testing.expect(t, coverage(g, g.cells[(2 * 8 + y) * 8 + x]) > .4)
			testing.expect(t, coverage(g, g.cells[(5 * 8 + y) * 8 + x]) == 0)
		}
	}
	testing.expect(t, abs(coverage(g, g.cells[(6 * 8 + 4) * 8 + 3]) - .04) < .011)
	// Seen from far away, the wall still stops everything along its way.
	levels := images(g, 3)
	defer {
		for level in levels {
			delete(level)
		}
		delete(levels)
	}
	testing.expect_value(t, len(levels[2]), 2 * 2 * 2 * 2)
	testing.expect(t, levels[1][(1 * 4 + 1) * 8 + 1].a > 150)
}
