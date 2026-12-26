#+test
package shapes

import "core:fmt"
import "core:math"
import "core:math/linalg"
import "core:math/rand"
import "core:slice"
import "core:strings"
import "core:testing"

@(private="file")
SKEWED :: Splat{
	center     = {0.4, -0.3, -4},
	color      = 0x4080ff,
	variance   = {0.0100, 0.0060, 0.0090},
	covariance = {0.0040, -0.0030, 0.0020},
	opacity    = 0.8,
}

@(private="file")
view_of_test :: proc() -> (view: View) {
	view = {view = linalg.matrix4_rotate_f32(0.1, {0, 1, 0}), viewport = {1600, 900}, blur = 0.1, ambient = 0.3, sun = {0, 1, 0}}
	view.projection = linalg.matrix4_perspective_f32(0.9, 1600.0 / 900, 0.1, 100)
	return
}

@(private="file")
pixels :: proc(clip: [4]f32, view: View) -> [2]f32 {
	return clip.xy / clip.w * view.viewport * 0.5
}

@(test)
layouts_match_the_buffers :: proc(t: ^testing.T) {
	testing.expect_value(t, size_of(Splat), 48)
	testing.expect_value(t, size_of(Vertex), 32)
	testing.expect_value(t, size_of(Triangle), 48)
	testing.expect_value(t, size_of(View), 160)
	testing.expect_value(t, offset_of(View, sun), 144)
}

// Points thrown as the Gaussian says must spread over the screen as the square does.
@(test)
splat_covers_what_it_projects_to :: proc(t: ^testing.T) {
	rand.reset(7)
	view := view_of_test()
	splat := SKEWED
	// The lower triangle whose square is the covariance matrix.
	v, c := splat.variance, splat.covariance
	a := math.sqrt(v.x)
	b, d := c.x / a, c.y / a
	e := math.sqrt(v.y - b * b)
	f := (c.z - d * b) / e
	g := math.sqrt(v.z - d * d - f * f)

	COUNT :: 200_000
	sum: [2]f64
	squares: [3]f64
	for _ in 0 ..< COUNT {
		n := [3]f32{rand.float32_normal(0, 1), rand.float32_normal(0, 1), rand.float32_normal(0, 1)}
		p := splat.center + {a * n.x, b * n.x + e * n.y, d * n.x + f * n.y + g * n.z}
		at := pixels(view.projection * view.view * [4]f32{p.x, p.y, p.z, 1}, view)
		sum += {f64(at.x), f64(at.y)}
		squares += {f64(at.x * at.x), f64(at.x * at.y), f64(at.y * at.y)}
	}
	mean := sum / COUNT
	thrown := squares / COUNT - {mean.x * mean.x, mean.x * mean.y, mean.y * mean.y}

	corners: [3][2]f32
	for &corner, i in corners {
		corner = pixels(splat_vertex(u32(i), splat, view).clip, view)
	}
	// The half axes of the ellipse, one standard deviation long.
	u, w := (corners[1] - corners[0]) / (2 * CUT), (corners[2] - corners[0]) / (2 * CUT)
	drawn := [3]f64{f64(u.x * u.x + w.x * w.x), f64(u.x * u.y + w.x * w.y), f64(u.y * u.y + w.y * w.y)}
	size := thrown.x + thrown.z
	for i in 0 ..< 3 {
		testing.expectf(t, abs(drawn[i] - thrown[i]) < size * 0.02, "%v is drawn for %v", drawn, thrown)
	}
	testing.expect(t, abs(linalg.dot(u, w)) < linalg.length(u) * linalg.length(w) * 1e-3)
}

@(test)
axes_hold_for_round_and_straight_splats :: proc(t: ^testing.T) {
	view := view_of_test()
	view.view = 1
	for variance in ([?][3]f32{{0.01, 0.01, 0.01}, {0.01, 0.0001, 0.0001}, {0.0001, 0.01, 0.0001}, 0}) {
		splat := Splat{center = {0, 0, -3}, variance = variance, opacity = 1}
		a, b := splat_vertex(0, splat, view), splat_vertex(5, splat, view)
		extent := linalg.abs(pixels(b.clip, view) - pixels(a.clip, view)) / (2 * CUT)
		focal := view.projection[1, 1] * view.viewport.y / 2 / 3
		// Longest along x for the round one, by either order of the axes.
		for axis in 0 ..< 2 {
			expected := math.sqrt(variance[axis] * focal * focal + view.blur)
			testing.expectf(t, abs(extent[axis] - expected) < 0.01 * expected, "%v: %v is not %v", variance, extent[axis], expected)
		}
		testing.expect(t, b.color.a >= 0 && b.color.a <= 1)
	}
}

// Every corner of a flat splat has the depth of the plane that it lies in.
@(test)
flat_splat_has_the_depth_of_its_plane :: proc(t: ^testing.T) {
	view := view_of_test()
	view.blur = 1e-4
	turn := linalg.matrix3_rotate_f32(0.7, linalg.normalize([3]f32{1, 2, 0.5}))
	spread := turn * linalg.matrix3_scale([3]f32{0.0004, 0.0001, 0}) * linalg.transpose(turn)
	splat := Splat{
		center     = {0.3, 0.2, -5},
		variance   = {spread[0, 0], spread[1, 1], spread[2, 2]},
		covariance = {spread[0, 1], spread[0, 2], spread[1, 2]},
		opacity    = 1,
	}
	back := linalg.inverse(view.projection * view.view)
	for corner in u32(0) ..< 6 {
		clip := splat_vertex(corner, splat, view).clip
		p := back * (clip / clip.w)
		away := linalg.dot(p.xyz / p.w - splat.center, turn[2])
		testing.expectf(t, abs(away) < 0.0015, "%v m off the plane", away)
	}
}

// Light must not depend on how far away it is seen from.
@(test)
small_splats_fade :: proc(t: ^testing.T) {
	view := view_of_test()
	view.view = 1
	splat := Splat{center = {0, 0, -50}, variance = 1e-6, opacity = 1}
	focal := view.projection[1, 1] * view.viewport.y / 2 / 50
	share := 1e-6 * focal * focal / (1e-6 * focal * focal + view.blur)
	testing.expect(t, abs(splat_vertex(0, splat, view).color.a - share) < 0.02 * share)
}

@(test)
nothing_behind_the_eye :: proc(t: ^testing.T) {
	clip := splat_vertex(0, Splat{center = {0, 0, 2}, variance = 1, opacity = 1}, view_of_test()).clip
	testing.expect(t, clip.z > clip.w)
}

@(test)
square_is_two_triangles :: proc(t: ^testing.T) {
	area: f32
	for first in ([2]u32{0, 3}) {
		a, b, c := square_corner(first), square_corner(first + 1), square_corner(first + 2)
		half := linalg.cross(b - a, c - a) / 2
		testing.expect(t, abs(half) == 2)
		area += abs(half)
	}
	testing.expect_value(t, area, 4)
}

// Against points thrown evenly on the triangle.
@(test)
triangle_becomes_its_spread :: proc(t: ^testing.T) {
	rand.reset(11)
	shape := Triangle{a = {0, 0, 0}, b = {2, 0, 1}, c = {0, 1, 3}, color = 5}
	splat := triangle_splat(shape, 1, 0.5)
	COUNT :: 200_000
	squares, mixed: [3]f64
	for _ in 0 ..< COUNT {
		u, v := rand.float32(), rand.float32()
		if u + v > 1 {
			u, v = 1 - u, 1 - v
		}
		p := linalg.array_cast(shape.a + (shape.b - shape.a) * u + (shape.c - shape.a) * v - splat.center, f64)
		squares += p * p
		mixed += {p.x * p.y, p.x * p.z, p.y * p.z}
	}
	for i in 0 ..< 3 {
		testing.expect(t, abs(squares[i] / COUNT - f64(splat.variance[i])) < 0.01)
		testing.expect(t, abs(mixed[i] / COUNT - f64(splat.covariance[i])) < 0.01)
	}
	testing.expect_value(t, splat.color, 5)
}

@(test)
colors_are_close_to_srgb :: proc(t: ^testing.T) {
	for i in 0 ..< u32(256) {
		s := f32(i) / 255
		exact := s / 12.92 if s <= 0.04045 else math.pow((s + 0.055) / 1.055, 2.4)
		testing.expect(t, linalg.max(linalg.abs(linear_color(i | i << 8 | i << 16) - exact)) < 0.004)
	}
}

@(test)
farthest_splat_comes_first :: proc(t: ^testing.T) {
	rand.reset(3)
	splats := make([]Splat, 5000)
	defer delete(splats)
	for &s in splats {
		s.center = {rand.float32_range(-3, 3), rand.float32_range(-3, 3), rand.float32_range(-3, 3)}
	}
	sorter := sorter_make(len(splats))
	defer sorter_destroy(&sorter)
	forward := linalg.normalize([3]f32{1, 2, -3})
	sort_far_first(&sorter, splats, forward)
	seen := make([]bool, len(splats))
	defer delete(seen)
	before := math.INF_F32
	for i in sorter.order {
		testing.expect(t, !seen[i])
		seen[i] = true
		depth := linalg.dot(splats[i].center, forward)
		testing.expect(t, depth <= before + 20.0 / 65535)
		before = depth
	}
	// All in one place, or none at all.
	for &s in splats {
		s.center = 1
	}
	sort_far_first(&sorter, splats, forward)
	testing.expect_value(t, sorter.order[4999], 4999)
	none: Sorter
	sort_far_first(&none, nil, forward)
}

@(private="file")
CUBE_FACE :: `ply
format ascii 1.0
comment made by hand
element vertex 4
property float x
property float y
property float z
property uchar red
property uchar green
property uchar blue
element face 1
property list uchar int vertex_indices
end_header
0 0 0 255 0 0
2 0 0 0 255 0
2 2 0 0 0 255
0 2 0 10 20 30
4 0 1 2 3
`

@(test)
reads_a_mesh_as_text :: proc(t: ^testing.T) {
	shape, problem := read_ply(transmute([]byte)string(CUBE_FACE))
	defer shape_destroy(&shape)
	testing.expect_value(t, problem, Problem.None)
	testing.expect(t, slice.equal(shape.indices, []u32{0, 1, 2, 0, 2, 3}))
	testing.expect_value(t, shape.vertices[2].position, [3]f32{2, 2, 0})
	testing.expect_value(t, shape.vertices[3].color, 10 | 20 << 8 | 30 << 16)
	testing.expect_value(t, shape.vertices[1].normal, [3]f32{0, 0, 1})
}

@(private="file")
trained_file :: proc(values: []$T, order: string) -> []byte {
	b := strings.builder_make()
	fmt.sbprintf(&b, "ply\nformat binary_%s_endian 1.0\nelement vertex 1\n", order)
	for name in ([?]string{
		"x", "y", "z", "f_dc_0", "f_dc_1", "f_dc_2", "f_rest_0", "opacity",
		"scale_0", "scale_1", "scale_2", "rot_0", "rot_1", "rot_2", "rot_3",
	}) {
		fmt.sbprintf(&b, "property float %s\n", name)
	}
	fmt.sbprint(&b, "end_header\n")
	strings.write_bytes(&b, slice.to_bytes(values))
	return b.buf[:]
}

@(test)
reads_trained_splats_of_both_byte_orders :: proc(t: ^testing.T) {
	// A quarter turn about z, so that its length along x points along y.
	h := math.sqrt(f32(0.5))
	values := [15]f32{1, 2, 3, 0, 5, -5, 99, 0, math.ln(f32(0.5)), math.ln(f32(0.2)), math.ln(f32(0.1)), h, 0, 0, h}
	big: [15]f32be
	for v, i in values {
		big[i] = f32be(v)
	}
	files := [2][]byte{trained_file(values[:], "little"), trained_file(big[:], "big")}
	for file in files {
		defer delete(file)
		shape, problem := read_ply(file)
		defer shape_destroy(&shape)
		testing.expect_value(t, problem, Problem.None)
		s := shape.splats[0]
		testing.expect_value(t, s.center, [3]f32{1, 2, 3})
		testing.expect_value(t, s.color, 0x00ff80)
		testing.expect_value(t, s.opacity, 0.5)
		testing.expect(t, linalg.length(s.variance - {0.04, 0.25, 0.01}) < 1e-5)
		testing.expect(t, linalg.length(s.covariance) < 1e-5)
	}
}

@(test)
refuses_broken_files :: proc(t: ^testing.T) {
	Case :: struct {
		from, to: string,
		problem:  Problem,
	}
	for c in ([?]Case{
		{"ply\n", "obj\n", .Not_Ply},
		{"uchar red", "color red", .Unsupported},
		{"format ascii 1.0\n", "", .Unsupported},
		{"end_header", "", .Cut_Short},
		{"4 0 1 2 3", "4 0 1 2", .Cut_Short},
		{"4 0 1 2 3", "4 0 1 2 4", .Bad_Index},
		{"4 0 1 2 3", "4 0 1 2 -1", .Bad_Index},
		{"vertex 4", "vertex 1999999", .Cut_Short},
		{"vertex 4", "vertex 9999999", .Too_Large},
		{"vertex 4", "vertex -4", .Unsupported},
		{"float x", "float u", .Empty},
	}) {
		text, _ := strings.replace(CUBE_FACE, c.from, c.to, 1)
		defer delete(text)
		shape, problem := read_ply(transmute([]byte)text)
		testing.expectf(t, problem == c.problem, "%q gives %v", c.to, problem)
		testing.expect(t, shape.vertices == nil)
	}
}

@(test)
stands_on_the_floor :: proc(t: ^testing.T) {
	shape, _ := read_ply(transmute([]byte)string(CUBE_FACE))
	defer shape_destroy(&shape)
	stand(&shape, {5, -1, 7})
	testing.expect(t, linalg.length(shape.vertices[0].position - {4.15, -1, 7}) < 1e-5)
	testing.expect(t, linalg.length(shape.vertices[2].position - {5.85, 0.7, 7}) < 1e-5)
	testing.expect(t, linalg.length(shape.low - {4.15, -1, 7}) < 1e-5)
	testing.expect(t, linalg.length(shape.high - {5.85, 0.7, 7}) < 1e-5)

	splats := [?]Splat{SKEWED, SKEWED}
	splats[1].center.y -= 2
	upside := Shape{splats = splats[:], is_upside_down = true}
	stand(&upside, 0)
	// What was above is below, and it still leans as it did after half a turn about x.
	testing.expect(t, splats[1].center.y > splats[0].center.y)
	scale := splats[0].variance.x / SKEWED.variance.x
	testing.expect(t, linalg.length(splats[0].covariance / scale - {-0.004, 0.003, 0.002}) < 1e-6)
}
