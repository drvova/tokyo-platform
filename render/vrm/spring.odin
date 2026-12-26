package vrm

import "core:math"
import "core:math/linalg"

// Hair, skirts and the like, which swing after the bones they hang from.
Springs :: struct {
	joints:     []Spring_Joint, // Each after those it hangs from or can bump into.
	colliders:  []Collider,
	is_spring:  []bool, // By node.
}

// Swings `node` so that it points at a tail, which is where the next joint begins.
// Lengths are in meters whatever the scale of the avatar.
Spring_Joint :: struct {
	node, next:     int, // `next` can be `NONE`.
	center:         int, // The tail moves along with this node, or is left behind by `NONE`.
	hit_radius:     f64,
	stiffness:      f64,
	drag:           f64,
	gravity:        Vector,
	colliders:      []int,
	limit:          Limit,
	rest:           Transform,
	rest_tail:      Vector, // From the node, in its own axes.
	axis:           Vector,
	tail, previous: Vector, // Relative to `center`.
}

Collider :: struct {
	node:   int,
	offset: Vector,
	shape:  Collider_Shape,
}

Collider_Shape :: union {
	Ball,
	Capsule,
	Plane,
}

Ball :: struct {
	radius: f64,
	inside: bool, // Whether it keeps the tail in rather than out.
}

Capsule :: struct {
	using ball: Ball,
	length:     Vector, // To the center of the other end.
}

Plane :: struct {
	normal: Vector,
}

// How far a joint can turn from rest. The bone points along Y in the limit's own space.
Limit :: struct {
	shape:    Limit_Shape, // Nil without one.
	rotation: Quaternion,
}

Limit_Shape :: union {
	Cone,
	Hinge,
	Spherical,
}

Cone      :: struct {angle: f64}
Hinge     :: struct {angle: f64}
Spherical :: struct {pitch, yaw: f64}

// How long a bone at the end of a VRM 0 chain is.
@(private)
LOOSE_END :: .07

// Take the nodes as they are for the pose at rest, and sort the joints.
springs_init :: proc(m: ^Model) {
	s := &m.springs
	unsorted := make([]Spring_Joint, len(s.joints), context.temp_allocator)
	copy(unsorted, s.joints)
	by_node := make([][dynamic]int, len(m.locals), context.temp_allocator)
	for &joint, i in unsorted {
		joint.rest = m.locals[joint.node]
		joint.rest_tail = linalg.normalize0(joint.rest.position) * LOOSE_END if joint.next == NONE else m.locals[joint.next].position
		joint.axis = linalg.normalize0(joint.rest_tail)
		s.is_spring[joint.node] = true
		if by_node[joint.node] == nil {
			by_node[joint.node] = make([dynamic]int, context.temp_allocator)
		}
		append(&by_node[joint.node], i)
	}

	Sort :: struct {
		m:        ^Model,
		unsorted: []Spring_Joint,
		by_node:  [][dynamic]int,
		visited:  []bool,
		count:    int,
	}
	visit :: proc(s: ^Sort, i: int) {
		// A file can have chains that bump into each other. One of them goes first.
		if s.visited[i] {
			return
		}
		s.visited[i] = true
		joint := s.unsorted[i]
		visit_above(s, s.m.parents[joint.node])
		for collider in joint.colliders {
			visit_above(s, s.m.springs.colliders[collider].node)
		}
		s.m.springs.joints[s.count] = joint
		s.count += 1
	}
	visit_above :: proc(s: ^Sort, node: int) {
		if node == NONE {
			return
		}
		visit_above(s, s.m.parents[node])
		for i in s.by_node[node] {
			visit(s, i)
		}
	}
	sort := Sort{m = m, unsorted = unsorted, by_node = by_node, visited = make([]bool, len(unsorted), context.temp_allocator)}
	for i in 0 ..< len(unsorted) {
		visit(&sort, i)
	}
}

@(private)
springs_reset :: proc(m: ^Model) {
	for joint in m.springs.joints {
		m.locals[joint.node].rotation = joint.rest.rotation
	}
	update_worlds(m)
	for &joint in m.springs.joints {
		tail := transform_point(m.worlds[joint.node], joint.rest_tail)
		joint.tail = tail if joint.center == NONE else transform_point(linalg.matrix4_inverse(m.worlds[joint.center]), tail)
		joint.previous = joint.tail
	}
}

// Place every node, and swing the springs on the way.
@(private)
springs_update :: proc(m: ^Model, dt: f64) {
	update_worlds_around_springs(m, 0, len(m.locals))
	for &joint in m.springs.joints {
		m.worlds[joint.node] = parent_world(m, joint.node) * transform_matrix(m.locals[joint.node])
		if dt > 0 {
			joint_update(m, &joint, dt)
		}
		update_worlds_around_springs(m, joint.node + 1, m.ends[joint.node])
	}
}

// Place the nodes in a range but for the springs and what hangs from them.
@(private)
update_worlds_around_springs :: proc(m: ^Model, first, end: int) {
	for i := first; i < end; {
		if m.springs.is_spring[i] {
			i = m.ends[i]
			continue
		}
		m.worlds[i] = parent_world(m, i) * transform_matrix(m.locals[i])
		i += 1
	}
}

@(private)
joint_update :: proc(m: ^Model, joint: ^Spring_Joint, dt: f64) {
	world := m.worlds[joint.node]
	head := position_of(world)
	// The next joint is still where it was in the last frame. That stretches the bone as
	// the avatar moves, which three-vrm does as well.
	next := transform_point(world, joint.rest_tail) if joint.next == NONE else position_of(m.worlds[joint.next])
	length := linalg.length(head - next)
	above := parent_world(m, joint.node)
	at_rest := above * transform_matrix(joint.rest)

	limit := joint.limit
	if limit.shape != nil {
		limit.rotation = linalg.normalize(
			decompose(above).rotation * joint.rest.rotation *
			linalg.quaternion_between_two_vector3_f64({0, 1, 0}, joint.axis) * limit.rotation,
		)
	}
	reach :: proc(head, tail: Vector, length: f64, limit: Limit) -> Vector {
		return head + limited(limit, linalg.normalize0(tail - head)) * length
	}

	tail := joint.tail + (joint.tail - joint.previous) * (1 - joint.drag)
	if joint.center != NONE {
		tail = transform_point(m.worlds[joint.center], tail)
	}
	tail += transform_direction(at_rest, joint.axis) * joint.stiffness * dt + joint.gravity * dt
	tail = reach(head, tail, length, limit)
	for i in joint.colliders {
		collider := m.springs.colliders[i]
		push, depth := collide(collider, m.worlds[collider.node], tail, joint.hit_radius)
		if depth > 0 {
			tail = reach(head, tail + push * depth, length, limit)
		}
	}

	joint.previous = joint.tail
	joint.tail = tail if joint.center == NONE else transform_point(linalg.matrix4_inverse(m.worlds[joint.center]), tail)
	to := linalg.normalize0(transform_point(linalg.matrix4_inverse(at_rest), tail))
	local := &m.locals[joint.node]
	local.rotation = joint.rest.rotation * linalg.quaternion_between_two_vector3_f64(joint.axis, to)
	m.worlds[joint.node] = above * transform_matrix(local^)
}

// How deep a ball of `radius` at `at` is in a collider, and the way out.
@(private, require_results)
collide :: proc(collider: Collider, world: Matrix, at: Vector, radius: f64) -> (push: Vector, depth: f64) {
	from_ball :: proc(ball: Ball, offset: Vector, radius: f64) -> (push: Vector, depth: f64) {
		distance := linalg.length(offset)
		push = linalg.normalize0(offset)
		if ball.inside {
			return -push, distance + radius - ball.radius
		}
		return push, radius + ball.radius - distance
	}

	offset := at - transform_point(world, collider.offset)
	switch shape in collider.shape {
	case Ball:
		return from_ball(shape, offset, radius)
	case Capsule:
		axis := (world * [4]f64{shape.length.x, shape.length.y, shape.length.z, 0}).xyz
		along := linalg.dot(axis, offset)
		// Also false for a capsule without a length.
		if along > 0 {
			offset -= axis * min(along / linalg.length2(axis), 1)
		}
		return from_ball(shape, offset, radius)
	case Plane:
		normal := linalg.normalize0(linalg.matrix3_inverse_transpose_f64(Matrix3(world)) * shape.normal)
		return normal, radius - linalg.dot(offset, normal)
	}
	return
}

// The closest direction to `direction` that is within the limit.
@(private, require_results)
limited :: proc(limit: Limit, direction: Vector) -> Vector {
	if limit.shape == nil {
		return direction
	}
	EPSILON :: 1.4901161193847656e-8 // The square root of f64's.
	d := linalg.mul(conj(limit.rotation), direction)
	switch shape in limit.shape {
	case Cone:
		low := math.cos(shape.angle)
		if d.y < low {
			around := [2]f64{0, 1}
			if across := 1 - d.y * d.y; across >= EPSILON {
				around = d.xz / math.sqrt(across)
			}
			around *= math.sqrt(1 - low * low)
			d = {around.x, low, around.y}
		}
	case Hinge:
		if d.y * d.y + d.z * d.z < EPSILON {
			d = {0, 1, 0}
		} else {
			d.x = 0
			d = linalg.normalize(d)
			if low := math.cos(shape.angle); d.y < low {
				d.y = low
				d.z = math.copy_sign(math.sqrt(1 - low * low), d.z)
			}
		}
	case Spherical:
		pitch: f64
		if d.y < -1 + EPSILON {
			pitch = math.PI
		} else if abs(d.x) <= 1 - EPSILON {
			pitch = math.atan2(d.z, d.y)
		}
		pitch = clamp(pitch, -shape.pitch, shape.pitch)
		yaw := clamp(math.asin(clamp(d.x, -1, 1)), -shape.yaw, shape.yaw)
		d = {math.sin(yaw), math.cos(yaw) * math.cos(pitch), math.cos(yaw) * math.sin(pitch)}
	}
	return linalg.mul(limit.rotation, d)
}
