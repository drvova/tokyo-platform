#+build !js
package bake

import "core:math"
import "core:math/linalg"
import "core:math/rand"
import "core:testing"

@(private="file")
random_vector :: proc() -> [3]f32 {
	return {rand.float32() * 2 - 1, rand.float32() * 2 - 1, rand.float32() * 2 - 1}
}

// Half of a side of a box around the origin, seen from inside.
@(private="file")
room :: proc(half: f32, color: [3]f32, glow: f32) -> (triangles: [dynamic]Triangle) {
	for axis in 0 ..< 3 {
		for side in ([?]f32{-1, 1}) {
			u, v: [3]f32
			u[(axis + 1) % 3], v[(axis + 2) % 3] = half, half
			if side > 0 {
				u, v = v, u
			}
			middle: [3]f32
			middle[axis] = half * side
			a, b, c, d := middle - u - v, middle + u - v, middle + u + v, middle - u + v
			append(&triangles, Triangle{{a, b, c}, color, glow}, Triangle{{a, c, d}, color, glow})
		}
	}
	return
}

@(test)
boxes_find_what_a_search_of_all_triangles_does :: proc(t: ^testing.T) {
	triangles := make([]Triangle, 3000)
	defer delete(triangles)
	for &triangle in triangles {
		at := random_vector() * 10
		triangle.corners = {at, at + random_vector(), at + random_vector()}
	}
	bvh := bvh_make(triangles)
	defer bvh_destroy(&bvh)
	testing.expect(t, len(bvh.nodes) > 1000)
	all := Bvh{triangles = triangles}
	append(&all.nodes, Node{box = bvh.nodes[0].box, count = u32(len(triangles))})
	defer bvh_destroy(&all)
	hits := 0
	for _ in 0 ..< 3000 {
		from, towards := random_vector() * 12, linalg.normalize(random_vector())
		expected, is_hit := bvh_hit(all, from, towards, false)
		hit, ok := bvh_hit(bvh, from, towards, false)
		testing.expect_value(t, ok, is_hit)
		testing.expect_value(t, hit, expected)
		_, ok = bvh_hit(bvh, from, towards, true)
		testing.expect_value(t, ok, is_hit)
		hits += int(is_hit)
	}
	testing.expect(t, hits > 500 && hits < 2900)
}

@(test)
normals_face_the_ray :: proc(t: ^testing.T) {
	triangles := [?]Triangle{{corners = {{0, 0, 0}, {1, 0, 0}, {0, 1, 0}}}}
	bvh := bvh_make(triangles[:])
	defer bvh_destroy(&bvh)
	for side in ([?]f32{-1, 1}) {
		hit, ok := bvh_hit(bvh, {.2, .2, 3 * side}, {0, 0, -side}, false)
		testing.expect(t, ok)
		testing.expect_value(t, hit.distance, 3)
		testing.expect_value(t, hit.normal, [3]f32{0, 0, side})
		testing.expect_value(t, hit.from_back, side < 0)
	}
}

// Light that bounces between walls which give off as much as they reflect adds up to a
// geometric series.
@(test)
light_adds_up_in_a_closed_room :: proc(t: ^testing.T) {
	triangles := room(2, .5, 1)
	defer delete(triangles)
	bvh := bvh_make(triangles[:])
	defer bvh_destroy(&bvh)
	station := station_make(bvh, {}, false)
	directions := ray_directions()
	for light in probe_light(&station, &directions, {.3, -.2, .1}) {
		testing.expect(t, linalg.length(light - (.5 + .25 + .125)) < 1e-4)
	}
}

@(test)
sun_shines_on_the_floor_unless_a_roof_shades_it :: proc(t: ^testing.T) {
	COLOR :: [3]f32{.2, .4, .6}
	floor := [3][3]f32{{0, 0, 9000}, {9000, 0, -9000}, {-9000, 0, -9000}}
	roof := floor
	for &corner in roof {
		corner.y = 100
	}
	night := [1][3]f32{}
	directions := ray_directions()
	for is_roofed in ([?]bool{false, true}) {
		triangles := [?]Triangle{{corners = floor, color = COLOR}, {corners = roof}}
		bvh := bvh_make(triangles[:2 if is_roofed else 1])
		defer bvh_destroy(&bvh)
		station := station_make(bvh, {{1, 1}, night[:]}, false)
		expected: [3]f32
		if !is_roofed {
			expected = COLOR * station.sunlight * station.sun.y / math.PI
		}
		below := probe_light(&station, &directions, {0, 1, 0})[3]
		testing.expectf(t, linalg.length(below - expected) < .03, "%v is not %v", below, expected)
	}
}

@(test)
walls_are_dark_inside :: proc(t: ^testing.T) {
	triangles := room(.1, .5, 1)
	defer delete(triangles)
	for &triangle in triangles {
		triangle.corners = triangle.corners.xzy // Seen from outside.
	}
	bvh := bvh_make(triangles[:])
	defer bvh_destroy(&bvh)
	station := station_make(bvh, {}, false)
	directions := ray_directions()
	testing.expect_value(t, probe_light(&station, &directions, 0), Probe{0 ..< 6 = .06})
}

@(test)
sky_files_are_read :: proc(t: ^testing.T) {
	header := "#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y 2 +X 8\n"
	rows := [?]byte{
		2, 2, 0, 8, 136, 255, 8, 0, 51, 102, 153, 204, 255, 0, 0, 136, 0, 136, 128,
		2, 2, 0, 8, 136, 0, 136, 0, 136, 255, 136, 129,
	}
	file: [dynamic]byte
	defer delete(file)
	append(&file, header)
	append(&file, ..rows[:])
	sky, ok := sky_read(file[:])
	defer delete(sky.texels)
	testing.expect(t, ok)
	testing.expect_value(t, sky.size, [2]int{8, 2})
	testing.expect(t, linalg.length(sky.texels[2] - {1, .4, 0}) < 1e-6)
	testing.expect(t, linalg.length(sky.texels[15] - {0, 0, 2}) < 1e-6)
	// Around the back, and past the zenith.
	testing.expect(t, linalg.length(sky_sample(sky, 1 + 2.5 / 8, 2) - {1, .4, 0}) < 1e-5)
	testing.expect(t, linalg.length(sky_sample(sky, 0, .5) - {.5, 0, 1}) < 1e-5)
	for length in 0 ..< len(file) {
		_, ok = sky_read(file[:length])
		testing.expect(t, !ok)
	}
	testing.expect(t, !math.is_nan(sky.texels[0].x))
}
