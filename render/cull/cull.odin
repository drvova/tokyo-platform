/*
What a camera can see of the station, and how little of it needs drawing.

A mesh is chopped once into chunks: its triangles are sorted so that those near each
other follow one another, and what is in view is a few ranges of the same indices.
Everything here leaves the picture as it is. Nothing touches the GPU.
*/
package cull

import "base:intrinsics"
import "core:math"
import "core:math/linalg"

Bounds :: struct {
	low, high: [3]f32,
}

NOWHERE :: Bounds{max(f32), min(f32)}

Chunk :: struct {
	using bounds: Bounds,
	first, count: u32, // Into the indices.
	turned_away:  bool, // Shows only its back to every eye within `EYES`.
	hides:        bool, // Has triangles that are worth drawing first, only for their depth.
	own, coarser: Detail, // Its own, and that of what stands for it. See detail.odin.
}

View :: struct {
	planes:        [6][4]f32, // Facing inwards. The fourth is the distance from the origin.
	floor:         f32, // Nothing below it is drawn.
	is_among_eyes: bool, // Whether the camera is within `EYES`.
	eye:           [3]f32,
	tolerance:     f32, // What cannot be told at a distance of one, in meters.
}

// Where a visitor's head can be, down to the concourse, and its reflections below the
// platform.
@(rodata)
EYES := Bounds{{-4, -7.25, -54}, {4, 2, 54}}

// Triangles from which a mesh is worth chopping, first along the platform and then
// across it as well.
@(private)
WORTH_ROWS :: 8000
@(private)
WORTH_COLUMNS :: 50_000

@(private)
ROW_LENGTH :: 4
@(private)
MOST_ROWS :: 128
// Longer triangles would stretch the bounds of a row.
@(private)
LONG :: 9
// How many indices to rather draw for nothing than to start another run.
@(private)
WORTH_ANOTHER_RUN :: 3 * 512
// Just under the water on the tracks. Hides most of what is there.
@(private)
SUNKEN :: -.52

// In the order they are drawn. What is near hides what is far.
@(private)
Column :: enum {
	Right_Half,
	Left_Half,
	Right_Edge,
	Left_Edge,
	Long,
	Left_Sunken,
	Right_Sunken,
	Left_City,
	Right_City,
}

@(require_results)
include :: proc(b: Bounds, point: [3]f32) -> Bounds {
	return {linalg.min(b.low, point), linalg.max(b.high, point)}
}

@(require_results)
within :: proc(b: Bounds, point: [3]f32) -> bool {
	return linalg.clamp(point, b.low, b.high) == point
}

@(require_results)
distance_to :: proc(b: Bounds, point: [3]f32) -> f32 {
	return linalg.distance(linalg.clamp(point, b.low, b.high), point)
}

// The view of a camera at `eye`, where `clip` takes the world to clip space with depth
// from 0 to 1.
@(require_results)
view_of :: proc(clip: matrix[4, 4]f32, eye: [3]f32, floor: f32, tolerance: f32 = 0) -> (v: View) {
	row :: proc(m: matrix[4, 4]f32, i: int) -> [4]f32 {
		return {m[i, 0], m[i, 1], m[i, 2], m[i, 3]}
	}
	x, y, z, w := row(clip, 0), row(clip, 1), row(clip, 2), row(clip, 3)
	v.planes = {w + x, w - x, w + y, w - y, z, w - z}
	v.floor = floor
	v.is_among_eyes = within(EYES, eye)
	v.eye = eye
	v.tolerance = tolerance
	return
}

// The same view from where a mesh that stands `by` away in the world has its origin.
@(require_results)
moved :: proc(v: View, by: [3]f32) -> View {
	v := v
	for &plane in v.planes {
		plane.w += linalg.dot(plane.xyz, by)
	}
	v.floor -= by.y
	v.eye -= by
	v.is_among_eyes = false
	return v
}

// Whether any of `b` might be in view. Can be wrong about what is near a corner of the
// view, but only by calling it visible.
@(require_results)
sees :: proc(v: View, b: Bounds) -> bool {
	if b.high.y < v.floor {
		return false
	}
	for plane in v.planes {
		far: [3]f32
		for &x, i in far {
			x = b.high[i] if plane[i] > 0 else b.low[i]
		}
		if linalg.dot(plane.xyz, far) + plane.w < 0 {
			return false
		}
	}
	return true
}

// Whether any of a mesh might be in view.
@(require_results)
sees_any :: proc(v: View, chunks: []Chunk) -> bool {
	at := 0
	_, _, ok := next_run(v, chunks, &at)
	return ok
}

// Go on from chunk `at` to the next run of indices in view, or of those that hide what is
// behind them. A run goes on over a few triangles that are out of view or turned away, which
// the GPU drops sooner than it starts another draw.
@(require_results)
next_run :: proc(v: View, chunks: []Chunk, at: ^int, only_hiding := false) -> (first, count: u32, ok: bool) {
	gap: u32 // Since the last chunk of the run.
	for ; at^ < len(chunks); at^ += 1 {
		c := chunks[at^]
		// Another level of detail would lie in the same place.
		is_level := !is_fine(v, c.coarser) && is_fine(v, c.own)
		if !is_level || only_hiding && !c.hides || c.turned_away && v.is_among_eyes || !sees(v, c) {
			if count == 0 {
				continue
			}
			gap += c.count
			if !is_level || gap > WORTH_ANOTHER_RUN {
				break
			}
			continue
		}
		if count == 0 {
			first = c.first
		}
		count = c.first + c.count - first
		gap = 0
	}
	return first, count, count > 0
}

// Keep a mesh in one chunk, and its triangles in order.
@(require_results)
whole :: proc(vertices: []$V, indices: []u32, margin: f32) -> []Chunk where intrinsics.type_has_field(V, "position") {
	b := NOWHERE
	for index in indices {
		b = include(b, vertices[index].position)
	}
	chunks := make([]Chunk, 1)
	chunks[0] = {bounds = {b.low - margin, b.high + margin}, count = u32(len(indices)), coarser = COARSEST}
	return chunks
}

// Sort the triangles of a mesh into chunks, whose bounds leave `margin` for the breeze.
// `can_turn_away` when only the fronts of its triangles are drawn and it stands still in
// the world.
@(require_results)
chop :: proc(vertices: []$V, indices: []u32, margin: f32, can_turn_away: bool) -> []Chunk where intrinsics.type_has_field(V, "position") {
	ROWS :: MOST_ROWS + 1 // The last is for what is turned away.
	Cell :: struct {
		column: Column,
		row:    int,
	}
	count := len(indices) / 3
	if count < WORTH_ROWS {
		return whole(vertices, indices, margin)
	}

	cells := make([]Cell, count)
	defer delete(cells)
	sizes, starts: [Column][ROWS]u32
	boxes: [Column][ROWS]Bounds
	for &column in boxes {
		column = NOWHERE
	}
	for &cell, i in cells {
		corners := [3][3]f32{vertices[indices[i * 3]].position, vertices[indices[i * 3 + 1]].position, vertices[indices[i * 3 + 2]].position}
		b := NOWHERE
		for corner in corners {
			b = include(b, corner)
		}
		if can_turn_away && turns_away(corners) {
			cell.row = MOST_ROWS
		} else {
			cell.row = clamp(MOST_ROWS / 2 - int(math.floor((b.low.z + b.high.z) / 2 / ROW_LENGTH)), 0, MOST_ROWS - 1)
		}
		if count >= WORTH_COLUMNS {
			cell.column = column_of((corners[0].x + corners[1].x + corners[2].x) / 3, b)
		}
		sizes[cell.column][cell.row] += 3
		box := &boxes[cell.column][cell.row]
		box^ = {linalg.min(box.low, b.low), linalg.max(box.high, b.high)}
	}

	chunks := make([dynamic]Chunk)
	total: u32
	for &column, c in sizes {
		for size, row in column {
			starts[c][row] = total
			if size > 0 {
				box := boxes[c][row]
				append(&chunks, Chunk{
					bounds      = {box.low - margin, box.high + margin},
					first       = total,
					count       = size,
					turned_away = row == MOST_ROWS,
					coarser     = COARSEST,
				})
			}
			total += size
		}
	}
	sorted := make([]u32, len(indices))
	defer delete(sorted)
	for cell, i in cells {
		at := &starts[cell.column][cell.row]
		copy(sorted[at^:], indices[i * 3:][:3])
		at^ += 3
	}
	copy(indices, sorted)
	return chunks[:]
}

@(private, require_results)
column_of :: proc(x: f32, b: Bounds) -> Column {
	switch {
	case b.high.z - b.low.z > LONG: return .Long
	case b.high.y < SUNKEN:         return .Left_Sunken if x < 0 else .Right_Sunken
	case x < -8.4:                  return .Left_City
	case x < -4.25:                 return .Left_Edge
	case x < 0:                     return .Left_Half
	case x < 4.25:                  return .Right_Half
	case x < 8.4:                   return .Right_Edge
	}
	return .Right_City
}

// Whether even the corner of `EYES` farthest along the triangle's normal is behind it.
@(private, require_results)
turns_away :: proc(corners: [3][3]f32) -> bool {
	a := linalg.array_cast(corners[0], f64)
	normal := linalg.cross(linalg.array_cast(corners[1], f64) - a, linalg.array_cast(corners[2], f64) - a)
	far: [3]f64
	for &x, i in far {
		x = f64(EYES.high[i] if normal[i] > 0 else EYES.low[i])
	}
	return linalg.dot(normal, far - a) < -1e-7
}

// Whether a triangle is worth drawing first, only for its depth. The rest are too small or
// too far from the platform to hide more than they cost.
@(private, require_results)
hides :: proc(corners: [3][3]f32) -> bool {
	LEAST_AREA :: .05 // Square meters.
	a := corners[0]
	return abs(a.x) <= 16 && abs(a.z) <= 80 && linalg.length(linalg.cross(corners[1] - a, corners[2] - a)) >= 2 * LEAST_AREA
}

// Add the triangles that hide what is behind them.
append_occluders :: proc(corners: ^[dynamic][3]f32, vertices: []$V, indices: []u32) where intrinsics.type_has_field(V, "position") {
	for i := 0; i < len(indices); i += 3 {
		a, b, c := vertices[indices[i]].position, vertices[indices[i + 1]].position, vertices[indices[i + 2]].position
		if hides({a, b, c}) {
			append(corners, a, b, c)
		}
	}
}
