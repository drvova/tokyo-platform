#+build !js
package puppet

import "core:math"
import "core:math/linalg"
import "core:testing"

import "../../vending"
import "../vrm"
import "../vrm/reader"

// How deep an arm with its sleeve is inside the drink, in meters. `to_drink` is from the station to where the
// drink stands on the origin, and `outline` has the height and the radius of its rings.
@(private="file")
depth_in :: proc(m: ^vrm.Model, side: vrm.Side, to_drink: vrm.Matrix, outline: [][2]f64) -> (deepest: f64) {
	joints := make([]vrm.Joint, m.joint_count, context.temp_allocator)
	vrm.write_joints(m, joints)
	arm := m.bone_nodes[vrm.sided(.Left_Upper_Arm, side)]
	is_arm := make([]bool, m.joint_count, context.temp_allocator)
	for skin in m.skins {
		for node, i in skin.nodes {
			is_arm[skin.first + i] = node >= arm && node < m.ends[arm]
		}
	}
	deepest = min(f64)
	for part in m.parts {
		shape := m.shapes[part.shape]
		// In the drink's own space.
		places := make([]vrm.Vector, len(shape.vertices), context.temp_allocator)
		is_skin := make([]bool, len(shape.vertices), context.temp_allocator)
		for vertex, i in shape.vertices {
			at: [4]f32
			is_skin[i] = true
			for weight, j in shape.skinning[i].weights {
				joint := shape.skinning[i].joints[j]
				is_skin[i] &&= weight == 0 || is_arm[joint]
				at += joints[joint] * [4]f32{expand_values(vertex.position), 1} * weight
			}
			places[i] = vrm.transform_point(to_drink, linalg.array_cast(at.xyz, f64))
		}
		for corner := 0; corner < len(part.indices); corner += 3 {
			a, b, c := expand_values((^[3]u32)(&part.indices[corner])^)
			if !is_skin[a] || !is_skin[b] || !is_skin[c] {
				continue
			}
			// All over the triangle, which can cut into something round between its corners.
			FINE :: 6
			for i in 0 ..= FINE {
				for j in 0 ..= FINE - i {
					u, v := f64(i) / FINE, f64(j) / FINE
					at := places[a] * (1 - u - v) + places[b] * u + places[c] * v
					for ring, k in outline[1:] {
						below := outline[k]
						if at.y >= below.x && at.y <= ring.x {
							radius := math.lerp(below.y, ring.y, (at.y - below.x) / (ring.x - below.x))
							deepest = max(deepest, radius - math.hypot(at.x, at.z))
						}
					}
				}
			}
		}
	}
	return
}

@(test)
hands_stay_out_of_the_drink :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)
	m, err := reader.read(#load("../../public/arms.vrm"), 1.69, .012)
	testing.expect_value(t, err, reader.Error.None)
	defer vrm.destroy(m)
	p: Puppet
	puppet_init(&p, m)

	Drink :: struct {
		outline: [][2]f64,
		height:  f64,
		has_cap: bool,
	}
	WIDE :: vending.DRINK_RADIUS
	drinks := [?]Drink{
		{vending.bottle[:], vending.BOTTLE_HEIGHT, true},
		{{{0, .025}, {.024, WIDE}, {.134, WIDE}, {.14, .028}}, vending.CAN_HEIGHT, false},
	}
	// All of taking it, opening it and drinking, a step at a time.
	Gesture :: enum {
		Take,
		Open,
		Twist,
		Leave, // With the cap.
		Drink,
		Put_Away,
	}
	STEPS :: 12
	for drink in drinks {
		for inside in ([?]f64{0, 1}) {
			for gesture in Gesture {
				for step in 0 ..= STEPS {
					share := f64(step) / STEPS
					hold := Hold{
						raised = 1, has_drink = true, has_cap = drink.has_cap, above = drink.height - GRIP,
						tray = {-.2, .5, .6}, inside = inside, side = .2,
						lens = vrm.transform_matrix({{0, 1.55, 0}, vrm.turn(0, math.PI, 0), 1}),
					}
					switch gesture {
					case .Take:
						hold.raised, hold.reaching = share, 1 - share
					case .Open:
						hold.opening, hold.gripping = share, 1 if share == 1 else 0
						hold.twist = -1 if drink.has_cap else 0
					case .Twist:
						// Off and on again, with loose fingers on the way back.
						hold.opening, hold.gripping = 1, .75 + .25 * math.cos(4 * math.PI * share)
						hold.twist = math.cos(2 * math.PI * share)
					case .Leave:
						hold.opening, hold.twist = 1 - share, 1
						hold.gripping, hold.keeps_cap = 1, drink.has_cap
					case .Drink:
						hold.sipping = share
					case .Put_Away:
						hold.raised = 1 - share
					}
					view := advance(&p, m, {dt = 1. / 60, hold = hold, steps = {forward = 1}}, nil)
					to_drink := linalg.matrix4_inverse(vrm.transform_matrix({view.grip.position, view.grip.rotation, 1}))
					right := depth_in(m, .Right, to_drink, drink.outline)
					testing.expectf(t, abs(right) < .002, "%v %.2f seen from %v: the hand is %.4f m inside", gesture, share, inside, right)

					// Each arm has a place of its own in the player's view.
					if inside == 1 {
						to_drink *= linalg.matrix4_inverse(view.sleeves[.Right].to_lens) * view.sleeves[.Left].to_lens
					}
					left := depth_in(m, .Left, to_drink, drink.outline)
					testing.expectf(t, left < .002, "%v %.2f seen from %v: the other hand is %.4f m inside", gesture, share, inside, left)
					if hold.opening == 1 {
						size := arm_size(m, .Left)
						middle := vrm.transform_point(to_drink * vrm.bone_world(m, .Left_Hand, m.base), {p.front * REACH_OF_PALM * size, -p.grasps[.Left].depth, 0})
						top := vrm.Vector{0, GRIP + above_top(hold), 0}
						testing.expectf(t, linalg.length(middle - top) < .01, "seen from %v, the other hand opens %v rather than %v", inside, middle, top)
						// What it has unscrewed is where the cap was.
						if hold.has_cap {
							cap := vrm.transform_point(to_drink, view.cap.position)
							testing.expectf(t, linalg.length(cap) < .02, "seen from %v, the cap is off by %v", inside, cap)
						}
					}
				}
			}
		}
	}
}
