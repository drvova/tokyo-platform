package puppet

import "core:math"
import "core:math/linalg"

import "../vrm"

// A hand as MediaPipe finds it.
Hand :: struct {
	is_left: b64,
	score:   f64, // How sure it is of the side.
	x, y:    f64, // On the picture.
	points:  [21]vrm.Vector,
}

// The bones of a hand, in the order of `vrm.Bone`: the thumb and then the fingers, with
// three bones each.
@(private)
HAND_BONES :: 15

@(private)
Hand_Joint :: struct {
	target, rotation: vrm.Quaternion,
}

@(private)
Hand_Rig :: struct {
	joints:      [HAND_BONES]Hand_Joint,
	palm:        vrm.Quaternion,
	roll, swing: vrm.Quaternion, // Of the forearm and the wrist.
	last:        Maybe(Hand),
	weight:      f64,
	missing:     f64, // For how long.
}

// Mirror the subject. Prefer the closest visible pose wrist when the
// classifier confuses the two hands (for example, with crossed arms).
@(private, require_results)
match_hands :: proc(hands: []Hand, body: ^Body) -> (matched: [vrm.Side]Maybe(Hand)) {
	if len(hands) == 0 {
		return
	}
	cost :: proc(hand: Hand, body: ^Body, wrist: int) -> f64 {
		distance := .16
		if body != nil && body[wrist].visibility > .55 {
			distance = math.hypot(hand.x - body[wrist].screen.x, hand.y - body[wrist].screen.y)
		}
		return distance if bool(hand.is_left) == (wrist == 4) else distance + .1 * hand.score
	}
	LEFT, RIGHT :: 4, 5
	as_is, crossed := cost(hands[0], body, RIGHT), cost(hands[0], body, LEFT)
	if len(hands) > 1 {
		as_is += cost(hands[1], body, LEFT)
		crossed += cost(hands[1], body, RIGHT)
	}
	first, second := vrm.Side.Left, vrm.Side.Right
	if as_is > crossed {
		first, second = second, first
	}
	matched[first] = hands[0]
	if len(hands) > 1 {
		matched[second] = hands[1]
	}
	return
}

@(private)
hand_measure :: proc(h: ^Hand_Rig, hand: Hand, sign, front: f64) {
	points := hand.points
	for &point in points {
		point *= {-front, -1, -front}
	}
	// In the VRM rest pose the fingers extend along X and the thumb is
	// on the forward edge of the palm. Rebuild that frame at the wrist.
	x := linalg.normalize0(points[9] - points[0]) * sign * front
	z := linalg.normalize0(points[5] - points[17]) * front
	y := linalg.cross(z, x)
	if linalg.length2(y) < .04 {
		return
	}
	y = linalg.normalize(y)
	z = linalg.cross(x, y)
	h.palm = linalg.quaternion_from_matrix3_f64({
		x.x, y.x, z.x,
		x.y, y.y, z.y,
		x.z, y.z, z.z,
	})
	angle :: proc(points: [21]vrm.Vector, i, j, k: int) -> f64 {
		a, b := points[j] - points[i], points[k] - points[j]
		lengths := math.sqrt(linalg.length2(a) * linalg.length2(b))
		return math.acos(clamp(linalg.dot(a, b) / lengths, -1, 1)) if lengths > 0 else math.PI / 2
	}
	for finger in 0 ..< 4 {
		n := 5 + 4 * finger
		curl := clamp(angle(points, n, n + 1, n + 2) - .15, 0, 1.65)
		flex := clamp(angle(points, 0, n, n + 1) - .12, 0, 1.38)
		end := clamp(.55 * curl + .35 * (angle(points, n + 1, n + 2, n + 3) - .32), 0, 1.05)
		// Splay open fingers in the palm plane. Close the gaps in a fist.
		outward := linalg.dot(linalg.normalize0(points[n + 1] - points[n]), z) * front
		spread := clamp(outward, -.35, .35) * (1 - math.smoothstep(f64(.2), 1, curl))
		joints := h.joints[3 + 3 * finger:][:3]
		joints[0].target = linalg.quaternion_from_euler_angles_f64(-sign * spread, -sign * front * flex, 0, .YZX)
		joints[1].target = twisted(0, 0, -sign * front * curl)
		joints[2].target = twisted(0, 0, -sign * front * end)
	}
	bend := angle(points, 1, 2, 3)
	opposition := math.smoothstep(f64(.18), .82, bend)
	h.joints[0].target = linalg.quaternion_from_euler_angles_f64(
		sign * .32 * opposition, -sign * front * .38 * opposition, .5 * front * opposition, .YZX,
	)
	h.joints[1].target = twisted(0, sign * clamp(bend - .14, 0, .95), 0)
	h.joints[2].target = twisted(0, sign * clamp(angle(points, 2, 3, 4) - .18, 0, 1.15), 0)
}

// The hand to follow. The tracker can lose one even while the other remains visible, so
// it is kept for a moment.
@(private, require_results)
hand_sample :: proc(h: ^Hand_Rig, seen: Maybe(Hand), sign, front, dt: f64) -> Maybe(Hand) {
	if hand, ok := seen.?; ok {
		hand_measure(h, hand, sign, front)
		h.last = seen
		h.missing = 0
	} else {
		h.missing += dt
		if h.missing > .13 {
			h.last = nil
		}
	}
	return h.last
}

// Turn the hand from `forearm`, which is how the captured one is turned.
@(private)
hand_apply :: proc(h: ^Hand_Rig, m: ^vrm.Model, side: vrm.Side, is_seen: bool, forearm: vrm.Quaternion, dt, influence: f64) {
	if !is_seen && h.weight < .001 {
		h.weight = 0
		return
	}
	// Split forearm roll from wrist flexion so a raised palm doesn't
	// twist entirely at the wrist. Limit bend when the elbow is hidden.
	local := conj(forearm) * h.palm
	twist := vrm.Quaternion(1)
	if length := math.hypot(local.x, local.w); length > 0 {
		twist = quaternion(x = local.x / length, y = 0, z = 0, w = local.w / length)
	}
	bend := conj(twist) * local
	if angle := angle_between(bend, 1); angle > 1.1 {
		bend = linalg.quaternion_slerp_f64(bend, 1, 1 - 1.1 / angle)
	}
	first := vrm.sided(.Left_Thumb_Metacarpal, side)
	if h.weight == 0 {
		h.roll = twist
		h.swing = bend
		for &joint, i in h.joints {
			joint.rotation = m.pose[first + vrm.Bone(i)]
		}
	}
	alpha := 1 - math.exp(-dt * 10)
	h.roll = linalg.quaternion_slerp_f64(h.roll, twist, alpha * math.smoothstep(f64(.035), .2, angle_between(h.roll, twist)))
	h.swing = linalg.quaternion_slerp_f64(h.swing, bend, alpha * math.smoothstep(f64(.035), .2, angle_between(h.swing, bend)))
	h.weight = damp(h.weight, 1 if is_seen else 0, 11 if is_seen else 7, dt)
	amount := h.weight * influence
	elbow, wrist := vrm.sided(.Left_Lower_Arm, side), vrm.sided(.Left_Hand, side)
	m.pose[elbow] = m.pose[elbow] * linalg.quaternion_slerp_f64(1, h.roll, amount)
	m.pose[wrist] = linalg.quaternion_slerp_f64(m.pose[wrist], h.swing, amount)
	for &joint, i in h.joints {
		bone := first + vrm.Bone(i)
		error := angle_between(joint.rotation, joint.target)
		rate := 6 + 10 * math.smoothstep(f64(.08), .55, error)
		joint.rotation = linalg.quaternion_slerp_f64(
			joint.rotation, joint.target, (1 - math.exp(-dt * rate)) * math.smoothstep(f64(.025), .10, error),
		)
		m.pose[bone] = linalg.quaternion_slerp_f64(m.pose[bone], joint.rotation, amount)
	}
}
