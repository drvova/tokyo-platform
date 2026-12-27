#+build !js
package puppet

import "core:math"
import "core:math/linalg"
import "core:testing"

import "../../vending"
import "../vrm"
import "../vrm/reader"

// How deep a hand is inside the drink that stands in `grip`, in meters. `outline` has the
// height and the radius of its rings.
@(private="file")
depth_in :: proc(m: ^vrm.Model, side: vrm.Side, grip: Grip, outline: [][2]f64) -> (deepest: f64) {
	joints := make([]vrm.Joint, m.joint_count, context.temp_allocator)
	vrm.write_joints(m, joints)
	hand := m.bone_nodes[vrm.sided(.Left_Hand, side)]
	is_hand := make([]bool, m.joint_count, context.temp_allocator)
	for skin in m.skins {
		for node, i in skin.nodes {
			is_hand[skin.first + i] = node >= hand && node < m.ends[hand]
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
				is_skin[i] &&= weight == 0 || is_hand[joint]
				at += joints[joint] * [4]f32{expand_values(vertex.position), 1} * weight
			}
			places[i] = linalg.mul(conj(grip.rotation), linalg.array_cast(at.xyz, f64) - grip.position)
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
		{{{0, .027}, {.024, WIDE}, {.134, WIDE}, {.146, .031}, {.158, .0275}, {.17, .0205}, {.18, .0145}, {.201, .0152}}, vending.BOTTLE_HEIGHT, true},
		{{{0, .025}, {.024, WIDE}, {.134, WIDE}, {.14, .028}}, vending.CAN_HEIGHT, false},
	}
	for drink in drinks {
		for inside in ([?]f64{0, 1}) {
			for hands in ([?][2]f64{{0, 0}, {.5, 0}, {1, 0}, {0, 1}}) {
				hold := Hold{
					raised = 1, sipping = hands[0], opening = hands[1],
					above = drink.height - GRIP, has_cap = drink.has_cap, inside = inside, lens = 1, side = .2,
				}
				view := advance(&p, m, {dt = 1. / 60, hold = hold, steps = {forward = 1}}, nil)
				right := depth_in(m, .Right, view.grip, drink.outline)
				testing.expectf(t, abs(right) < .002, "%v: the hand is %.4f m inside", hold, right)
				left := depth_in(m, .Left, view.grip, drink.outline)
				testing.expectf(t, left < .002, "%v: the other hand is %.4f m inside", hold, left)
			}
		}
	}
}
