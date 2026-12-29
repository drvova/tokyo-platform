/*
What the avatar does: it walks as the player does, and takes over the presenter's face,
arms and hands while their webcam is on.
*/
package puppet

import "core:math"
import "core:math/linalg"

import "../../vending"
import "../vrm"

// How the player moves.
Motion :: struct {
	time, dt:    f64,
	position:    vrm.Vector, // On the ground.
	// Where a foot stands along X and Z, if the avatar is at `height`. Nil if that is flat.
	ground:      proc "contextless" (at: [2]f64, height: f64) -> f64,
	yaw:         f64,
	crouch:      f64,
	seated:      f64, // How far down on a seat behind them, as in benches/.
	relieved:    f64, // How far both hands are together before the hips.
	fly:         Fly,
	hold:        Hold,
	using steps: Steps,
}

// What the webcam sees. Leave out what is not in view.
Stream :: struct {
	blend: f64, // How far the avatar is into streaming.
	lens:  vrm.Vector,
	face:  ^Face,
	body:  ^Body,
	hands: []Hand, // At most two.
}

// The scores are MediaPipe's, for the presenter's own left and right.
Face :: struct {
	pitch, yaw, roll:            f64, // From how the presenter usually holds it.
	opening:                     f64, // Between the lips.
	blink_left, blink_right:     f64,
	jaw_open:                    f64,
	smile_left, smile_right:     f64,
	pucker, funnel:              f64,
}

// The shoulders, the elbows and the wrists, the left before the right.
Body :: [6]Landmark

Landmark :: struct {
	using position: vrm.Vector, // Y points down.
	visibility:     f64,
	screen:         [2]f64,
}

// Where the renderer finds the parts of the avatar that it treats in their own way.
View :: struct {
	eyes, neck, head: vrm.Vector,
	head_motion:      vrm.Matrix, // From where the head is to where it was.
	grip:             Grip, // Of the drink in the right hand.
	cap:              Grip, // Of the bottle whose cap would be in the left hand.
	sleeves:          [vrm.Side]Sleeve,
}

Puppet :: struct {
	front:             f64, // Along Z.
	eyes, throat:      vrm.Vector, // From the head and the neck.
	stance:            Stance,
	grasps:            [vrm.Side]Grasp, // Of a drink in the right hand, and of its cap in the left.
	pinch:             Grasp,
	limbs:             [vrm.Side]Limb,
	is_cut:            bool, // Whether the avatar has jumped here. Set it whenever it does.
	previous_head:     vrm.Matrix,
	using performance: Performance,
}

// Follows the presenter, and starts over with each stream.
@(private)
Performance :: struct {
	is_active:                             bool,
	gaze:                                  Gaze,
	arms:                                  [vrm.Side]Arm,
	weights:                               [vrm.Preset]f64,
	pitch, yaw, roll, twist, lean, follow: f64,
}

@(private)
Arm :: struct {
	joints: [2]Arm_Joint, // Of the upper and the lower arm.
	hand:   Hand_Rig,
}

@(private)
Arm_Joint :: struct {
	rotation:   vrm.Quaternion,
	is_visible: bool,
	lost:       f64, // For how long.
	weight:     f64,
}

puppet_init :: proc(p: ^Puppet, m: ^vrm.Model) {
	front: f64 = -1 if m.faces_back else 1
	p^ = {front = front, is_cut = true, throat = vrm.Vector{0, .016, front * .028} / m.scale}
	// Normalized eye pivots can sit well behind the eye surface. Keep the
	// focus in front of the head pivot, including on rigs without eye bones.
	p.eyes = {0, .055 / m.scale, 0}
	if m.present >= {.Left_Eye, .Right_Eye} {
		p.eyes = (m.rests[.Left_Eye] + m.rests[.Right_Eye]) / 2
	}
	p.eyes.z = front * max(.065 / m.scale, front * p.eyes.z)
	p.stance = stance_of(p, m)
	p.grasps = {
		.Left  = grasp_of(p, m, .Left, CAP_RADIUS / m.scale),
		.Right = grasp_of(p, m, .Right, vending.DRINK_RADIUS / m.scale),
	}
	p.pinch = grasp_of(p, m, .Right, .011 / m.scale)
	for &limb, side in p.limbs {
		limb = limb_init(m, side)
	}
	performance_init(&p.performance)
}

@(private)
performance_init :: proc(p: ^Performance) {
	p^ = {}
	for &arm in p.arms {
		arm.hand.palm = 1
		for &joint in arm.hand.joints {
			joint.target = 1
		}
	}
}

// Move the avatar by a frame. `stream` is nil without one.
@(require_results)
advance :: proc(p: ^Puppet, m: ^vrm.Model, motion: Motion, stream: ^Stream) -> (view: View) {
	player := vrm.transform_matrix({motion.position, vrm.turn(0, motion.yaw, 0), 1})
	base := player * m.scene
	gait(p, m, motion, 0 if stream == nil else stream.blend)
	if stream != nil {
		perform(p, m, stream^, base, motion.dt, motion.steps.weight)
	} else if p.is_active {
		gaze_reset(&p.gaze, m)
		for &expression in m.expressions {
			expression.weight = 0
		}
		performance_init(&p.performance)
	}
	if motion.fly.reach > 0 {
		view.sleeves = zip_sleeves(p, m, motion.fly, player, base)
	} else {
		hold(p, m, motion.hold, base)
	}
	vrm.animate(m, player, motion.dt, p.is_cut)

	head := vrm.bone_world(m, .Head, base)
	view.eyes = vrm.transform_point(head, p.eyes)
	view.neck = {0, -100, 0}
	if .Neck in m.present {
		view.neck = vrm.transform_point(vrm.bone_world(m, .Neck, base), p.throat)
	}
	view.head = math.lerp(vrm.position_of(head), view.eyes, .4)
	view.head_motion = 1 if p.is_cut else p.previous_head * linalg.matrix4_inverse(head)
	view.grip = grip_of(p, m, .Right, GRIP, base)
	view.cap = grip_of(p, m, .Left, CAP_GRIP, base)
	if motion.fly.reach == 0 {
		view.sleeves = sleeves_of(p, m, motion.hold, base)
	}
	p.previous_head = head
	p.is_cut = false
	return
}

@(private, require_results)
damp :: proc "contextless" (value, target, rate, dt: f64) -> f64 {
	return math.lerp(value, target, 1 - math.exp(-rate * dt))
}

@(private, require_results)
twisted :: proc "contextless" (x, y, z: f64) -> vrm.Quaternion {
	return linalg.quaternion_from_euler_angles_f64(x, y, z, .XYZ)
}

@(private, require_results)
between :: proc "contextless" (from, to: vrm.Vector) -> vrm.Quaternion {
	return linalg.quaternion_between_two_vector3_f64(from, to)
}

@(private, require_results)
angle_between :: proc "contextless" (a, b: vrm.Quaternion) -> f64 {
	return 2 * math.acos(min(abs(linalg.dot(a, b)), 1))
}

// Stay still within the noise floor, then catch up faster on deliberate turns.
@(private, require_results)
stabilize :: proc(value, target, noise, rate, dt: f64) -> f64 {
	gap := abs(target - value)
	gain := math.smoothstep(noise, noise * 4, gap)
	return damp(value, target, rate * gain * (.45 + .55 * math.smoothstep(f64(.05), .32, gap)), dt)
}

@(private)
perform :: proc(p: ^Puppet, m: ^vrm.Model, stream: Stream, base: vrm.Matrix, dt, walk: f64) {
	influence := math.smoothstep(f64(.38), 1, stream.blend)
	// Gait has already posed these bones for this frame. Blend from that
	// moving pose while entering or leaving capture, including on a reversal.
	tracked := bit_set[vrm.Bone]{.Spine, .Head, .Left_Upper_Arm, .Left_Lower_Arm, .Right_Upper_Arm, .Right_Lower_Arm}
	walked := m.pose
	face: Face
	if stream.face != nil {
		face = stream.face^
	}
	p.pitch = stabilize(p.pitch, clamp(face.pitch, -.55, .48), .009, 18, dt)
	p.yaw = stabilize(p.yaw, clamp(face.yaw, -1.1, 1.1), .01, 18, dt)
	p.roll = stabilize(p.roll, clamp(face.roll, -.7, .7), .009, 18, dt)
	twist, motion := perform_body(p, m, stream, base, dt, influence, walk)
	gaze_aim(p, m, base, stream.lens, dt, p.yaw, p.pitch, p.roll, twist, p.lean, motion)
	if influence < 1 {
		for bone in tracked {
			m.pose[bone] = linalg.quaternion_slerp_f64(m.pose[bone], walked[bone], 1 - influence)
		}
		m.pose[.Neck] = linalg.quaternion_slerp_f64(m.pose[.Neck], 1, 1 - influence)
	}
	perform_face(p, m, stream.face, dt)
	p.is_active = true
}

// Returns how far the chest is turned, and the turn that the stride adds to it.
@(private, require_results)
perform_body :: proc(p: ^Puppet, m: ^vrm.Model, stream: Stream, base: vrm.Matrix, dt, influence, walk: f64) -> (twist: f64, motion: vrm.Quaternion) {
	body, front := stream.body, p.front
	// Mirror the camera.
	turn, tilt := p.yaw * .22, p.roll * .25
	if body != nil {
		a, b := body[0], body[1]
		if min(a.visibility, b.visibility) > .6 && a.x > b.x {
			turn = math.atan2(b.z - a.z, a.x - b.x)
			tilt = math.atan2(a.y - b.y, a.x - b.x)
		}
	}
	p.twist = stabilize(p.twist, clamp(.8 * turn, -.62, .62), .025, 8, dt)
	p.lean = stabilize(p.lean, clamp(.82 * tilt, -.26, .26), .015, 9, dt)
	// Let the shoulders trail the head. Fade out behind the avatar so
	// crossing the rear of the orbit never flips the torso.
	to_lens := vrm.transform_point(linalg.matrix4_inverse(base), stream.lens)
	angle := math.atan2(to_lens.x * front, to_lens.z * front)
	assist := .29 * math.sin(angle) * (1 - math.smoothstep(f64(1.55), 2.55, abs(angle)))
	p.follow = damp(p.follow, assist, 5, dt)
	// Solve the captured gestures in the presenter's frame. The gait and
	// camera turn should carry the arms, not be cancelled by the solver.
	captured := vrm.turn(0, p.twist, p.lean * front)
	matched := match_hands(stream.hands, body)
	for &arm, side in p.arms {
		sign: f64 = 1 if side == .Left else -1
		axis := vrm.Vector{sign * front, 0, 0}
		hand, has_hand := hand_sample(&arm.hand, matched[side], sign, front, dt).?
		parent := captured
		first := 1 if side == .Left else 0
		// Keep a raised forearm in control even when the upper arm is down.
		lowered: f64
		if body != nil && !has_hand {
			shoulder, elbow, wrist := body[first], body[first + 2], body[first + 4]
			if wrist.visibility < .5 || wrist.y > elbow.y {
				lowered = math.smoothstep(f64(.13), .24, elbow.y - shoulder.y)
			}
		}
		for &joint, i in arm.joints {
			bone := vrm.sided(.Left_Upper_Arm if i == 0 else .Left_Lower_Arm, side)
			from, to: Landmark
			if body != nil {
				from, to = body[first + 2 * i], body[first + 2 * i + 2]
			}
			target := m.pose[bone]
			// Hysteresis and a short grace period prevent flicker at the crop.
			confidence := min(from.visibility, to.visibility)
			if confidence > (.49 if joint.is_visible else .68) {
				joint.is_visible = true
				joint.lost = 0
			} else {
				joint.lost += dt
				if joint.lost > .13 {
					joint.is_visible = false
				}
			}
			delta: vrm.Vector
			if joint.is_visible && confidence > .49 {
				delta = (from.position - to.position) * {front, 1, front}
			} else if joint.is_visible {
				target = joint.rotation
			} else if has_hand {
				// A seated presenter may show a hand while the elbow is below
				// frame. Keep it near the torso and lift the forearm into view.
				if i == 0 {
					delta = {axis.x * .36, -.82, .44 * front}
				} else {
					delta = {(.5 - hand.x) * 2 * front - axis.x * .56, clamp(1.5 - 1.55 * hand.y, .08, 1), .36 * front}
				}
			}
			if linalg.length2(delta) > .001 {
				target = between(axis, linalg.mul(conj(parent), linalg.normalize(delta)))
			}
			if joint.weight == 0 {
				joint.rotation = m.pose[bone]
			}
			error := angle_between(joint.rotation, target)
			rate := math.smoothstep(f64(.048), .19, error) * (4 + 7 * math.smoothstep(f64(.12), .62, error))
			if joint.is_visible || has_hand {
				joint.rotation = linalg.quaternion_slerp_f64(joint.rotation, target, 1 - math.exp(-dt * rate))
			}
			// Use the filtered capture as the next joint's reference, before
			// blending in the stride. Otherwise the elbow fights the arm swing.
			parent *= joint.rotation
			// A relaxed arm swings with the stride. A raised hand keeps the
			// gesture, and an untracked arm uses the gait without filter lag.
			amount := 1 - .78 * lowered * walk if joint.is_visible || has_hand else 0
			joint.weight = damp(joint.weight, amount, 13, dt)
			if joint.weight < .001 {
				joint.weight = 0
			}
			m.pose[bone] = linalg.quaternion_slerp_f64(m.pose[bone], joint.rotation, joint.weight)
		}
		hand_apply(&arm.hand, m, side, has_hand, parent, dt, influence)
	}
	// Add tracking to the existing pelvis-relative gait. Express the stride
	// rotation in the tracked chest frame for independent head stabilization.
	twist = clamp(p.twist + p.follow, -.76, .76)
	chest := vrm.turn(0, twist, p.lean * front)
	m.pose[.Spine] = m.pose[.Spine] * chest
	motion = linalg.quaternion_slerp_f64(conj(chest) * m.pose[.Hips] * m.pose[.Spine], 1, .18)
	return
}

@(private)
perform_face :: proc(p: ^Puppet, m: ^vrm.Model, face: ^Face, dt: f64) {
	blend :: proc(p: ^Puppet, m: ^vrm.Model, preset: vrm.Preset, target, dt: f64) {
		p.weights[preset] = damp(p.weights[preset], target, 32, dt)
		vrm.expression_set(m, preset, p.weights[preset])
	}
	s := face^ if face != nil else {}
	left, right := m.expressions[.Blink].weight, m.expressions[.Blink].weight
	if face != nil {
		left = math.smoothstep(f64(.28), .68, s.blink_right)
		right = math.smoothstep(f64(.28), .68, s.blink_left)
	}
	if m.expressions[.Blink_Left].exists && m.expressions[.Blink_Right].exists {
		vrm.expression_set(m, .Blink, 0)
		blend(p, m, .Blink_Left, left, dt)
		blend(p, m, .Blink_Right, right, dt)
	} else {
		blend(p, m, .Blink, (left + right) / 2, dt)
	}

	// Lip separation responds to quiet speech. Keep the vowel weights
	// normalized so a wide smile doesn't open the jaw twice.
	open := clamp(max(s.opening * 2.7, s.jaw_open * 1.9) - .045, 0, 1) * math.smoothstep(f64(.01), .06, s.opening)
	smile := math.smoothstep(f64(.18), .95, (s.smile_left + s.smile_right) * .5)
	round := math.smoothstep(f64(.12), .7, max(s.pucker, s.funnel))
	wide := open * smile * (1 - round) * .6
	rounded := open * round
	oh := rounded * math.smoothstep(f64(.3), .9, open)
	ih := wide * (1 - math.smoothstep(f64(.2), .7, open))
	vowels := #partial [vrm.Preset]f64{.Ih = ih, .Ee = wide - ih, .Ou = rounded - oh, .Oh = oh}
	aa := open
	for preset in ([?]vrm.Preset{.Ih, .Ee, .Ou, .Oh}) {
		if m.expressions[preset].exists {
			blend(p, m, preset, vowels[preset], dt)
			aa -= vowels[preset]
		}
	}
	blend(p, m, .Aa, max(0, aa), dt)
	blend(p, m, .Happy, .32 * smile * (1 - .65 * open), dt)
}
