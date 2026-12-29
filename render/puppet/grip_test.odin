#+build !js
package puppet

import "core:math"
import "core:math/linalg"
import "core:testing"

import "../../vending"
import "../vrm"
import "../vrm/reader"

// The triangles of an arm with its sleeve. `to` is from the station to where they are wanted.
@(private="file", require_results)
triangles_of :: proc(m: ^vrm.Model, side: vrm.Side, to: vrm.Matrix) -> [][3]vrm.Vector {
	joints := make([]vrm.Joint, m.joint_count, context.temp_allocator)
	vrm.write_joints(m, joints)
	arm := m.bone_nodes[vrm.sided(.Left_Upper_Arm, side)]
	is_arm := make([]bool, m.joint_count, context.temp_allocator)
	for skin in m.skins {
		for node, i in skin.nodes {
			is_arm[skin.first + i] = node >= arm && node < m.ends[arm]
		}
	}
	triangles := make([dynamic][3]vrm.Vector, context.temp_allocator)
	for part in m.parts {
		shape := m.shapes[part.shape]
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
			places[i] = vrm.transform_point(to, linalg.array_cast(at.xyz, f64))
		}
		for corner := 0; corner < len(part.indices); corner += 3 {
			a, b, c := expand_values((^[3]u32)(&part.indices[corner])^)
			if is_skin[a] && is_skin[b] && is_skin[c] {
				append(&triangles, [3]vrm.Vector{places[a], places[b], places[c]})
			}
		}
	}
	return triangles[:]
}

// How deep an arm is inside a drink that stands on the origin, in meters. `outline` has the
// height and the radius of its rings.
@(private="file", require_results)
depth_in :: proc(arm: [][3]vrm.Vector, outline: [][2]f64) -> (deepest: f64) {
	deepest = min(f64)
	for triangle in arm {
		// All over the triangle, which can cut into something round between its corners.
		FINE :: 6
		for i in 0 ..= FINE {
			for j in 0 ..= FINE - i {
				u, v := f64(i) / FINE, f64(j) / FINE
				at := triangle[0] * (1 - u - v) + triangle[1] * u + triangle[2] * v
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
	return
}

// Of the side of a cap, or of the mouth of a can.
@(private="file", require_results)
points_of_top :: proc(has_cap: bool) -> [][2]vrm.Vector { // And which way it faces.
	ROUND, FINE :: 24, 4
	points := make([dynamic][2]vrm.Vector, context.temp_allocator)
	for i in 0 ..< ROUND {
		sin, cos := math.sincos(math.TAU * f64(i) / ROUND)
		for j in 1 ..= FINE {
			share := f64(j) / FINE
			if has_cap {
				append(&points, [2]vrm.Vector{{CAP_RADIUS * cos, vending.BOTTLE_HEIGHT - .014 * share, CAP_RADIUS * sin}, {cos, 0, sin}})
			} else {
				mouth := vending.CAN_MOUTH
				append(&points, [2]vrm.Vector{{mouth.x + mouth.y * share * cos, vending.CAN_LID, mouth.z * share * sin}, {0, 1, 0}})
			}
		}
	}
	return points[:]
}

// The share of those points that face the player, who looks from the origin, and that `arm` does
// not hide. `place` is from the drink to there.
@(private="file", require_results)
seen_of :: proc(arm: [][3]vrm.Vector, place: vrm.Matrix, points: [][2]vrm.Vector) -> f64 {
	near, seen := 0, 0
	search: for point in points {
		at := vrm.transform_point(place, point[0])
		if linalg.dot(vrm.transform_point(place, point[0] + point[1]) - at, at) > 0 {
			continue
		}
		near += 1
		for triangle in arm {
			// Moller and Trumbore.
			first, second := triangle[1] - triangle[0], triangle[2] - triangle[0]
			normal := linalg.cross(at, second)
			size := linalg.dot(first, normal)
			if abs(size) < 1e-12 {
				continue
			}
			u := linalg.dot(-triangle[0], normal) / size
			across := linalg.cross(-triangle[0], first)
			v := linalg.dot(at, across) / size
			distance := linalg.dot(second, across) / size
			if u >= 0 && v >= 0 && u + v <= 1 && distance > 0 && distance < .995 {
				continue search
			}
		}
		seen += 1
	}
	return f64(seen) / f64(max(near, 1))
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
	drinks := [?]Drink{
		{vending.bottle[:], vending.BOTTLE_HEIGHT, true},
		{vending.can[:], vending.CAN_HEIGHT, false},
	}
	// All of taking it, opening it and drinking, a step at a time.
	Gesture :: enum {
		Take,
		Open,
		Twist, // Or lift the tab.
		Leave, // With the cap.
		Drink,
		Put_Away,
	}
	STEPS :: 12
	for drink in drinks {
		// As others see it, and as the player does on a wide and on a narrow screen.
		for seen_from in ([?][2]f64{{0, .2}, {1, .2}, {1, .05}}) {
			inside, side := expand_values(seen_from)
			for gesture in Gesture {
				for step in 0 ..= STEPS {
					share := f64(step) / STEPS
					hold := Hold{
						raised = 1, has_drink = true, has_cap = drink.has_cap, above = drink.height - GRIP,
						tray = {-.2, .5, .6}, inside = inside, side = side,
						lens = vrm.transform_matrix({{0, 1.55, 0}, vrm.turn(0, math.PI, 0), 1}),
					}
					switch gesture {
					case .Take:
						hold.raised, hold.reaching = share, 1 - share
					case .Open:
						hold.opening, hold.gripping = share, 1 if share == 1 else 0
						hold.twist = -1 if drink.has_cap else 0
					case .Twist:
						hold.lifting = .5 - .5 * math.cos(2 * math.PI * share)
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
					right := depth_in(triangles_of(m, .Right, to_drink), drink.outline)
					testing.expectf(t, abs(right) < .002, "%v %.2f seen from %v: the hand is %.4f m inside", gesture, share, inside, right)

					// Each arm has a place of its own in the player's view.
					if inside == 1 {
						to_drink *= linalg.matrix4_inverse(view.sleeves[.Right].to_lens) * view.sleeves[.Left].to_lens
					}
					arm := triangles_of(m, .Left, to_drink)
					left := depth_in(arm, drink.outline)
					testing.expectf(t, left < .002, "%v %.2f seen from %v: the other hand is %.4f m inside", gesture, share, inside, left)
					if hold.opening < 1 {
						continue
					}
					if inside == 1 {
						to_lens := view.sleeves[.Right].to_lens
						place := to_lens * vrm.transform_matrix({view.grip.position, view.grip.rotation, 1})
						points := points_of_top(drink.has_cap)
						seen := min(seen_of(triangles_of(m, .Left, view.sleeves[.Left].to_lens), place, points), seen_of(triangles_of(m, .Right, to_lens), place, points))
						testing.expectf(t, seen > .6, "%v %.2f: only %.2f of the top is seen", gesture, share, seen)
					}
					if !drink.has_cap {
						closest := max(f64)
						for triangle in arm {
							closest = min(closest, linalg.distance(triangle[0], tab_end(hold.lifting)))
						}
						testing.expectf(t, closest < .006, "%v %.2f seen from %v: the finger is %.4f m from the tab", gesture, share, inside, closest)
						continue
					}
					size := arm_size(m, .Left)
					middle := vrm.transform_point(to_drink * vrm.bone_world(m, .Left_Hand, m.base), {p.front * REACH_OF_PALM * size, -p.grasps[.Left].depth, 0})
					top := vrm.Vector{0, CAP_GRIP, 0}
					testing.expectf(t, linalg.length(middle - top) < .01, "seen from %v, the other hand opens %v rather than %v", inside, middle, top)
					// What it has unscrewed is where the cap was.
					cap := vrm.transform_point(to_drink, view.cap.position)
					testing.expectf(t, linalg.length(cap) < .02, "seen from %v, the cap is off by %v", inside, cap)
				}
			}
		}
	}
}

@(test)
zipper_contact :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)
	m, err := reader.read(#load("../../public/AvatarSample_L.vrm"), 1.69, .012)
	testing.expect_value(t, err, reader.Error.None)
	if m == nil {
		return
	}
	defer vrm.destroy(m)
	p: Puppet
	puppet_init(&p, m)
	for travel in ([?]f64{0, .0775, .155, .0775, 0}) {
		fly := Fly{reach = 1, travel = travel}
		view := advance(&p, m, Motion{dt = 1. / 60, relieved = 1, fly = fly}, nil)
		tab := pull_at(fly) + {0, WAIST, 0}
		for side in vrm.Side {
			sleeve := view.sleeves[side]
			testing.expect(t, sleeve.is_shown)
			// Signed clearance from the tilted 16 x 34 x 5 mm pull envelope.
			nearest := 1.0
			for tri in triangles_of(m, side, linalg.matrix4_translate_f64(sleeve.world_offset)) {
				for v in tri {
					q := v - tab
					nearest = min(nearest, max(abs(q.x) - .008, abs(q.y) - .017, abs(q.z + .5 * q.y) - .0025))
				}
			}
			if side == .Right {
				testing.expectf(t, abs(nearest) <= SOFTNESS, "pull at %v, clearance %v", travel, nearest)
			} else {
				testing.expect(t, nearest > 0)
			}
		}
	}
}
