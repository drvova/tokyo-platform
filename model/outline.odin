package model

import "core:math"
import "core:math/linalg"
import "core:slice"

// A closed polygon, drawn like a path on a canvas.
@(private)
Outline :: [dynamic][2]f64

@(private)
line_to :: proc(outline: ^Outline, x, y: f64) {
	if len(outline) == 0 || outline[len(outline) - 1] != {x, y} {
		append(outline, [2]f64{x, y})
	}
}

// A quadratic curve bent towards the first point.
@(private)
curve_to :: proc(outline: ^Outline, bend_x, bend_y, x, y: f64) {
	STEPS :: 12
	from := outline[len(outline) - 1]
	for i in 1 ..= STEPS {
		t := f64(i) / STEPS
		k := 1 - t
		at := k * k * from + 2 * k * t * [2]f64{bend_x, bend_y} + t * t * [2]f64{x, y}
		line_to(outline, at.x, at.y)
	}
}

// Flat, facing +z.
@(private, require_results)
flat_geometry :: proc(outline: [][2]f64) -> ^Geometry {
	points := clockwise(outline)
	m := new_mold()
	for p in points {
		append(&m.positions, [3]f32{f32(p.x), f32(p.y), 0})
		append(&m.normals, [3]f32{0, 0, 1})
	}
	for corner in triangulate(points) {
		append(&m.indices, u32(corner))
	}
	return cast_mold(m)
}

// Cut out of a plate that reaches from 0 to `depth` in z. A `bevel` pushes the sides out
// by its first number and both faces by its second.
@(private, require_results)
extruded_geometry :: proc(outline: [][2]f64, depth: f64, bevel: [2]f64 = 0) -> ^Geometry {
	contour := clockwise(outline)
	count := len(contour)
	Layer :: struct {
		z, grow: f64,
	}
	layers := []Layer{{0, 0}, {depth, 0}}
	if bevel != 0 {
		layers = {{-bevel.y, 0}, {0, bevel.x}, {depth, bevel.x}, {depth + bevel.y, 0}}
	}
	at :: proc(contour: [][2]f64, layer: Layer, i: int) -> [3]f64 {
		p := contour[i]
		if layer.grow != 0 {
			p += layer.grow * miter(contour[(i + len(contour) - 1) % len(contour)], p, contour[(i + 1) % len(contour)])
		}
		return {p.x, p.y, layer.z}
	}
	m := new_mold()
	faces := triangulate(contour)
	bottom, top := layers[0], layers[len(layers) - 1]
	for i := 0; i < len(faces); i += 3 {
		for corner in ([3]int{faces[i + 2], faces[i + 1], faces[i]}) {
			vertex(&m, at(contour, bottom, corner))
		}
	}
	for corner in faces {
		vertex(&m, at(contour, top, corner))
	}
	#reverse for _, i in contour {
		before := (i + count - 1) % count
		for layer, l in layers[1:] {
			a, b := at(contour, layers[l], i), at(contour, layers[l], before)
			c, d := at(contour, layer, before), at(contour, layer, i)
			for corner in ([6][3]f64{a, b, d, b, c, d}) {
				vertex(&m, corner)
			}
		}
	}
	return cast_mold(m)
}

// How far the corner at `p` moves when both edges of a clockwise polygon move outwards
// by 1.
@(private, require_results)
miter :: proc(before, p, after: [2]f64) -> [2]f64 {
	incoming, outgoing := p - before, after - p
	turn := linalg.cross(incoming, outgoing)
	if abs(turn) <= math.F64_EPSILON {
		return linalg.normalize([2]f64{-incoming.y, incoming.x})
	}
	from := before + linalg.normalize([2]f64{-incoming.y, incoming.x})
	to := after + linalg.normalize([2]f64{-outgoing.y, outgoing.x})
	shift := from + incoming * (linalg.cross(to - from, outgoing) / turn) - p
	// Cut sharp corners short.
	reach := linalg.length2(shift)
	return shift if reach <= 2 else shift / math.sqrt(reach / 2)
}

@(private, require_results)
clockwise :: proc(outline: [][2]f64) -> [][2]f64 {
	points := slice.clone(outline)
	area: f64
	for p, i in points {
		area += linalg.cross(points[(i + len(points) - 1) % len(points)], p)
	}
	if area > 0 {
		slice.reverse(points)
	}
	return points
}
