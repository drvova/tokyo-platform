#+build !js
package vrm

import "core:math"
import "core:math/linalg"
import "core:testing"

@(private = "file")
allocate :: proc(m: ^Model, nodes: int) {
	context.allocator = context.temp_allocator
	m.parents = make([]int, nodes)
	m.ends = make([]int, nodes)
	m.locals = make([]Transform, nodes)
	m.worlds = make([]Matrix, nodes)
	m.springs.is_spring = make([]bool, nodes)
	m.base = 1
	// A chain of bones that hang from each other, 10 cm apart.
	for i in 0 ..< nodes {
		m.parents[i] = i - 1
		m.ends[i] = nodes
		m.locals[i] = {{0, -.1, 0}, 1, 1}
	}
}

@(test)
limits_hold_every_direction :: proc(t: ^testing.T) {
	limits := [?]Limit_Shape{Cone{.4}, Hinge{.4}, Spherical{.3, .4}, Cone{2.5}}
	furthest := [len(limits)]f64{.4, .4, .5, 2.5}
	rotation := linalg.quaternion_from_euler_angles_f64(.3, -.8, 1.2, .XYZ)
	for shape, i in limits {
		for step in 0 ..< 500 {
			// Evenly around the sphere.
			height := 1 - (f64(step) + .5) / 250
			angle := f64(step) * 2.399963
			across := math.sqrt(1 - height * height)
			direction := Vector{across * math.cos(angle), height, across * math.sin(angle)}
			held := limited({shape, rotation}, direction)
			testing.expect(t, abs(linalg.length(held) - 1) < 1e-9)
			from_rest := math.acos(clamp(linalg.dot(held, linalg.mul(rotation, Vector{0, 1, 0})), -1, 1))
			testing.expectf(t, from_rest < furthest[i] + 1e-6, "%v turned by %v", shape, from_rest)
			again := limited({shape, rotation}, held)
			testing.expect(t, linalg.length(again - held) < 1e-6)
		}
	}
}

@(test)
springs_settle_along_gravity :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)
	m: Model
	allocate(&m, 4)
	m.locals[0].rotation = linalg.quaternion_angle_axis_f64(1, {0, 0, 1})
	joints := [?]Spring_Joint{
		{node = 2, next = 3, center = NONE, drag = .4, gravity = {0, -2, 0}},
		{node = 1, next = 2, center = NONE, drag = .4, gravity = {0, -2, 0}},
	}
	m.springs.joints = joints[:]
	springs_init(&m)
	testing.expect_value(t, m.springs.joints[0].node, 1)
	springs_reset(&m)
	for _ in 0 ..< 600 {
		springs_update(&m, 1. / 60)
	}
	hanging := position_of(m.worlds[3]) - position_of(m.worlds[1])
	testing.expectf(t, linalg.length(hanging - {0, -.2, 0}) < 1e-3, "hangs along %v", hanging)
}

@(test)
colliders_keep_springs_out :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)
	m: Model
	allocate(&m, 3)
	// Right below the joint, but for a little to the side.
	colliders := [?]Collider{{node = 0, offset = {.005, -.2, 0}, shape = Ball{radius = .05}}}
	touches := [?]int{0}
	joints := [?]Spring_Joint{
		{node = 1, next = 2, center = NONE, drag = .4, gravity = {0, -2, 0}, hit_radius = .02, colliders = touches[:]},
	}
	m.springs.joints, m.springs.colliders = joints[:], colliders[:]
	springs_init(&m)
	springs_reset(&m)
	for _ in 0 ..< 120 {
		springs_update(&m, 1. / 60)
	}
	distance := linalg.length(position_of(m.worlds[2]) - transform_point(m.worlds[0], colliders[0].offset))
	// The bone keeps its length, so that the push falls a little short of the sum of the radii.
	testing.expectf(t, distance > .066, "%v from the middle of the collider", distance)
}

@(test)
constraints_follow_in_order :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)
	m: Model
	allocate(&m, 4)
	// The second depends on the first, which comes later.
	follow := [?]Constraint{{node = 3, source = 2, weight = 1}, {node = 2, source = 0, weight = 1}}
	m.constraints = follow[:]
	testing.expect(t, constraints_init(&m))
	turned := linalg.quaternion_angle_axis_f64(.7, {1, 0, 0})
	m.locals[0].rotation = turned
	update_worlds(&m)
	constraints_apply(&m)
	for node in 2 ..= 3 {
		testing.expect(t, abs(linalg.dot(m.locals[node].rotation, turned)) > 1 - 1e-9)
	}

	circle := [?]Constraint{{node = 3, source = 2, weight = 1}, {node = 2, source = 3, weight = 1}}
	m.constraints = circle[:]
	testing.expect(t, !constraints_init(&m))
}

@(test)
expressions_make_way_for_others :: proc(t: ^testing.T) {
	m: Model
	weights := [?][]f64{{0, 0, 0}}
	m.weights = weights[:]
	bind :: proc(e: ^Expression, bind: []Morph_Bind) {
		e.exists = true
		e.morphs = bind
	}
	bind(&m.expressions[.Aa], {{0, 0, 1}})
	bind(&m.expressions[.Happy], {{0, 1, .5}})
	bind(&m.expressions[.Oh], {{0, 2, 1}})
	m.expressions[.Happy].suppresses[.Mouth] = .Blend
	m.expressions[.Oh].is_binary = true
	expression_set(&m, .Aa, .8)
	expression_set(&m, .Happy, .25)
	expression_set(&m, .Oh, .4)
	expression_set(&m, .Sad, 1)
	expressions_apply(&m)
	testing.expect(t, abs(m.weights[0][0] - .6) < 1e-12)
	testing.expect(t, abs(m.weights[0][1] - .125) < 1e-12)
	testing.expect_value(t, m.weights[0][2], 0)

	// All or nothing: one that has to make way for another even a little is off.
	expression_set(&m, .Oh, .9)
	expressions_apply(&m)
	testing.expect_value(t, m.weights[0][2], 0)
	expression_set(&m, .Happy, 0)
	expressions_apply(&m)
	testing.expect_value(t, m.weights[0][2], 1)
}
