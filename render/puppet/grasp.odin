package puppet

import "core:math"
import "core:math/linalg"
import "core:slice"

import "../vrm"

// How a hand closes around something round that stands along the thumb's side of it, so that
// the skin of this very avatar touches it and nowhere goes in.
@(private)
Grasp :: struct {
	depth:  f64, // From the wrist to the axis of the thing, out of the palm.
	joints: [HAND_BONES]vrm.Quaternion,
}

// What the skin may give way, in meters.
@(private)
SOFTNESS :: .001

@(private="file")
Flesh :: struct {
	at:      vrm.Vector, // At rest.
	part:    int, // The joint that moves it the most.
	joints:  [4]int, // 0 for the hand, or 1 more than among `HAND_BONES`.
	weights: [4]f64,
}

@(private="file")
Flesh_Joints :: [HAND_BONES + 1]vrm.Matrix // From rest.

// For an avatar that is at rest. `radius` is that of the thing.
@(private, require_results)
grasp_of :: proc(p: ^Puppet, m: ^vrm.Model, side: vrm.Side, radius: f64) -> (g: Grasp) {
	size := arm_size(m, side)
	softness := SOFTNESS / m.scale
	flesh := flesh_of(m, side)
	wrist := vrm.position_of(vrm.bone_world(m, vrm.sided(.Left_Hand, side), 1))
	out := -p.front if side == .Right else p.front
	axis := wrist.xy + {out * REACH_OF_PALM * size, 0}

	g.depth = radius
	for f in flesh {
		is_thumb := f.part >= 1 && f.part <= 3
		if beside := f.at.x - axis.x; !is_thumb && abs(beside) < radius {
			g.depth = max(g.depth, wrist.y - f.at.y + math.sqrt(radius * radius - beside * beside))
		}
	}
	axis.y -= g.depth

	g.joints = 1
	Digit :: struct {
		// How far a joint can bend back and forth.
		least, most: [3]f64,
		// Turned towards the palm before it bends, against the fingers.
		opposed:     f64,
	}
	digits: [5]Digit = Digit{{-.25, 0, 0}, {1.2, 1.5, 1}, 0}
	digits[0] = {{-.9, -.2, 0}, {.6, .7, .9}, 1.05}
	for digit, d in digits {
		sign := out if d == 0 else -out
		bends := digit.least
		bend_digit(&g, d, bends, sign, p.front * digit.opposed)
		if d == 0 {
			// The thing leans on the root of the thumb rather than on the palm.
			for _ in 0 ..< 20 {
				inside := digit_depth(m, side, &g, flesh, d, axis, radius) - softness
				if inside <= 0 {
					break
				}
				g.depth += inside
				axis.y -= inside
			}
		}
		for i in 0 ..< 3 {
			STEP :: .02
			for bends[i] < digit.most[i] {
				before := g
				bends[i] += STEP
				bend_digit(&g, d, bends, sign, p.front * digit.opposed)
				if digit_depth(m, side, &g, flesh, d, axis, radius) > softness {
					g = before
					bends[i] -= STEP
					break
				}
			}
		}
	}
	return
}

@(private="file")
bend_digit :: proc(g: ^Grasp, digit: int, bends: [3]f64, sign, opposed: f64) {
	above := vrm.Quaternion(1)
	bent: f64
	for bend, i in bends {
		bent += bend
		turned := twisted(0, 0, sign * bent) * twisted(opposed, 0, 0)
		g.joints[3 * digit + i] = conj(above) * turned
		above = turned
	}
}

// How far a finger or the thumb is inside.
@(private="file", require_results)
digit_depth :: proc(m: ^vrm.Model, side: vrm.Side, g: ^Grasp, flesh: []Flesh, digit: int, axis: [2]f64, radius: f64) -> (depth: f64) {
	first := vrm.sided(.Left_Thumb_Metacarpal, side) + vrm.Bone(3 * digit)
	joints: Flesh_Joints
	for &joint in joints {
		joint = 1
	}
	above := vrm.bone_world(m, vrm.sided(.Left_Hand, side), 1)
	rest := vrm.position_of(above)
	for i in 0 ..< 3 {
		bone := first + vrm.Bone(i)
		if bone not_in m.present {
			continue
		}
		rest += m.rests[bone]
		above *= vrm.transform_matrix({m.rests[bone], g.joints[3 * digit + i], 1})
		joints[1 + 3 * digit + i] = above * linalg.matrix4_translate_f64(-rest)
	}
	depth = min(f64)
	for f in flesh {
		at: vrm.Vector
		// The thumb takes the skin between it and the palm along.
		is_own := f.part > 3 * digit && f.part <= 3 * digit + 3
		for joint, i in f.joints {
			if f.weights[i] > 0 {
				is_own ||= digit == 0 && joint >= 1 && joint <= 3
				at += vrm.transform_point(joints[joint], f.at) * f.weights[i]
			}
		}
		if is_own {
			depth = max(depth, radius - linalg.length(at.xy - axis))
		}
	}
	return
}

// The skin that only the hand and its fingers move.
@(private="file", require_results)
flesh_of :: proc(m: ^vrm.Model, side: vrm.Side) -> []Flesh {
	flesh := make([dynamic]Flesh, context.temp_allocator)
	if len(m.shapes) == 0 {
		return nil
	}
	m.base = 1
	vrm.update_worlds(m)
	joints := make([]vrm.Joint, m.joint_count, context.temp_allocator)
	vrm.write_joints(m, joints)

	hand := m.bone_nodes[vrm.sided(.Left_Hand, side)]
	parts := make([]int, m.joint_count, context.temp_allocator)
	for skin in m.skins {
		for node, i in skin.nodes {
			parts[skin.first + i] = vrm.NONE
			search: for above := node; above != vrm.NONE; above = m.parents[above] {
				if above == hand {
					parts[skin.first + i] = 0
					break
				}
				for j in 0 ..< HAND_BONES {
					bone := vrm.sided(.Left_Thumb_Metacarpal, side) + vrm.Bone(j)
					if bone in m.present && m.bone_nodes[bone] == above {
						parts[skin.first + i] = 1 + j
						break search
					}
				}
			}
		}
	}
	for shape in m.shapes {
		vertices: for vertex, i in shape.vertices {
			f: Flesh
			position := [4]f32{expand_values(vertex.position), 1}
			for weight, j in shape.skinning[i].weights {
				if weight == 0 {
					continue
				}
				joint := shape.skinning[i].joints[j]
				if parts[joint] == vrm.NONE {
					continue vertices
				}
				f.joints[j], f.weights[j] = parts[joint], f64(weight)
				f.at += linalg.array_cast((joints[joint] * position).xyz, f64) * f64(weight)
			}
			f.part = f.joints[slice.max_index(f.weights[:])]
			append(&flesh, f)
		}
	}
	return flesh[:]
}
