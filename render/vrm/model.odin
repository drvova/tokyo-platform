/*
A VRM avatar in memory: its shape, its materials, and everything that moves it.
`reader` fills a `Model` from a file. Each frame the caller sets `pose`, `hips`, `look`
and the weights of the expressions, and `animate` does the rest: gaze, constraints,
swinging hair and clothes, and the face.
*/
package vrm

import "core:math/linalg"
import "core:mem"

Vector     :: [3]f64
Quaternion :: quaternion256
Matrix     :: matrix[4, 4]f64
Matrix3    :: matrix[3, 3]f64
// From the mesh at rest to the world, as it is drawn.
Joint      :: matrix[4, 4]f32

Transform :: struct {
	position: Vector,
	rotation: Quaternion,
	scale:    Vector,
}

NONE :: -1

Model :: struct {
	arena:       mem.Dynamic_Arena, // Holds everything below.
	faces_back:  bool, // VRM 0 looks along -Z in its file.
	// The nodes are in depth-first order: parents come first, and what hangs from node
	// `i` is `i + 1 ..< ends[i]`.
	parents:     []int, // `NONE` at the top.
	ends:        []int,
	locals:      []Transform,
	worlds:      []Matrix,
	scale:       f64,
	scene:       Matrix, // Turns, scales and lifts the avatar onto the ground.
	base:        Matrix, // The same, where the player stands.
	using human: Humanoid,
	look:        Look,
	expressions: [Preset]Expression,
	constraints: []Constraint, // Each after those it depends on.
	springs:     Springs,
	skins:       []Skin,
	joint_count: int,
	shapes:      []Shape,
	weights:     [][]f64, // Of the morphs, for each mesh in the scene.
	materials:   []Material,
	parts:       []Part, // In drawing order.
	pictures:    []Picture,
}

// Several shapes can hang from the same joints.
Skin :: struct {
	nodes: []int,
	binds: []Matrix, // From the mesh to each joint at rest.
	first: int, // Where its joints begin in `write_joints`.
}

Vertex :: struct {
	position, normal: [3]f32,
}

Skinning :: struct {
	uv:      [2]f32,
	joints:  [4]u16, // Among those of every skin.
	weights: [4]f32,
}

// What a morph adds to one vertex. The vertices it leaves alone are left out.
Offset :: struct {
	vertex:       u32,
	using change: Vertex,
}

Shape :: struct {
	vertices: []Vertex, // At rest.
	skinning: []Skinning,
	morphs:   [][]Offset,
	weights:  int, // Into the model's.
}

Part :: struct {
	shape, material: int,
	indices:         []u32,
}

// An image of the file, still encoded. It shares the file's memory.
Picture :: struct {
	data:            []byte,
	srgb, mipmapped: bool,
}

destroy :: proc(m: ^Model) {
	allocator := m.arena.block_allocator
	mem.dynamic_arena_destroy(&m.arena)
	free(m, allocator)
}

@(require_results)
turn :: proc "contextless" (pitch, yaw, roll: f64) -> Quaternion {
	return linalg.quaternion_from_euler_angles_f64(yaw, pitch, roll, .YXZ)
}

@(require_results)
transform_matrix :: proc "contextless" (t: Transform) -> Matrix {
	return linalg.matrix4_from_trs_f64(t.position, t.rotation, t.scale)
}

@(require_results)
position_of :: proc "contextless" (m: Matrix) -> Vector {
	return m[3].xyz
}

@(require_results)
transform_point :: proc "contextless" (m: Matrix, p: Vector) -> Vector {
	return (m * [4]f64{p.x, p.y, p.z, 1}).xyz
}

@(require_results)
transform_direction :: proc "contextless" (m: Matrix, v: Vector) -> Vector {
	return linalg.normalize0((m * [4]f64{v.x, v.y, v.z, 0}).xyz)
}

// Undo a matrix made of a position, a rotation and a scale.
@(require_results)
decompose :: proc "contextless" (m: Matrix) -> Transform {
	axes := Matrix3(m)
	scale := Vector{linalg.length(axes[0]), linalg.length(axes[1]), linalg.length(axes[2])}
	determinant := linalg.determinant(axes)
	if determinant == 0 {
		return {position_of(m), 1, 1}
	}
	if determinant < 0 {
		scale.x = -scale.x
	}
	for i in 0 ..< 3 {
		axes[i] /= scale[i]
	}
	return {position_of(m), linalg.quaternion_from_matrix3_f64(axes), scale}
}

@(require_results)
parent_world :: proc "contextless" (m: ^Model, node: int) -> Matrix {
	return m.base if m.parents[node] == NONE else m.worlds[m.parents[node]]
}

// Place every node.
update_worlds :: proc(m: ^Model) {
	for local, i in m.locals {
		m.worlds[i] = parent_world(m, i) * transform_matrix(local)
	}
}

// Scale the avatar to `height` meters at rest, with its soles `clearance` above the
// ground. Fails if it has no height.
@(require_results)
stand :: proc(m: ^Model, height, clearance: f64) -> bool {
	m.base = 1
	update_worlds(m)
	joints := make([]Matrix, m.joint_count, context.temp_allocator)
	for skin in m.skins {
		for node, i in skin.nodes {
			joints[skin.first + i] = m.worlds[node] * skin.binds[i]
		}
	}
	low, high := max(f64), min(f64)
	for shape in m.shapes {
		for vertex, i in shape.vertices {
			at := linalg.array_cast(vertex.position, f64)
			skinning := shape.skinning[i]
			y: f64
			for joint, j in skinning.joints {
				y += transform_point(joints[joint], at).y * f64(skinning.weights[j])
			}
			low, high = min(low, y), max(high, y)
		}
	}
	// Written so that a NaN fails as well.
	if !(high - low > 0 && high - low < max(f64)) {
		return false
	}
	m.scale = height / (high - low)
	m.scene = transform_matrix({
		position = {0, clearance - low * m.scale, 0},
		rotation = turn(0, linalg.PI if m.faces_back else 0, 0),
		scale    = m.scale,
	})
	return true
}

// Move the avatar to `player` over `dt` seconds. `cut` keeps the jump from swinging
// its hair.
animate :: proc(m: ^Model, player: Matrix, dt: f64, cut: bool) {
	m.base = player * m.scene
	look_apply(m)
	pose_apply(m)
	constraints_apply(m)
	if cut {
		springs_reset(m)
	}
	springs_update(m, dt)
	expressions_apply(m)
	for &material in m.materials {
		material.scroll += material.scroll_speed * dt
		material.turn += material.turn_speed * dt
	}
}

// Write one for each joint of every skin.
write_joints :: proc(m: ^Model, joints: []Joint) {
	assert(len(joints) == m.joint_count)
	for skin in m.skins {
		for node, i in skin.nodes {
			joints[skin.first + i] = Joint(m.worlds[node] * skin.binds[i])
		}
	}
}
