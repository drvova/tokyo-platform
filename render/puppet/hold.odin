package puppet

import "core:math"
import "core:math/linalg"

import "../vrm"

// How the right hand holds a drink. Shares run from 0 to 1.
Hold :: struct {
	raised:  f64, // From the stride to in front of the body.
	sipping: f64, // From there to the mouth.
	above:   f64, // How much of the drink is above the hand, in meters.
}

// Where the drink stands in the hand, in the station. It stands along its own Y.
Grip :: struct {
	position: vrm.Vector,
	rotation: vrm.Quaternion,
}

// Height at which a drink is held, in meters.
GRIP :: .085

// From the wrist to the middle of what the hand closes around, along the fingers and out of
// the palm, for an arm of ordinary length.
@(private)
REACH_OF_PALM, DEPTH_OF_PALM :: .075, .034

// Relative to an ordinary adult.
@(private, require_results)
arm_size :: proc(m: ^vrm.Model) -> f64 {
	return (linalg.length(m.rests[.Right_Lower_Arm]) + linalg.length(m.rests[.Right_Hand])) / .47
}

// Bring the hand with the drink to where it belongs, from where the stride has left it.
@(private)
hold :: proc(p: ^Puppet, m: ^vrm.Model, h: Hold) {
	if h.raised == 0 {
		return
	}
	size := arm_size(m)
	upper, lower := linalg.length(m.rests[.Right_Lower_Arm]), linalg.length(m.rests[.Right_Hand])
	inward, up, ahead := vrm.Vector{p.front, 0, 0}, vrm.Vector{0, 1, 0}, vrm.Vector{0, 0, p.front}
	shoulder := vrm.bone_world(m, .Right_Upper_Arm, 1)
	parent := vrm.decompose(vrm.bone_parent_world(m, .Right_Upper_Arm, 1)).rotation
	head := vrm.bone_world(m, .Head, 1)
	from := vrm.position_of(shoulder)

	// The way that the fingers point and the way up through the drink, then the wrist.
	fingers := linalg.normalize(ahead + .3 * inward + .12 * up)
	along := up
	wrist := from + size * (-.25 * up + .25 * ahead + .03 * inward)
	{
		MOUTH :: .062
		lips := vrm.transform_point(head, {p.eyes.x, p.eyes.y - MOUTH * size, p.eyes.z}) + .035 * size * ahead
		sip_along := linalg.normalize(-ahead - .28 * up)
		sip_fingers := up + .65 * inward
		sip_fingers = linalg.normalize(sip_fingers - sip_along * linalg.dot(sip_fingers, sip_along))
		palm := linalg.cross(sip_along, sip_fingers)
		sip := lips - sip_along * h.above / m.scale - size * (REACH_OF_PALM * sip_fingers + DEPTH_OF_PALM * palm)
		wrist = math.lerp(wrist, sip, h.sipping)
		fingers = linalg.normalize(math.lerp(fingers, sip_fingers, h.sipping))
		along = linalg.normalize(math.lerp(along, sip_along, h.sipping))
	}
	hand := facing(p, fingers, along)

	// Bend the elbow down and out.
	axis := wrist - from
	distance := clamp(linalg.length(axis), abs(upper - lower) + .001, (upper + lower) * .995)
	axis = linalg.normalize(axis)
	reach := (upper * upper - lower * lower + distance * distance) / (2 * distance)
	pole := -up - .45 * inward - .2 * ahead
	pole = linalg.normalize(pole - axis * linalg.dot(pole, axis))
	elbow := axis * reach + pole * math.sqrt(max(0, upper * upper - reach * reach))
	forearm := facing(p, linalg.normalize(axis * distance - elbow), along)
	shoulder_turn := between(-inward, linalg.normalize(elbow))

	blend :: proc(m: ^vrm.Model, bone: vrm.Bone, target: vrm.Quaternion, share: f64) {
		m.pose[bone] = linalg.quaternion_slerp_f64(m.pose[bone], target, share)
	}
	blend(m, .Right_Upper_Arm, conj(parent) * shoulder_turn, h.raised)
	blend(m, .Right_Lower_Arm, conj(shoulder_turn) * forearm, h.raised)
	blend(m, .Right_Hand, conj(forearm) * hand, h.raised)
	for finger := vrm.Bone.Right_Index_Proximal; finger <= .Right_Little_Proximal; finger += vrm.Bone(3) {
		for bend, i in ([3]f64{.8, 1.05, .6}) {
			blend(m, finger + vrm.Bone(i), twisted(0, 0, p.front * bend), h.raised)
		}
	}
	blend(m, .Right_Thumb_Metacarpal, twisted(.5 * p.front, -.3, .3 * p.front), h.raised)
	blend(m, .Right_Thumb_Proximal, twisted(0, -.4, 0), h.raised)
}

// Turns the right arm, which points sideways at rest with the palm down and the thumb ahead,
// so that it points along `fingers` with the thumb towards `thumb`.
@(private, require_results)
facing :: proc(p: ^Puppet, fingers, thumb: vrm.Vector) -> vrm.Quaternion {
	frame :: proc(fingers, thumb: vrm.Vector) -> matrix[3, 3]f64 {
		side := linalg.normalize(linalg.cross(fingers, thumb))
		upright := linalg.cross(side, fingers)
		return {
			fingers.x, upright.x, side.x,
			fingers.y, upright.y, side.y,
			fingers.z, upright.z, side.z,
		}
	}
	rest := frame({-p.front, 0, 0}, {0, 0, p.front})
	return linalg.quaternion_from_matrix3_f64(frame(fingers, thumb) * linalg.transpose(rest))
}

// Where the hand holds the drink, for an avatar that stands at `base`.
@(private, require_results)
grip_of :: proc(p: ^Puppet, m: ^vrm.Model, base: vrm.Matrix) -> (g: Grip) {
	size := arm_size(m)
	hand := vrm.bone_world(m, .Right_Hand, base)
	// Its Y becomes the thumb's side of the hand.
	g.rotation = linalg.normalize(vrm.decompose(hand).rotation * linalg.quaternion_angle_axis_f64(p.front * math.PI / 2, {1, 0, 0}))
	held := vrm.transform_point(hand, size * vrm.Vector{-p.front * REACH_OF_PALM, -DEPTH_OF_PALM, 0})
	g.position = held - linalg.mul(g.rotation, vrm.Vector{0, GRIP, 0})
	return
}
