#+build !js
package cull

import "core:math"
import "core:math/linalg"
import "core:math/rand"
import "core:testing"

@(private = "file")
Vertex :: struct {
	position: [3]f32,
}

@(private = "file")
random_point :: proc(b: Bounds) -> (p: [3]f32) {
	for &x, i in p {
		x = rand.float32_range(b.low[i], b.high[i])
	}
	return
}

// Reversed depth, as the renderer has it.
@(private = "file")
random_camera :: proc(eye: [3]f32, yaw, pitch: f32) -> (clip, view, projection: matrix[4, 4]f32) {
	NEAR, FAR :: .045, 420
	turn := linalg.matrix4_rotate_f32(yaw, {0, 1, 0}) * linalg.matrix4_rotate_f32(pitch, {1, 0, 0})
	view = linalg.transpose(turn) * linalg.matrix4_translate_f32(-eye)
	scale := 1 / math.tan(f32(61. / 2 * math.RAD_PER_DEG))
	projection[0, 0] = scale * .6
	projection[1, 1] = scale
	projection[2, 2] = NEAR / (FAR - NEAR)
	projection[2, 3] = FAR * NEAR / (FAR - NEAR)
	projection[3, 2] = -1
	return projection * view, view, projection
}

@(private = "file")
TRIANGLES :: WORTH_COLUMNS + 1

// Triangles of all sizes and directions around the platform.
@(private = "file")
random_mesh :: proc() -> (vertices: []Vertex, indices: []u32) {
	vertices = make([]Vertex, TRIANGLES * 3, context.temp_allocator)
	indices = make([]u32, TRIANGLES * 3, context.temp_allocator)
	for i in 0 ..< TRIANGLES {
		center := random_point({{-60, -8, -300}, {60, 20, 300}})
		size := math.pow(10, rand.float32_range(-2, 1.2))
		for j in 0 ..< 3 {
			vertices[i * 3 + j].position = center + random_point({-size, size})
			indices[i * 3 + j] = u32(i * 3 + j)
		}
	}
	return
}

@(test)
chopping_keeps_every_triangle :: proc(t: ^testing.T) {
	vertices, indices := random_mesh()
	chunks := chop(vertices, indices, .07, true)
	defer delete(chunks)
	testing.expect(t, len(chunks) > 100)
	seen := make([]bool, TRIANGLES, context.temp_allocator)
	next: u32
	for c in chunks {
		testing.expect_value(t, c.first, next)
		next += c.count
		for i := c.first; i < next; i += 3 {
			a := indices[i]
			// Whole, and turned the same way.
			testing.expect(t, a % 3 == 0 && indices[i + 1] == a + 1 && indices[i + 2] == a + 2)
			testing.expect(t, !seen[a / 3])
			seen[a / 3] = true
			for j in 0 ..< u32(3) {
				p := vertices[a + j].position
				testing.expect(t, within({c.low + .069, c.high - .069}, p))
			}
		}
	}
	testing.expect_value(t, next, u32(len(indices)))
}

@(test)
all_that_a_camera_sees_is_drawn :: proc(t: ^testing.T) {
	vertices, indices := random_mesh()
	chunks := chop(vertices, indices, 0, true)
	defer delete(chunks)
	drawn := make([]bool, TRIANGLES, context.temp_allocator)
	total := 0
	VIEWS :: 40
	for i in 0 ..< VIEWS {
		eye := random_point(EYES)
		if i % 4 == 0 {
			eye = random_point({{-30, 0, -200}, {30, 10, 200}})
		}
		clip, _, _ := random_camera(eye, rand.float32_range(-4, 4), rand.float32_range(-1.5, 1.5))
		floor := f32(-.5) if i % 2 == 0 else -1000
		view := view_of(clip, eye, floor)
		for &is_drawn in drawn {
			is_drawn = false
		}
		at := 0
		for {
			first, count := next_run(view, chunks, &at) or_break
			total += int(count / 3)
			for j := first; j < first + count; j += 3 {
				drawn[indices[j] / 3] = true
			}
		}
		for is_drawn, j in drawn {
			if is_drawn {
				continue
			}
			corners := [3][3]f32{vertices[j * 3].position, vertices[j * 3 + 1].position, vertices[j * 3 + 2].position}
			if linalg.dot(linalg.cross(corners[1] - corners[0], corners[2] - corners[0]), eye - corners[0]) <= 0 {
				continue // Its back.
			}
			for _ in 0 ..< 4 {
				weights := random_point({0, 1})
				weights /= weights.x + weights.y + weights.z
				p := corners[0] * weights.x + corners[1] * weights.y + corners[2] * weights.z
				at := clip * [4]f32{p.x, p.y, p.z, 1}
				is_seen := p.y > floor && abs(at.x) < at.w && abs(at.y) < at.w && at.z > 0 && at.z < at.w
				testing.expectf(t, !is_seen, "%v is missing from %v", p, eye)
			}
		}
	}
	// Or there would be no point.
	testing.expect(t, total < TRIANGLES * VIEWS / 3)
}

@(test)
runs_go_on_over_small_gaps_of_the_same_level :: proc(t: ^testing.T) {
	SMALL :: 90
	clip, _, _ := random_camera({0, 1, 0}, 0, 0)
	view := view_of(clip, {0, 1, 0}, -1000)
	seen := Bounds{{-.1, .9, -5}, {.1, 1.1, -4}}
	behind := Bounds{{-.1, .9, 4}, {.1, 1.1, 5}}
	runs :: proc(view: View, gap: Chunk, seen: Bounds) -> (count: int, indices: u32) {
		gap := gap
		gap.first = SMALL
		chunks := [?]Chunk{
			{bounds = seen, count = SMALL, coarser = COARSEST},
			gap,
			{bounds = seen, first = SMALL + gap.count, count = SMALL, coarser = COARSEST},
		}
		at := 0
		for {
			_, drawn := next_run(view, chunks[:], &at) or_break
			count += 1
			indices += drawn
		}
		return
	}
	count, indices := runs(view, {bounds = behind, count = SMALL, coarser = COARSEST}, seen)
	testing.expect_value(t, count, 1)
	testing.expect_value(t, indices, 3 * SMALL)
	count, indices = runs(view, {bounds = behind, count = WORTH_ANOTHER_RUN + 3, coarser = COARSEST}, seen)
	testing.expect_value(t, count, 2)
	testing.expect_value(t, indices, 2 * SMALL)
	// Something coarser stands for it.
	count, indices = runs(view, {bounds = behind, count = SMALL}, seen)
	testing.expect_value(t, count, 2)
	testing.expect_value(t, indices, 2 * SMALL)
}

@(test)
a_moved_view_follows_the_mesh :: proc(t: ^testing.T) {
	eye := [3]f32{2, 1.5, 8}
	clip, _, _ := random_camera(eye, .3, 0)
	by := [3]f32{-6, 1, -40}
	view := view_of(clip, eye, -.5)
	for _ in 0 ..< 2000 {
		low := random_point({-60, 60})
		b := Bounds{low, low + random_point({0, 6})}
		testing.expect_value(t, sees(moved(view, by), b), sees(view, {b.low + by, b.high + by}))
	}
}

@(test)
mirrors_hold_all_that_the_water_reflects :: proc(t: ^testing.T) {
	SIZE :: [2]f32{960, 600}
	LEVEL :: f32(.008)
	pools := [?]Pool{{{1, 3}, {3, 8}}, {{-3, -20}, {-1.5, -18}}, {{1.2, -30}, {3.4, -22}}}
	footsteps := [?][4]f32{{2, 4, 9.5, 0}, {-2, -19, 0, 0}}
	TIME :: 10
	checked, spared := 0, 0
	for _ in 0 ..< 400 {
		eye := random_point({{-3.5, .6, -40}, {3.5, 1.9, 20}})
		yaw, pitch := rand.float32_range(-4, 4), rand.float32_range(-1.2, .3)
		clip, view, projection := random_camera(eye, yaw, pitch)
		below := [3]f32{eye.x, 2 * LEVEL - eye.y, eye.z}
		mirrored_clip, _, _ := random_camera(below, yaw, -pitch)
		area, ok := footprint(pools[:], LEVEL, STEEPEST_PUDDLE, footsteps[:], TIME, mirrored_clip, projection, below, SIZE)
		if !ok || area.high.x - area.low.x < SIZE.x || area.high.y - area.low.y < SIZE.y {
			spared += 1
		}
		for pool in pools {
			for _ in 0 ..< 200 {
				at := random_point({{pool.low.x, LEVEL, pool.low.y}, {pool.high.x, LEVEL, pool.high.y}})
				seen := clip * [4]f32{at.x, at.y, at.z, 1}
				if abs(seen.x) >= seen.w || abs(seen.y) >= seen.w {
					continue
				}
				// As in water.wgsl, at its steepest.
				range := linalg.distance(at, eye)
				slope: f32 = STEEPEST_PUDDLE
				if linalg.distance(at.xz, footsteps[0].xy) < 1.52 {
					slope += .13 * 1.44
				}
				slope *= 1 - .83 * math.smoothstep(f32(6), 25, range)
				angle := rand.float32_range(0, 2 * math.PI)
				normal := linalg.normalize([3]f32{slope * math.cos(angle), 1, slope * math.sin(angle)})
				ray := linalg.normalize(at - eye)
				up := ray - 2 * linalg.dot(ray, normal) * normal
				down := (view * [4]f32{up.x, -up.y, up.z, 0}).xyz
				place := [2]f32{projection[0, 0], projection[1, 1]} * down.xy / max(-down.z, .001)
				// The mirror's image is upside down, and its rows with it.
				pixel := linalg.clamp((place + 1) / 2 * SIZE, .5, SIZE - .5)
				checked += 1
				testing.expectf(
					t,
					ok && pixel.x >= area.low.x && pixel.x <= area.high.x && pixel.y >= area.low.y && pixel.y <= area.high.y,
					"%v is outside %v", pixel, area,
				)
			}
		}
	}
	testing.expect(t, checked > 5000)
	testing.expect(t, spared > 200)
}

@(test)
cropping_fills_the_view_with_the_area :: proc(t: ^testing.T) {
	size := [2]f32{960, 600}
	area := Area{{240, 60}, {480, 210}}
	place := proc(pixel, size: [2]f32) -> [4]f32 {
		return {pixel.x / size.x * 2 - 1, 1 - pixel.y / size.y * 2, .3, 1}
	}
	m := crop(area, size)
	testing.expect(t, linalg.distance(m * place(area.low, size), [4]f32{-1, 1, .3, 1}) < 1e-5)
	testing.expect(t, linalg.distance(m * place(area.high, size), [4]f32{1, -1, .3, 1}) < 1e-5)
}
