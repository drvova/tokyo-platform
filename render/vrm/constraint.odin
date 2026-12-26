package vrm

import "core:math/linalg"

// Makes a node follow another.
Constraint :: struct {
	node, source:            int,
	weight:                  f64,
	kind:                    Constraint_Kind,
	axis:                    Vector, // Of the node, for `Roll` and `Aim`.
	rest, source_rest:       Quaternion,
}

Constraint_Kind :: enum {
	Rotation, // Turns along with it.
	Roll, // Only around `axis`.
	Aim, // Points `axis` at it.
}

// Take the nodes as they are for the pose at rest, and sort the constraints. Fails if
// some depend on each other.
@(require_results)
constraints_init :: proc(m: ^Model) -> bool {
	unsorted := make([]Constraint, len(m.constraints), context.temp_allocator)
	copy(unsorted, m.constraints)
	for &c in unsorted {
		c.rest = m.locals[c.node].rotation
		c.source_rest = m.locals[c.source].rotation
	}

	State :: enum {
		Waiting,
		Visiting,
		Done,
	}
	Sort :: struct {
		m:        ^Model,
		unsorted: []Constraint,
		states:   []State,
		count:    int,
	}
	visit :: proc(s: ^Sort, i: int) -> bool {
		switch s.states[i] {
		case .Done:     return true
		case .Visiting: return false
		case .Waiting:
		}
		s.states[i] = .Visiting
		c := s.unsorted[i]
		visit_above(s, c.source) or_return
		if c.kind == .Aim {
			visit_above(s, s.m.parents[c.node]) or_return
		}
		s.m.constraints[s.count] = c
		s.count += 1
		s.states[i] = .Done
		return true
	}
	// Those that move `node`, through any node above it.
	visit_above :: proc(s: ^Sort, node: int) -> bool {
		for above := node; above != NONE; above = s.m.parents[above] {
			for c, i in s.unsorted {
				if c.node == above {
					visit(s, i) or_return
				}
			}
		}
		return true
	}
	sort := Sort{m = m, unsorted = unsorted, states = make([]State, len(unsorted), context.temp_allocator)}
	for i in 0 ..< len(unsorted) {
		visit(&sort, i) or_return
	}
	return true
}

@(private)
constraints_apply :: proc(m: ^Model) {
	for c in m.constraints {
		target: Quaternion
		source := m.locals[c.source].rotation
		switch c.kind {
		case .Rotation:
			target = c.rest * conj(c.source_rest) * source
		case .Roll:
			change := conj(c.rest) * source * conj(c.source_rest) * c.rest
			target = c.rest * linalg.quaternion_between_two_vector3_f64(linalg.mul(change, c.axis), c.axis) * change
		case .Aim:
			above := m.base if m.parents[c.node] == NONE else chain_world(m, m.parents[c.node])
			rotation := decompose(above).rotation
			from := linalg.mul(rotation * c.rest, c.axis)
			to := position_of(chain_world(m, c.source)) - transform_point(above, m.locals[c.node].position)
			if linalg.length2(to) == 0 {
				continue
			}
			target = conj(rotation) * linalg.quaternion_between_two_vector3_f64(from, to) * rotation * c.rest
		}
		m.locals[c.node].rotation = linalg.quaternion_slerp_f64(c.rest, target, c.weight)
	}
}

// Where a node is now, before `worlds` is up to date.
@(private, require_results)
chain_world :: proc(m: ^Model, node: int) -> Matrix {
	world := transform_matrix(m.locals[node])
	for above := m.parents[node]; above != NONE; above = m.parents[above] {
		world = transform_matrix(m.locals[above]) * world
	}
	return m.base * world
}
