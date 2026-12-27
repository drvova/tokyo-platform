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
RADIUS :: 20

// A ball without seams, all around the origin.
@(private = "file")
ball :: proc() -> (vertices: []Vertex, indices: []u32) {
	RINGS, SIDES :: 150, 300
	vertices = make([]Vertex, RINGS * SIDES + 2, context.temp_allocator)
	list := make([dynamic]u32, context.temp_allocator)
	top, bottom := u32(RINGS * SIDES), u32(RINGS * SIDES + 1)
	vertices[top].position = {0, RADIUS, 0}
	vertices[bottom].position = {0, -RADIUS, 0}
	for ring in 0 ..< RINGS {
		tilt := math.PI * f32(ring + 1) / (RINGS + 1)
		for side in 0 ..< SIDES {
			turn := 2 * math.PI * f32(side) / SIDES
			vertices[ring * SIDES + side].position = RADIUS * [3]f32{math.sin(tilt) * math.cos(turn), math.cos(tilt), math.sin(tilt) * math.sin(turn)}
			a, b := u32(ring * SIDES + side), u32(ring * SIDES + (side + 1) % SIDES)
			switch ring {
			case 0:         append(&list, top, b, a)
			case RINGS - 1: append(&list, bottom, a, b)
			}
			if ring < RINGS - 1 {
				append(&list, a, b, a + SIDES, b, b + SIDES, a + SIDES)
			}
		}
	}
	return vertices, list[:]
}

@(private = "file")
any_vertex :: proc(a, b: Vertex) -> f32 {
	return 1
}

// Everything in every direction from `eye`.
@(private = "file")
drawn_from :: proc(chunks: []Chunk, sorted: []u32, eye: [3]f32, tolerance: f32) -> []u32 {
	drawn := make([dynamic]u32, context.temp_allocator)
	view := View{floor = min(f32), eye = eye, tolerance = tolerance}
	at := 0
	for {
		first, count := next_run(view, chunks, &at) or_break
		append(&drawn, ..sorted[first:][:count])
	}
	return drawn[:]
}

@(test)
nothing_opens_between_levels :: proc(t: ^testing.T) {
	vertices, indices := ball()
	full := len(indices)
	chunks, sorted := clusters(vertices, indices, any_vertex, false)
	defer delete(chunks)
	defer delete(sorted)
	least := full
	for i in 0 ..< 60 {
		direction := linalg.normalize([3]f32{rand.float32_range(-1, 1), rand.float32_range(-1, 1), rand.float32_range(-1, 1)})
		eye := direction * rand.float32_range(RADIUS + .5, RADIUS * 12)
		tolerance := f32(.004) * f32(i % 4)
		drawn := drawn_from(chunks, sorted, eye, tolerance)
		least = min(least, len(drawn))
		sides := make(map[[2]u32]int, context.temp_allocator)
		for j := 0; j < len(drawn); j += 3 {
			middle: [3]f32
			for k in 0 ..< 3 {
				a, b := drawn[j + k], drawn[j + (k + 1) % 3]
				sides[{a, b}] += 1
				middle += vertices[a].position / 3
			}
			// Flat triangles are inside of the ball even at full detail.
			off := RADIUS - linalg.length(middle)
			testing.expectf(t, off < .06 + 2 * tolerance * linalg.distance(eye, middle), "%v off from %v", off, eye)
		}
		for side, times in sides {
			if times != 1 || sides[{side[1], side[0]}] != 1 {
				testing.expectf(t, false, "A side has a gap from %v at %v", eye, tolerance)
				break
			}
		}
		if tolerance == 0 {
			testing.expect_value(t, len(drawn), full)
		}
	}
	// Or there would be no point.
	testing.expect(t, least < full / 10)
}

@(test)
small_parts_go_when_they_cannot_be_seen :: proc(t: ^testing.T) {
	COUNT :: 4000
	vertices := make([]Vertex, COUNT * 3, context.temp_allocator)
	indices := make([]u32, COUNT * 3, context.temp_allocator)
	SHAPE := [3][3]f32{{0, 0, 0}, {.02, 0, 0}, {0, .02, 0}}
	for &v, i in vertices {
		v.position = {f32(i / 3 % 60), f32(i / 3 / 60), 0} + SHAPE[i % 3]
		indices[i] = u32(i)
	}
	chunks, sorted := clusters(vertices, indices, any_vertex, false)
	defer delete(chunks)
	defer delete(sorted)
	testing.expect_value(t, len(drawn_from(chunks, sorted, {30, 30, 5}, .0001)), len(indices))
	testing.expect(t, len(drawn_from(chunks, sorted, {30, 30, 200}, .001)) < len(indices) / 4)
}

@(test)
only_coarse_enough_is_drawn_once :: proc(t: ^testing.T) {
	vertices, indices := ball()
	chunks, sorted := clusters(vertices, indices, any_vertex, false)
	defer delete(chunks)
	defer delete(sorted)
	for c in chunks {
		// What stands for a cluster is never finer, nor closer.
		testing.expect(t, c.coarser.error >= c.own.error)
		if c.coarser != COARSEST {
			testing.expect(t, linalg.distance(c.own.center, c.coarser.center) + c.own.radius <= c.coarser.radius * 1.0001)
		}
	}
}
