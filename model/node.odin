package model

import "core:math"
import "core:math/linalg"
import "core:slice"

// A part of the station, or a group of them. The builders assemble parts, 2126 takes
// some of them apart again, and `gather` flattens what is left into a few meshes.
//
// Coordinates are f64 because 2126 finds parts by the exact numbers they were built
// with.
Node :: struct {
	parent:          ^Node,
	children:        [dynamic]^Node,
	position, scale: [3]f64,
	angles:          [3]f64, // About each axis.
	yaws_first:      bool,   // Turns about Y, X and Z in this order, rather than X, Y and Z.
	aim:             quaternion256, // Replaces `angles` where it is not zero.
	hidden:          bool, // With everything under it.
	geometry:        ^Geometry, // Nil for a group.
	finish:          Finish,
	copies:          []matrix[4, 4]f32, // Draws the geometry once for each. Nil for once.
}

@(require_results)
new_node :: proc() -> ^Node {
	return new_clone(Node{scale = 1})
}

@(private, require_results)
new_mesh :: proc(geometry: ^Geometry, finish: Finish) -> ^Node {
	return new_clone(Node{scale = 1, geometry = geometry, finish = finish})
}

// Move `child` to the end of `parent`, keeping its position relative to it.
@(private)
add :: proc(parent, child: ^Node) {
	if child.parent != nil {
		i, _ := slice.linear_search(child.parent.children[:], child)
		ordered_remove(&child.parent.children, i)
	}
	child.parent = parent
	append(&parent.children, child)
}

@(private)
group :: proc(parent: ^Node, x, y, z: f64, yaw := 0.0) -> ^Node {
	g := new_node()
	g.position = {x, y, z}
	g.angles.y = yaw
	add(parent, g)
	return g
}

// The children there are now, for loops that move or add some.
@(private, require_results)
snapshot :: proc(node: ^Node) -> []^Node {
	return slice.clone(node.children[:])
}

// A copy without children, outside the scene.
@(private, require_results)
clone :: proc(node: ^Node) -> ^Node {
	copy := new_clone(node^)
	copy.parent = nil
	copy.children = nil
	return copy
}

@(private, require_results)
is_group :: proc(node: ^Node) -> bool {
	return node.geometry == nil
}

@(private, require_results)
is_shape :: proc(node: ^Node, kind: Shape) -> bool {
	return node.geometry != nil && node.geometry.shape == kind
}

@(private, require_results)
rotation :: proc(node: ^Node) -> quaternion256 {
	if node.aim != 0 {
		return node.aim
	}
	if node.angles == 0 {
		return 1
	}
	x := linalg.quaternion_angle_axis_f64(node.angles.x, {1, 0, 0})
	y := linalg.quaternion_angle_axis_f64(node.angles.y, {0, 1, 0})
	z := linalg.quaternion_angle_axis_f64(node.angles.z, {0, 0, 1})
	return y * x * z if node.yaws_first else x * y * z
}

// The turn from straight up to `direction`, which has length 1.
@(private, require_results)
upright_to :: proc(direction: [3]f64) -> quaternion256 {
	w := direction.y + 1
	if w < 1e-8 {
		return quaternion(x = 0, y = 0, z = 1, w = 0)
	}
	return linalg.normalize(quaternion(x = direction.z, y = 0, z = -direction.x, w = w))
}

@(private)
Placement :: struct {
	axes:   matrix[3, 3]f64, // Rotation and scale.
	origin: [3]f64,
}

@(private, require_results)
placement :: proc(node: ^Node) -> Placement {
	axes := linalg.matrix3_from_quaternion_f64(rotation(node))
	return {
		axes   = {
			axes[0, 0] * node.scale.x, axes[0, 1] * node.scale.y, axes[0, 2] * node.scale.z,
			axes[1, 0] * node.scale.x, axes[1, 1] * node.scale.y, axes[1, 2] * node.scale.z,
			axes[2, 0] * node.scale.x, axes[2, 1] * node.scale.y, axes[2, 2] * node.scale.z,
		},
		origin = node.position,
	}
}

@(private, require_results)
within :: proc(outer, inner: Placement) -> Placement {
	return {outer.axes * inner.axes, outer.axes * inner.origin + outer.origin}
}

@(private, require_results)
world_position :: proc(node: ^Node) -> [3]f64 {
	at := node.position
	for parent := node.parent; parent != nil; parent = parent.parent {
		p := placement(parent)
		at = p.axes * at + p.origin
	}
	return at
}

// The nearest integer, halves up. `math.round` takes negative halves down.
@(private, require_results)
nearest :: proc(x: f64) -> f64 {
	return math.floor(x + .5)
}
