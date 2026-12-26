package model

import "base:runtime"
import "core:math"
import "core:math/linalg"
import "core:slice"

// Triangles around the origin. Parts share them, so a change needs a new one.
Geometry :: struct {
	shape:     Shape,
	size:      [2]f64, // Of a plane.
	positions: [][3]f32,
	normals:   [][3]f32,
	uvs:       [][2]f32, // Nil for shapes that are only ever painted.
	colors:    [][3]f32, // Nil without.
	indices:   []u32,    // Nil for one triangle after the other.
}

// What 2126 can tell parts apart by.
Shape :: enum {
	Other,
	Box,
	Plane,
	Cylinder,
}

// Collects vertices for a geometry.
@(private)
Mold :: struct {
	positions, normals: [dynamic][3]f32,
	uvs:                [dynamic][2]f32,
	colors:             [dynamic][3]f32,
	indices:            [dynamic]u32,
}

// Grows outside of the scene's allocator, which may never reuse what an array outgrows.
@(private, require_results)
new_mold :: proc() -> Mold {
	allocator := runtime.default_allocator()
	return {
		positions = make([dynamic][3]f32, allocator),
		normals   = make([dynamic][3]f32, allocator),
		uvs       = make([dynamic][2]f32, allocator),
		colors    = make([dynamic][3]f32, allocator),
		indices   = make([dynamic]u32, allocator),
	}
}

@(private)
vertex :: proc(m: ^Mold, position: [3]f64) {
	append(&m.positions, narrow(position))
}

@(private)
smooth_vertex :: proc(m: ^Mold, position, normal: [3]f64, uv: [2]f64) {
	append(&m.positions, narrow(position))
	append(&m.normals, narrow(normal))
	append(&m.uvs, [2]f32{f32(uv.x), f32(uv.y)})
}

@(private)
triangle :: proc(m: ^Mold, a, b, c: int) {
	append(&m.indices, u32(a), u32(b), u32(c))
}

@(private, require_results)
narrow :: proc "contextless" (v: [3]f64) -> [3]f32 {
	return {f32(v.x), f32(v.y), f32(v.z)}
}

@(private, require_results)
widen :: proc "contextless" (v: [3]f32) -> [3]f64 {
	return {f64(v.x), f64(v.y), f64(v.z)}
}

// Uses up the mold. Without normals, neighbors that share a vertex share an average one.
@(private, require_results)
cast_mold :: proc(m: Mold, shape := Shape.Other, size: [2]f64 = 0) -> ^Geometry {
	settle :: proc(array: [dynamic]$T) -> []T {
		defer delete(array)
		return slice.clone(array[:]) if len(array) > 0 else nil
	}
	g := new_clone(Geometry{
		shape     = shape,
		size      = size,
		positions = settle(m.positions),
		normals   = settle(m.normals),
		uvs       = settle(m.uvs),
		colors    = settle(m.colors),
		indices   = settle(m.indices),
	})
	if g.normals == nil {
		g.normals = average_normals(g.positions, g.indices)
	}
	return g
}

// Larger triangles count for more.
@(private, require_results)
average_normals :: proc(positions: [][3]f32, indices: []u32) -> [][3]f32 {
	sums := make([][3]f64, len(positions), context.temp_allocator)
	count := len(indices) if indices != nil else len(positions)
	for i := 0; i < count; i += 3 {
		corners := [3]int{i, i + 1, i + 2}
		if indices != nil {
			corners = {int(indices[i]), int(indices[i + 1]), int(indices[i + 2])}
		}
		a, b, c := widen(positions[corners[0]]), widen(positions[corners[1]]), widen(positions[corners[2]])
		face := linalg.cross(c - b, a - b)
		for corner in corners {
			sums[corner] += face
		}
	}
	normals := make([][3]f32, len(positions))
	for sum, i in sums {
		normals[i] = narrow(linalg.normalize0(sum))
	}
	return normals
}

@(private, require_results)
box_geometry :: proc() -> ^Geometry {
	m := new_mold()
	for side in 0 ..< 6 {
		mold_box_side(&m, side, 1)
	}
	return cast_mold(m, .Box)
}

// One side of a unit cube, in the order +x, -x, +y, -y, +z, -z, cut into `cells` by
// `cells`.
@(private)
mold_box_side :: proc(m: ^Mold, side, cells: int) {
	Side :: struct {
		u, v, w:          int, // Axes.
		u_sign, v_sign: f64,
	}
	SIDES := [6]Side{{2, 1, 0, -1, -1}, {2, 1, 0, 1, -1}, {0, 2, 1, 1, 1}, {0, 2, 1, 1, -1}, {0, 1, 2, 1, -1}, {0, 1, 2, -1, -1}}
	s := SIDES[side]
	outwards := f64(1 if side % 2 == 0 else -1)
	base := len(m.positions)
	step := 1 / f64(cells)
	for row in 0 ..= cells {
		for column in 0 ..= cells {
			position, normal: [3]f64
			position[s.u] = (f64(column) * step - .5) * s.u_sign
			position[s.v] = (f64(row) * step - .5) * s.v_sign
			position[s.w] = outwards / 2
			normal[s.w] = outwards
			smooth_vertex(m, position, normal, {f64(column) * step, 1 - f64(row) * step})
		}
	}
	mold_grid(m, base, cells, cells)
}

// Join vertices from `base` on, in rows of `columns` + 1.
@(private)
mold_grid :: proc(m: ^Mold, base, columns, rows: int) {
	for row in 0 ..< rows {
		for column in 0 ..< columns {
			a := base + column + (columns + 1) * row
			b := a + columns + 1
			triangle(m, a, b, a + 1)
			triangle(m, b, b + 1, a + 1)
		}
	}
}

// A box with its edges rounded off in one step.
@(private, require_results)
slab_geometry :: proc(size: [3]f64, radius: f64) -> ^Geometry {
	CELLS :: 3
	cube, m := new_mold(), new_mold()
	for side in 0 ..< 6 {
		mold_box_side(&cube, side, CELLS)
	}
	rounding := min(size.x / 2, size.y / 2, size.z / 2, radius)
	core := size / 2 - rounding
	for index in cube.indices {
		at := widen(cube.positions[index])
		signs := [3]f64{math.sign(at.x), math.sign(at.y), math.sign(at.z)}
		// The middle cells stay flat, and the outer ones bend around the edges.
		normal := linalg.normalize(at - signs * (.5 / CELLS))
		append(&m.positions, narrow(core * signs + normal * rounding))
		append(&m.normals, narrow(normal))
	}
	return cast_mold(m)
}

@(private, require_results)
plane_geometry :: proc(width, height: f64, columns := 1, rows := 1) -> ^Geometry {
	m := new_mold()
	for row in 0 ..= rows {
		for column in 0 ..= columns {
			u, v := f64(column) / f64(columns), f64(row) / f64(rows)
			position := [3]f64{
				f64(column) * (width / f64(columns)) - width / 2,
				height / 2 - f64(row) * (height / f64(rows)),
				0,
			}
			smooth_vertex(&m, position, {0, 0, 1}, {u, 1 - v})
		}
	}
	mold_grid(&m, 0, columns, rows)
	return cast_mold(m, .Plane, {width, height})
}

// Around the Y axis from `start` on. An `open` one has no caps.
@(private, require_results)
cylinder_geometry :: proc(top, bottom, height: f64, sides: int, open := false, start := 0.0) -> ^Geometry {
	m := new_mold()
	slope := (bottom - top) / height
	for row in 0 ..= 1 {
		radius := top if row == 0 else bottom
		for i in 0 ..= sides {
			u := f64(i) / f64(sides)
			sin, cos := math.sincos(u * 2 * math.PI + start)
			position := [3]f64{radius * sin, height / 2 - f64(row) * height, radius * cos}
			smooth_vertex(&m, position, linalg.normalize([3]f64{sin, slope, cos}), {u, 1 - f64(row)})
		}
	}
	mold_grid(&m, 0, sides, 1)
	if !open {
		mold_cap(&m, top, height / 2, sides)
		mold_cap(&m, bottom, -height / 2, sides)
	}
	return cast_mold(m, .Cylinder)
}

@(private)
mold_cap :: proc(m: ^Mold, radius, y: f64, sides: int) {
	base := len(m.positions)
	up := math.sign(y)
	for _ in 0 ..< sides {
		smooth_vertex(m, {0, y, 0}, {0, up, 0}, .5)
	}
	for i in 0 ..= sides {
		sin, cos := math.sincos(f64(i) / f64(sides) * 2 * math.PI)
		smooth_vertex(m, {radius * sin, y, radius * cos}, {0, up, 0}, {cos * .5 + .5, sin * .5 * up + .5})
	}
	for i in 0 ..< sides {
		rim := base + sides + i
		if up > 0 {
			triangle(m, rim, rim + 1, base + i)
		} else {
			triangle(m, rim + 1, rim, base + i)
		}
	}
}

@(private, require_results)
sphere_geometry :: proc() -> ^Geometry {
	COLUMNS, ROWS :: 12, 8
	m := new_mold()
	for row in 0 ..= ROWS {
		v := f64(row) / ROWS
		sin_v, cos_v := math.sincos(v * math.PI)
		for column in 0 ..= COLUMNS {
			u := f64(column) / COLUMNS
			sin_u, cos_u := math.sincos(u * 2 * math.PI)
			position := [3]f64{-cos_u * sin_v, cos_v, sin_u * sin_v}
			smooth_vertex(&m, position, linalg.normalize(position), {u, 1 - v})
		}
	}
	for row in 0 ..< ROWS {
		for column in 0 ..< COLUMNS {
			b := row * (COLUMNS + 1) + column
			c := b + COLUMNS + 1
			if row > 0 {
				triangle(&m, b + 1, b, c + 1)
			}
			if row < ROWS - 1 {
				triangle(&m, b, c, c + 1)
			}
		}
	}
	return cast_mold(m)
}

// Around the Z axis for `arc` radians.
@(private, require_results)
torus_geometry :: proc(radius, tube: f64, sides, segments: int, arc: f64) -> ^Geometry {
	m := new_mold()
	for j in 0 ..= sides {
		sin_v, cos_v := math.sincos(f64(j) / f64(sides) * 2 * math.PI)
		for i in 0 ..= segments {
			sin_u, cos_u := math.sincos(f64(i) / f64(segments) * arc)
			normal := [3]f64{cos_v * cos_u, cos_v * sin_u, sin_v}
			append(&m.positions, narrow([3]f64{radius * cos_u, radius * sin_u, 0} + normal * tube))
			append(&m.normals, narrow(normal))
		}
	}
	for j in 1 ..= sides {
		for i in 1 ..= segments {
			d := (segments + 1) * j + i
			c := d - segments - 1
			triangle(&m, d - 1, c - 1, d)
			triangle(&m, c - 1, c, d)
		}
	}
	return cast_mold(m)
}

// The corners of an octahedron of radius 1, three for each face.
@(private, require_results)
octahedron_corners :: proc() -> [24][3]f64 {
	CORNERS := [6][3]f64{{1, 0, 0}, {-1, 0, 0}, {0, 1, 0}, {0, -1, 0}, {0, 0, 1}, {0, 0, -1}}
	FACES := [24]int{
		0, 2, 4, 0, 4, 3, 0, 3, 5, 0, 5, 2,
		1, 2, 5, 1, 5, 3, 1, 3, 4, 1, 4, 2,
	}
	corners: [24][3]f64
	for &corner, i in corners {
		// The order in which faces are cut into triangles.
		corner = CORNERS[FACES[i / 3 * 3 + (i + 1) % 3]]
	}
	return corners
}

// The corners of a dodecahedron of radius 1, three for each of its triangles.
@(private, require_results)
dodecahedron_corners :: proc() -> [108][3]f32 {
	T :: 1.618033988749895
	R :: 1 / T
	CORNERS := [20][3]f64{
		{-1, -1, -1}, {-1, -1, 1}, {-1, 1, -1}, {-1, 1, 1}, {1, -1, -1}, {1, -1, 1}, {1, 1, -1}, {1, 1, 1},
		{0, -R, -T}, {0, -R, T}, {0, R, -T}, {0, R, T},
		{-R, -T, 0}, {-R, T, 0}, {R, -T, 0}, {R, T, 0},
		{-T, 0, -R}, {T, 0, -R}, {-T, 0, R}, {T, 0, R},
	}
	FACES := [108]int{
		3, 11, 7, 3, 7, 15, 3, 15, 13, 7, 19, 17, 7, 17, 6, 7, 6, 15,
		17, 4, 8, 17, 8, 10, 17, 10, 6, 8, 0, 16, 8, 16, 2, 8, 2, 10,
		0, 12, 1, 0, 1, 18, 0, 18, 16, 6, 10, 2, 6, 2, 13, 6, 13, 15,
		2, 16, 18, 2, 18, 3, 2, 3, 13, 18, 1, 9, 18, 9, 11, 18, 11, 3,
		4, 14, 12, 4, 12, 0, 4, 0, 8, 11, 9, 5, 11, 5, 19, 11, 19, 7,
		19, 5, 14, 19, 14, 4, 19, 4, 17, 1, 12, 14, 1, 14, 5, 1, 5, 9,
	}
	corners: [108][3]f32
	for &corner, i in corners {
		corner = narrow(linalg.normalize(CORNERS[FACES[i / 3 * 3 + (i + 1) % 3]]))
	}
	return corners
}
