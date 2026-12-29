package model

import "core:math"
import "core:math/linalg"

// The shapes that most parts share, made on first use.
@(private)
shapes: struct {
	box, ball: ^Geometry,
	rods:      map[int]^Geometry, // By their number of sides.
	slabs:     map[Slab]^Geometry,
}

@(private="file")
Slab :: struct {
	size:   [3]f64,
	radius: f64,
}

// A solid that the player walks around.
Obstacle :: struct {
	x, z:                 f64,
	half_width, half_depth: f64,
	height:               f64,
	base:                 f64, // What it stands on, above the platform.
}

obstacles: [dynamic]Obstacle

@(private)
block :: proc(x, z, width, depth: f64, height := 4.0, base := 0.0) {
	append(&obstacles, Obstacle{x, z, width / 2, depth / 2, height, base})
}

// Something bright enough to light what is around it, from one end to the other. Only the
// concourse has these. The sun and the sky light the rest.
Lamp :: struct {
	from, to: [3]f64,
	color:    [3]f64, // Of a white surface a meter away that faces it.
	reach:    f64, // Nothing farther away is lit.
	is_day:   bool, // Daylight from outside, which still shines in 2126.
}

lamps: [dynamic]Lamp

// A mirror that shows the room it is in, facing along X towards `side`.
Looking_Glass :: struct {
	middle: [3]f64,
	size:   [2]f64, // Along the platform, and up.
	side:   f64,
}

looking_glasses: [dynamic]Looking_Glass

// How far to either side of the middle the doorways to the toilets start and end. Nobody sees into
// those from the concourse but through these.
TOILET_DOORWAY :: [2]f64{1.3, 2.3}

// `from` and `to` are relative to `parent`, which stands in the scene itself.
@(private)
shine :: proc(parent: ^Node, from, to, color: [3]f64, reach: f64, is_day := false) {
	append(&lamps, Lamp{parent.position + from, parent.position + to, color, reach, is_day})
}

// Add a shape at a position, turned by some angles.
@(private)
put :: proc(parent: ^Node, geometry: ^Geometry, finish: Finish, position: [3]f64, angles: [3]f64 = 0) -> ^Node {
	part := new_mesh(geometry, finish)
	part.position = position
	part.angles = angles
	add(parent, part)
	return part
}

@(private)
box :: proc(parent: ^Node, finish: Finish, x, y, z, width, height, depth: f64, pitch := 0.0, yaw := 0.0, roll := 0.0) -> ^Node {
	if shapes.box == nil {
		shapes.box = box_geometry()
	}
	part := put(parent, shapes.box, finish, {x, y, z}, {pitch, yaw, roll})
	part.scale = {width, height, depth}
	return part
}

// A box with rounded edges.
@(private)
slab :: proc(parent: ^Node, finish: Finish, x, y, z, width, height, depth, radius: f64, pitch := 0.0, yaw := 0.0, roll := 0.0) -> ^Node {
	key := Slab{{width, height, depth}, radius}
	if key not_in shapes.slabs {
		shapes.slabs[key] = slab_geometry(key.size, radius)
	}
	return put(parent, shapes.slabs[key], finish, {x, y, z}, {pitch, yaw, roll})
}

// A bar from one point to another.
@(private)
rod :: proc(parent: ^Node, finish: Finish, x1, y1, z1, x2, y2, z2, radius: f64, sides := 8) -> ^Node {
	if sides not_in shapes.rods {
		shapes.rods[sides] = cylinder_geometry(1, 1, 1, sides)
	}
	from, to := [3]f64{x1, y1, z1}, [3]f64{x2, y2, z2}
	length := linalg.length(to - from)
	part := put(parent, shapes.rods[sides], finish, (from + to) / 2)
	part.scale = {radius, length, radius}
	part.aim = upright_to((to - from) / length)
	return part
}

@(private)
ball :: proc(parent: ^Node, finish: Finish, x, y, z, radius_x, radius_y, radius_z: f64) -> ^Node {
	if shapes.ball == nil {
		shapes.ball = sphere_geometry()
	}
	part := put(parent, shapes.ball, finish, {x, y, z})
	part.scale = {radius_x, radius_y, radius_z}
	return part
}

// A flat picture facing +z before it turns.
@(private)
sheet :: proc(parent: ^Node, finish: Finish, x, y, z, width, height: f64, yaw := 0.0, pitch := 0.0, roll := 0.0) -> ^Node {
	part := put(parent, plane_geometry(width, height), finish, {x, y, z}, {pitch, yaw, roll})
	part.yaws_first = true
	return part
}

// Like `sheet`, with one `cell` of a picture that holds several in a grid.
@(private)
face :: proc(parent: ^Node, material: ^Material, x, y, z, width, height: f64, cell: int, columns := 3, rows := 7) -> ^Node {
	part := sheet(parent, material, x, y, z, width, height)
	for &uv in part.geometry.uvs {
		u := (f64(cell % columns) + .003 + f64(uv.x) * .994) / f64(columns)
		v := (f64(rows - 1 - cell / columns) + .006 + f64(uv.y) * .988) / f64(rows)
		uv = {f32(u), f32(v)}
	}
	return part
}

// Ground whose texture repeats every `period` meters, so that separate sections share
// one continuous surface.
@(private)
paving :: proc(parent: ^Node, material: ^Material, x, z, width, depth, period: f64, height := 0.0) -> ^Node {
	part := put(parent, plane_geometry(width, depth), material, {x, height, z}, {-math.PI / 2, 0, 0})
	for &uv in part.geometry.uvs {
		uv = {f32((x + (f64(uv.x) - .5) * width) / period), f32((-z + (f64(uv.y) - .5) * depth) / period)}
	}
	return part
}

@(private)
tube :: proc(parent: ^Node, finish: Finish, points: [][3]f64, segments: int, radius: f64, sides: int) -> ^Node {
	return put(parent, tube_geometry(points, segments, radius, sides), finish, 0)
}
