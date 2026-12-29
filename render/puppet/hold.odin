package puppet

import "core:math"
import "core:math/linalg"

import "../../vending"
import "../vrm"

// What the hands do with a drink and with the machines. Shares run from 0 to 1.
Hold :: struct {
	// The right hand: from the stride to in front of the body, from there to the mouth, and
	// to `tray`.
	raised, sipping, reaching: f64,
	// The left hand: to `button`, and to the top of the drink.
	touching, opening:         f64,
	tray, button:              vrm.Vector, // In the station.
	stands:                    bool, // What is at `tray`. Otherwise it lies across.
	has_drink:                 bool, // The right hand stays closed around it, wherever it goes.
	above:                     f64, // How much of the drink is above the hand, in meters.
	has_cap:                   bool, // A can has a tab.
	// The left hand at the top: how far its wrist is turned, from -1 to 1 where a cap comes off,
	// how far its fingers are closed, and whether they keep the cap wherever they go.
	twist, gripping:           f64,
	keeps_cap:                 bool,
	lifting:                   f64, // How far up it has the tab.
	// How far the player looks out of the avatar's eyes. The arms then follow `lens`, whose
	// Y is up and which looks along -Z, rather than the body.
	inside:                    f64,
	lens:                      vrm.Matrix, // To the station.
	side:                      f64, // How far to the side a drink is still in the picture there.
}

// Where the drink stands in the hand, in the station. It stands along its own Y, and its X is
// away from the fingers.
Grip :: struct {
	position: vrm.Vector,
	rotation: vrm.Quaternion,
}

// Height at which a drink is held, in meters. The other hand is at `CAP_GRIP` on a bottle.
GRIP     :: vending.DRINK_GRIP
CAP_GRIP :: vending.BOTTLE_HEIGHT + ABOVE_CAP

// An arm as the player sees it from inside.
Sleeve :: struct {
	is_shown:     bool,
	world_offset: vrm.Vector, // Translation for a world-space grip instead of a lens-relative pose.
	to_lens:      vrm.Matrix, // From where the arm is in the station.
}

// From the wrist to the middle of what the hand closes around, along the fingers, for an arm of
// ordinary length. `Grasp.depth` is how far out of the palm that is.
@(private)
REACH_OF_PALM :: .075
// From there to the tip of a finger that points.
@(private)
REACH_OF_TIP :: .1

// The cap of a bottle and the neck right below it, in meters.
@(private)
CAP_RADIUS :: .016
// How far above the top of a bottle the middle of the hand is that opens it, in meters.
@(private)
ABOVE_CAP :: .012

// The avatar at rest, in its own space, as the player feels it.
@(private)
Stance :: struct {
	eyes:               vrm.Vector,
	collars, shoulders: [vrm.Side]vrm.Vector, // Where the upper arms hang from, and where they are.
}

@(private, require_results)
stance_of :: proc(p: ^Puppet, m: ^vrm.Model) -> (s: Stance) {
	s.eyes = vrm.transform_point(vrm.bone_world(m, .Head, 1), p.eyes)
	for side in vrm.Side {
		arm := vrm.sided(.Left_Upper_Arm, side)
		inward, up, ahead := expand_values(axes_of(p, side))
		// Lower and farther ahead than they are, so that the arms rise into the picture from
		// below and the sleeves don't hide the hands.
		moved := (-.17 * up - .1 * inward + .16 * ahead) / m.scale
		s.collars[side] = vrm.position_of(vrm.bone_parent_world(m, arm, 1)) + moved
		s.shoulders[side] = vrm.position_of(vrm.bone_world(m, arm, 1)) + moved
	}
	return
}

// The directions in which an arm moves. `inward` is towards the other one.
@(private)
Axes :: struct {
	inward, up, ahead: vrm.Vector,
}

@(private, require_results)
axes_of :: proc(p: ^Puppet, side: vrm.Side) -> Axes {
	return {{p.front if side == .Right else -p.front, 0, 0}, {0, 1, 0}, {0, 0, p.front}}
}

// Where a hand goes: what it closes around, the way its fingers point, and the thumb's side.
@(private)
Reach :: struct {
	point, fingers, thumb: vrm.Vector,
}

@(private, require_results)
blend_reaches :: proc(a, b: Reach, share: f64) -> Reach {
	return {
		math.lerp(a.point, b.point, share),
		linalg.normalize(math.lerp(a.fingers, b.fingers, share)),
		linalg.normalize(math.lerp(a.thumb, b.thumb, share)),
	}
}

// What is not quite square would shear the hand.
@(private, require_results)
squared :: proc(r: Reach) -> Reach {
	return {r.point, r.fingers, linalg.normalize(r.thumb - r.fingers * linalg.dot(r.thumb, r.fingers))}
}

@(private, require_results)
palm_of :: proc(side: vrm.Side, r: Reach) -> vrm.Vector {
	return linalg.cross(r.thumb, r.fingers) if side == .Right else linalg.cross(r.fingers, r.thumb)
}

// Relative to an ordinary adult.
@(private, require_results)
arm_size :: proc(m: ^vrm.Model, side: vrm.Side) -> f64 {
	return (linalg.length(m.rests[vrm.sided(.Left_Lower_Arm, side)]) + linalg.length(m.rests[vrm.sided(.Left_Hand, side)])) / .47
}

// Of the upper arm, the lower arm and the hand.
@(private)
Bend :: [3]vrm.Quaternion

// Bring both hands to where they belong, from where the stride or the webcam has left them.
@(private)
hold :: proc(p: ^Puppet, m: ^vrm.Model, h: Hold, base: vrm.Matrix) {
	active := activity(h)
	if active == {} && !h.has_drink && !h.keeps_cap {
		return
	}
	to_body := linalg.matrix4_inverse(base)
	head := vrm.bone_world(m, .Head, 1)
	seen, felt: [vrm.Side]Bend
	if h.inside < 1 {
		at := Places{
			eyes   = vrm.transform_point(head, p.eyes),
			tray   = vrm.transform_point(to_body, h.tray),
			button = vrm.transform_point(to_body, h.button),
		}
		for &shoulder, side in at.shoulders {
			shoulder = vrm.position_of(vrm.bone_world(m, vrm.sided(.Left_Upper_Arm, side), 1))
		}
		reaches := reaches_of_body(p, m, h, at)
		for side in vrm.Side {
			arm := vrm.sided(.Left_Upper_Arm, side)
			chest := vrm.decompose(vrm.bone_parent_world(m, arm, 1)).rotation
			seen[side] = bend_arm(p, m, side, p.grasps[side].depth, at.shoulders[side], chest, reaches[side], 0)
		}
	}
	if h.inside > 0 {
		reaches := reaches_of_view(p, m, h)
		// Seen from so close, the sleeves would rise right beside the drink and into it.
		spread := [vrm.Side]f64{.Left = h.opening, .Right = h.reaching}
		for side in vrm.Side {
			felt[side] = bend_arm(p, m, side, p.grasps[side].depth, p.stance.shoulders[side], 1, reaches[side], spread[side])
		}
	}
	for side in vrm.Side {
		if active[side] == 0 {
			continue
		}
		bones := [3]vrm.Bone{vrm.sided(.Left_Upper_Arm, side), vrm.sided(.Left_Lower_Arm, side), vrm.sided(.Left_Hand, side)}
		// Out of the picture, a hand of the player's own only has to get out of the stride.
		share := math.lerp(active[side], math.smoothstep(0.0, .3, active[side]), h.inside)
		for bone, i in bones {
			bend := seen[side][i]
			if h.inside > 0 {
				bend = linalg.quaternion_slerp_f64(bend, felt[side][i], h.inside) if h.inside < 1 else felt[side][i]
			}
			m.pose[bone] = linalg.quaternion_slerp_f64(m.pose[bone], bend, share)
		}
	}
	grasped := p.grasps[.Right].joints
	// Only the fingers open. The drink leans on the thumb.
	for &joint in grasped[3:] {
		joint = linalg.quaternion_slerp_f64(1, joint, 1 - .6 * h.reaching)
	}
	close_hand(m, .Right, grasped, 1 if h.has_drink else active[.Right])
	opening := p.grasps[.Left].joints
	pointed := pointing(p, .Left)
	for &joint, i in opening {
		joint = linalg.quaternion_slerp_f64(1, joint, h.gripping)
		closes := h.opening / max(h.touching + h.opening, 1e-9) if h.has_cap else 0
		joint = linalg.quaternion_slerp_f64(pointed[i], joint, 1 if h.keeps_cap else closes)
	}
	close_hand(m, .Left, opening, 1 if h.keeps_cap else active[.Left])
}

// Where hands rest: on the thighs, or together before the hips.
@(private)
Rest :: enum {
	Thighs,
	Front,
}

// Lay the hands there, from where they are, by `share`.
@(private)
rest_hands :: proc(p: ^Puppet, m: ^vrm.Model, rest: Rest, share: f64) {
	hips := vrm.position_of(vrm.bone_world(m, .Hips, 1))
	ALONG, THICK :: .62, .075
	for side in vrm.Side {
		inward, up, ahead := expand_values(axes_of(p, side))
		hip := vrm.position_of(vrm.bone_world(m, vrm.sided(.Left_Upper_Leg, side), 1))
		knee := vrm.position_of(vrm.bone_world(m, vrm.sided(.Left_Lower_Leg, side), 1))
		arm := vrm.sided(.Left_Upper_Arm, side)
		shoulder := vrm.position_of(vrm.bone_world(m, arm, 1))
		chest := vrm.decompose(vrm.bone_parent_world(m, arm, 1)).rotation
		to := Reach{
			point   = math.lerp(hip, knee, ALONG) + THICK * arm_size(m, side) * up,
			fingers = linalg.normalize(ahead + .35 * inward - .2 * up),
			thumb   = inward,
		}
		if rest == .Front {
			// The wrists are apart, and the fingers meet.
			to.point = hips + arm_size(m, side) * (.2 * ahead - .03 * up - .06 * inward)
			to.fingers = linalg.normalize(.6 * ahead - .55 * up + .45 * inward)
		}
		bones := [3]vrm.Bone{arm, vrm.sided(.Left_Lower_Arm, side), vrm.sided(.Left_Hand, side)}
		for turn, i in bend_arm(p, m, side, p.grasps[side].depth, shoulder, chest, to, .35) {
			bone := bones[i]
			m.pose[bone] = linalg.quaternion_slerp_f64(m.pose[bone], turn, share)
		}
	}
}

@(private, require_results)
activity :: proc(h: Hold) -> [vrm.Side]f64 {
	return {.Left = max(h.touching, h.opening), .Right = max(min(h.raised + h.reaching, 1), h.sipping)}
}

@(private)
Places :: struct {
	eyes, tray, button: vrm.Vector, // In the avatar's own space.
	shoulders:          [vrm.Side]vrm.Vector,
}

// As others see it: the drink before the chest, and the arms stretched towards the machine.
@(private, require_results)
reaches_of_body :: proc(p: ^Puppet, m: ^vrm.Model, h: Hold, at: Places) -> (reaches: [vrm.Side]Reach) {
	size := arm_size(m, .Right)
	axes := axes_of(p, .Right)
	inward, up, ahead := expand_values(axes)
	held := Reach{fingers = linalg.normalize(ahead + .3 * inward + .12 * up), thumb = up}
	held.point = at.shoulders[.Right] + size * (-.25 * up + .25 * ahead + .03 * inward + REACH_OF_PALM * held.fingers) +
		p.grasps[.Right].depth * palm_of(.Right, held)
	MOUTH :: .062
	lips := at.eyes - MOUTH * size * up + .035 * size * ahead
	right := blend_reaches(held, sip(axes, lips, h.above / m.scale), h.sipping)
	reaches[.Left] = towards(axes_of(p, .Left), at.shoulders[.Left], at.button, REACH_OF_TIP * size)
	if h.opening > h.touching {
		reaches[.Left] = open(p, m, h, right)
		reaches[.Left].point += arc(LIFT_OF_BODY, h.opening) / m.scale * squared(right).thumb
	}
	take := towards(axes, at.shoulders[.Right], at.tray, 0)
	if h.stands {
		take = beside(axes, take)
	} else {
		// The palm comes down on it.
		take.thumb = inward
	}
	reaches[.Right] = blend_reaches(right, squared(take), h.reaching)
	return
}

// As the player sees it, relative to where they look.
@(private, require_results)
reaches_of_view :: proc(p: ^Puppet, m: ^vrm.Model, h: Hold) -> (reaches: [vrm.Side]Reach) {
	// From the lens to the avatar at rest.
	view :: proc(p: ^Puppet, m: ^vrm.Model, at: vrm.Vector) -> vrm.Vector {
		return p.stance.eyes + at * {-p.front, 1, -p.front} / m.scale
	}
	// Farther than an arm is long, a hand still covers what it reaches for.
	covering :: proc(h: Hold, at: vrm.Vector) -> vrm.Vector {
		FARTHEST :: .52
		seen := vrm.transform_point(linalg.matrix4_inverse(h.lens), at)
		return seen * min(1, FARTHEST / max(linalg.length(seen), 1e-6))
	}
	axes := axes_of(p, .Right)
	inward, up, ahead := expand_values(axes)
	// To be opened, a drink leans towards the other hand, which then comes from beside it and
	// leaves its top in sight. A can also leans towards the player, who looks onto its lid.
	opened, lean := vrm.Vector{-.046, -.18, -.365}, .28 * inward
	if !h.has_cap {
		opened, lean = {0, -.195, -.395}, .24 * (inward - ahead)
	}
	held := Reach{fingers = linalg.normalize(ahead + .55 * inward + .25 * up), thumb = linalg.normalize(up + math.lerp(-.12 * inward, lean, h.opening))}
	held.point = view(p, m, math.lerp(vrm.Vector{h.side, -.205, -.46}, opened, h.opening))
	right := blend_reaches(held, sip(axes, view(p, m, {0, -.085, -.13}), h.above / m.scale), h.sipping)

	left := axes_of(p, .Left)
	away := Reach{view(p, m, {-.2, -.62, -.3}), ahead, up}
	// Aslant, or the hand would hide the finger that presses.
	press := squared({fingers = linalg.normalize(left.ahead + .6 * left.up + .5 * left.inward), thumb = left.inward})
	press.point = with_tip_at(p, m, .Left, view(p, m, covering(h, h.button)), press)
	reaches[.Left] = blend_reaches(away, press, h.touching)
	if h.opening > h.touching {
		reaches[.Left] = blend_reaches(away, open(p, m, h, right), h.opening)
		reaches[.Left].point += arc(LIFT_OF_VIEW, h.opening) / m.scale * squared(right).thumb
	}
	right.point -= .32 / m.scale * (1 - max(h.raised, h.reaching)) * up
	take := towards(axes, view(p, m, 0), view(p, m, covering(h, h.tray)), 0)
	if h.stands {
		// Up in the station is not up where the player looks.
		take = beside(axes, take)
		up_there := linalg.matrix4_inverse(h.lens) * [4]f64{0, 1, 0, 0}
		take.thumb = squared({fingers = take.fingers, thumb = up_there.xyz * {-p.front, 1, -p.front}}).thumb
	}
	reaches[.Right] = blend_reaches(right, take, h.reaching)
	return
}

// The hand that opens a drink comes to it and leaves it from above, or it would go through it.
// It is highest close to the drink. More is needed for an arm that also swings down to the hip.
@(private)
LIFT_OF_BODY, LIFT_OF_VIEW :: 2.0, 1.2

@(private, require_results)
arc :: proc(height, share: f64) -> f64 {
	return height * share * share * (1 - share)
}

// The top of the drink is at the lips, and it runs down to them.
@(private, require_results)
sip :: proc(axes: Axes, lips: vrm.Vector, above: f64) -> (r: Reach) {
	inward, up, ahead := expand_values(axes)
	r.thumb = linalg.normalize(-ahead - .28 * up)
	r.fingers = up + .65 * inward
	r.fingers = linalg.normalize(r.fingers - r.thumb * linalg.dot(r.fingers, r.thumb))
	r.point = lips - r.thumb * above
	return
}

// The other hand at the top of the drink in `right`.
@(private, require_results)
open :: proc(p: ^Puppet, m: ^vrm.Model, h: Hold, right: Reach) -> Reach {
	axes := axes_of(p, .Left)
	if h.has_cap {
		return unscrew(axes, right, (h.above + ABOVE_CAP) / m.scale, h.twist)
	}
	return pull(p, m, axes, right, h)
}

// The end of the tab of a can that stands on its origin.
@(private, require_results)
tab_end :: proc(lifting: f64) -> vrm.Vector {
	sin, cos := math.sincos(lifting * vending.TAB_LIFT)
	return {-vending.TAB_REACH * cos, vending.CAN_LID + vending.TAB_REACH * sin, 0}
}

// The index finger under the tab, palm down, from beside the can.
@(private, require_results)
pull :: proc(p: ^Puppet, m: ^vrm.Model, axes: Axes, right: Reach, h: Hold) -> (r: Reach) {
	inward, _, ahead := expand_values(axes)
	can := squared(right)
	r = squared({fingers = linalg.normalize(inward - .38 * can.thumb + .6 * ahead), thumb = linalg.normalize(-ahead + .6 * can.thumb)})
	// The can stands with its foot this far below the hand that holds it.
	SKIN :: .008 // Of the finger, above the tab.
	end := tab_end(h.lifting)
	foot := vending.CAN_HEIGHT - h.above
	at := can.point + ((end.y - foot + SKIN) * can.thumb - end.x * can.fingers) / m.scale
	r.point = with_tip_at(p, m, .Left, at, r)
	return
}

// What a hand with the fingers and thumb of `r` would close around, while the tip of its index
// finger is at `at`.
@(private, require_results)
with_tip_at :: proc(p: ^Puppet, m: ^vrm.Model, side: vrm.Side, at: vrm.Vector, r: Reach) -> vrm.Vector {
	inward, _, ahead := expand_values(axes_of(p, side))
	tip := linalg.mul(facing(-inward, ahead, r.fingers, r.thumb), tip_of(p, m, side))
	return at - tip + arm_size(m, side) * REACH_OF_PALM * r.fingers + p.grasps[side].depth * palm_of(side, r)
}

// Where the index finger of a hand that points ends, from the wrist of a hand at rest.
@(private, require_results)
tip_of :: proc(p: ^Puppet, m: ^vrm.Model, side: vrm.Side) -> (tip: vrm.Vector) {
	first := vrm.sided(.Left_Index_Proximal, side)
	if first not_in m.present {
		// An avatar needs no fingers.
		return -axes_of(p, side).inward * arm_size(m, side) * (REACH_OF_PALM + REACH_OF_TIP)
	}
	joints := pointing(p, side)
	turn := vrm.Quaternion(1)
	last: vrm.Vector
	for i in 0 ..< 3 {
		if bone := first + vrm.Bone(i); bone in m.present {
			last = m.rests[bone]
			tip += linalg.mul(turn, last)
		}
		turn *= joints[3 + i]
	}
	// The last joint is about as long as the one before.
	return tip + linalg.mul(turn, last)
}

// The other hand on the cap of the bottle in `right`, turned around it by `twist`.
@(private, require_results)
unscrew :: proc(axes: Axes, right: Reach, above, twist: f64) -> Reach {
	inward, _, ahead := expand_values(axes)
	// Along the drink as it stands in the hand, or this one would cut into it.
	thumb := squared(right).thumb
	fingers := .87 * ahead + inward
	fingers -= thumb * linalg.dot(fingers, thumb)
	turn := linalg.quaternion_angle_axis_f64(twist * vending.CAP_TWIST / 2, thumb)
	return {right.point + thumb * above, linalg.normalize(linalg.mul(turn, fingers)), thumb}
}

// Stretched from `from` to `short` of `to`.
@(private, require_results)
towards :: proc(axes: Axes, from, to: vrm.Vector, short: f64) -> (r: Reach) {
	inward, up, ahead := expand_values(axes)
	r.fingers = linalg.normalize(to - from)
	r.point = to - r.fingers * short
	r.thumb = up + .5 * inward + .3 * ahead
	return squared(r)
}

// The same hand around something that stands there: it comes from the side, and the thumb is up.
@(private, require_results)
beside :: proc(axes: Axes, r: Reach) -> Reach {
	level := r.fingers
	level -= .7 * linalg.dot(level, axes.up) * axes.up
	return squared({r.point, linalg.normalize(level + .3 * axes.inward), axes.up})
}

// Bend an arm so that its hand gets to `to`, or as close as it can. `chest` is how the parent of
// the upper arm is turned, and the elbow goes down and out,
// farther out by `spread`, from 0 to 1.
@(private, require_results)
bend_arm :: proc(p: ^Puppet, m: ^vrm.Model, side: vrm.Side, depth: f64, shoulder: vrm.Vector, chest: vrm.Quaternion, to: Reach, spread: f64) -> Bend {
	size := arm_size(m, side)
	upper := linalg.length(m.rests[vrm.sided(.Left_Lower_Arm, side)])
	lower := linalg.length(m.rests[vrm.sided(.Left_Hand, side)])
	inward, up, ahead := expand_values(axes_of(p, side))
	r := squared(to)
	wrist := r.point - size * REACH_OF_PALM * r.fingers - depth * palm_of(side, r)
	hand := facing(-inward, ahead, r.fingers, r.thumb)

	axis := wrist - shoulder
	distance := clamp(linalg.length(axis), abs(upper - lower) + .001, (upper + lower) * .995)
	axis = linalg.normalize(axis)
	reach := (upper * upper - lower * lower + distance * distance) / (2 * distance)
	pole := -math.lerp(1.0, .3, spread) * up - math.lerp(.45, 1.0, spread) * inward - .2 * ahead
	pole = linalg.normalize(pole - axis * linalg.dot(pole, axis))
	elbow := axis * reach + pole * math.sqrt(max(0, upper * upper - reach * reach))
	forearm := facing(-inward, ahead, linalg.normalize(axis * distance - elbow), r.thumb)
	turn := between(-inward, linalg.normalize(elbow))
	return {conj(chest) * turn, conj(turn) * forearm, conj(forearm) * hand}
}

// Turns an arm that points along `out` at rest, with its thumb towards `ahead`, so that it
// points along `fingers` with the thumb towards `thumb`.
@(private, require_results)
facing :: proc(out, ahead, fingers, thumb: vrm.Vector) -> vrm.Quaternion {
	frame :: proc(fingers, thumb: vrm.Vector) -> matrix[3, 3]f64 {
		side := linalg.normalize(linalg.cross(fingers, thumb))
		upright := linalg.cross(side, fingers)
		return {
			fingers.x, upright.x, side.x,
			fingers.y, upright.y, side.y,
			fingers.z, upright.z, side.z,
		}
	}
	return linalg.quaternion_from_matrix3_f64(frame(fingers, thumb) * linalg.transpose(frame(out, ahead)))
}

// Only the index finger is stretched.
@(private, require_results)
pointing :: proc(p: ^Puppet, side: vrm.Side) -> (joints: [HAND_BONES]vrm.Quaternion) {
	mirror := p.front if side == .Right else -p.front
	joints = 1
	joints[0] = twisted(.5 * p.front, -.3 * mirror * p.front, .3 * mirror)
	joints[1] = twisted(0, -.4 * mirror * p.front, 0)
	for finger in 0 ..< 4 {
		closed := .08 if finger == 0 else 1.15
		for bend, i in ([3]f64{.8, 1.05, .6}) {
			joints[3 + 3 * finger + i] = twisted(0, 0, mirror * bend * closed)
		}
	}
	return
}

@(private)
close_hand :: proc(m: ^vrm.Model, side: vrm.Side, joints: [HAND_BONES]vrm.Quaternion, share: f64) {
	first := vrm.sided(.Left_Thumb_Metacarpal, side)
	for joint, i in joints {
		bone := first + vrm.Bone(i)
		m.pose[bone] = linalg.quaternion_slerp_f64(m.pose[bone], joint, share)
	}
}

// Where the drink stands that a hand holds at `height`, for an avatar that stands at `base`.
@(private, require_results)
grip_of :: proc(p: ^Puppet, m: ^vrm.Model, side: vrm.Side, height: f64, base: vrm.Matrix) -> (g: Grip) {
	size := arm_size(m, side)
	hand := vrm.bone_world(m, vrm.sided(.Left_Hand, side), base)
	out := -p.front if side == .Right else p.front
	// Its Y becomes the thumb's side of the hand.
	g.rotation = vrm.decompose(hand).rotation * linalg.quaternion_angle_axis_f64(p.front * math.PI / 2, {1, 0, 0})
	if p.front < 0 {
		g.rotation *= linalg.quaternion_angle_axis_f64(math.PI, {0, 1, 0})
	}
	g.rotation = linalg.normalize(g.rotation)
	held := vrm.transform_point(hand, {out * REACH_OF_PALM * size, -p.grasps[side].depth, 0})
	g.position = held - linalg.mul(g.rotation, vrm.Vector{0, height, 0})
	return
}

// The arms as they are, moved to where the player sees them: as if the chest faced the way that
// the player looks.
@(private, require_results)
sleeves_of :: proc(p: ^Puppet, m: ^vrm.Model, h: Hold, base: vrm.Matrix) -> (sleeves: [vrm.Side]Sleeve) {
	active := activity(h)
	turned := vrm.Vector{-p.front, 1, -p.front} * m.scale
	to_lens := linalg.matrix4_scale_f64(turned) * linalg.matrix4_translate_f64(-p.stance.eyes)
	for &sleeve, side in sleeves {
		chest := vrm.bone_parent_world(m, vrm.sided(.Left_Upper_Arm, side), base)
		sleeve.is_shown = active[side] > 0
		sleeve.to_lens = to_lens * linalg.matrix4_translate_f64(p.stance.collars[side]) * linalg.matrix4_inverse(chest)
	}
	return
}
