#+build !js
package puppet

import "core:math"
import "core:math/linalg"
import "core:testing"

import "../../benches"
import "../vrm"

// A figure with the bones that a VRM must have, each a node of its own.
// One that faces back is turned around in its own space, as in VRM 0.
@(private = "file")
stick_figure :: proc(m: ^vrm.Model, faces_back := false) {
	context.allocator = context.temp_allocator
	Joint :: struct {
		bone, above: vrm.Bone,
		offset:      vrm.Vector,
	}
	joints := [?]Joint{
		{.Hips, .Hips, {0, .9, 0}},
		{.Spine, .Hips, {0, .1, 0}},
		{.Head, .Spine, {0, .45, 0}},
		{.Left_Upper_Leg, .Hips, {.09, -.05, 0}},
		{.Left_Lower_Leg, .Left_Upper_Leg, {0, -.4, .01}},
		{.Left_Foot, .Left_Lower_Leg, {0, -.38, -.01}},
		{.Right_Upper_Leg, .Hips, {-.09, -.05, 0}},
		{.Right_Lower_Leg, .Right_Upper_Leg, {0, -.4, .01}},
		{.Right_Foot, .Right_Lower_Leg, {0, -.38, -.01}},
		{.Left_Upper_Arm, .Spine, {.15, .35, 0}},
		{.Left_Lower_Arm, .Left_Upper_Arm, {.25, 0, 0}},
		{.Left_Hand, .Left_Lower_Arm, {.22, 0, 0}},
		{.Right_Upper_Arm, .Spine, {-.15, .35, 0}},
		{.Right_Lower_Arm, .Right_Upper_Arm, {-.25, 0, 0}},
		{.Right_Hand, .Right_Lower_Arm, {-.22, 0, 0}},
	}
	m.parents = make([]int, len(joints))
	m.ends = make([]int, len(joints))
	m.locals = make([]vrm.Transform, len(joints))
	m.worlds = make([]vrm.Matrix, len(joints))
	m.springs.is_spring = make([]bool, len(joints))
	m.scene = 1
	m.scale = 1
	places: [vrm.Bone]int
	for joint, i in joints {
		places[joint.bone] = i
		m.present += {joint.bone}
		m.bone_nodes[joint.bone] = i
		m.parents[i] = vrm.NONE if i == 0 else places[joint.above]
		m.locals[i] = {joint.offset, 1, 1}
		for above := i; above != vrm.NONE; above = m.parents[above] {
			m.ends[above] = i + 1
		}
	}
	vrm.humanoid_init(m)
	if faces_back {
		m.faces_back = true
		for &rest in m.rests {
			rest.xz *= -1
		}
		for &local in m.locals {
			local.position.xz *= -1
		}
		m.hips.xz *= -1
	}
}

@(test)
standing_feet_stay_on_the_ground :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)
	m: vrm.Model
	stick_figure(&m)
	p: Puppet
	puppet_init(&p, &m)
	for frame in 0 ..< 240 {
		time := f64(frame) / 60
		motion := Motion{time = time, dt = 1. / 60, crouch = .5 + .5 * math.sin(time), steps = {forward = 1}}
		_ = advance(&p, &m, motion, nil)
		for foot in ([?]vrm.Bone{.Left_Foot, .Right_Foot}) {
			height := vrm.position_of(m.worlds[m.bone_nodes[foot]]).y
			testing.expectf(t, abs(height - .07) < .004, "%v is at %v", foot, height)
		}
	}
}

// A foot that carries the weight must not slide while the player moves on over it.
@(test)
walking_feet_do_not_slide :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)
	STRIDE :: .7
	m: vrm.Model
	stick_figure(&m)
	p: Puppet
	puppet_init(&p, &m)
	last: vrm.Vector
	carried := 0
	for frame in 0 ..< 300 {
		cycle := f64(frame) * .05
		motion := Motion{
			time = f64(frame) / 60, dt = 1. / 60, position = {0, 0, cycle / math.PI * STRIDE},
			steps = {cycle = cycle, stride = STRIDE, weight = 1, forward = 1},
		}
		_ = advance(&p, &m, motion, nil)
		foot := vrm.position_of(m.worlds[m.bone_nodes[.Left_Foot]])
		phase := math.mod(cycle / math.PI, 2)
		// Flat on the ground, between landing and pushing off.
		if phase > .3 && phase < .6 {
			if carried > 0 {
				testing.expectf(t, linalg.length(foot - last) < .0004, "slid by %v at %v", foot - last, phase)
			}
			carried += 1
		} else {
			carried = 0
		}
		last = foot
	}
}

@(test)
hands_are_matched_across_the_body :: proc(t: ^testing.T) {
	body: Body
	body[4] = {visibility = 1, screen = {.2, .5}}
	body[5] = {visibility = 1, screen = {.8, .5}}
	// The tracker mistakes both for the other.
	hands := [?]Hand{{is_left = false, score = .9, x = .22, y = .5}, {is_left = true, score = .9, x = .78, y = .5}}
	matched := match_hands(hands[:], &body)
	// The avatar is a mirror: its left is the presenter's right.
	testing.expect_value(t, matched[.Left].?.x, .78)
	testing.expect_value(t, matched[.Right].?.x, .22)
}

// Whatever the stride does, a raised drink stands almost upright before the chest, and its top
// meets the lips while its bottom is lifted.
@(test)
a_drink_reaches_the_mouth :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)
	TOP :: .2
	for turned in ([?]bool{false, true}) {
		m: vrm.Model
		stick_figure(&m, turned)
		p: Puppet
		puppet_init(&p, &m)
		ahead := vrm.Vector{0, 0, p.front}
		for frame in 0 ..< 120 {
			motion := Motion{time = f64(frame) / 60, dt = 1. / 60, steps = {cycle = f64(frame) * .1, stride = .7, weight = 1, forward = 1}}
			motion.hold = {raised = 1, above = TOP - GRIP}
			held := advance(&p, &m, motion, nil)
			up := linalg.mul(held.grip.rotation, vrm.Vector{0, 1, 0})
			testing.expectf(t, up.y > .97, "held along %v", up)
			testing.expectf(t, linalg.dot(held.grip.position - held.eyes, ahead) > .1, "held at %v", held.grip.position)
			testing.expect(t, held.grip.position.y < held.eyes.y - .2)

			motion.hold.sipping = 1
			drunk := advance(&p, &m, motion, nil)
			up = linalg.mul(drunk.grip.rotation, vrm.Vector{0, 1, 0})
			top := drunk.grip.position + up * TOP
			testing.expectf(t, linalg.length(top - drunk.eyes - {0, -.062, 0}) < .08, "%v away from the eyes", top - drunk.eyes)
			testing.expectf(t, up.y < 0 && linalg.dot(up, ahead) < -.8, "drunk along %v", up)
		}
	}
}

// Whatever the body does and wherever it faces, the hands are where the player looks.
@(test)
the_player_sees_their_hands :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)
	for turned in ([?]bool{false, true}) {
		m: vrm.Model
		stick_figure(&m, turned)
		p: Puppet
		puppet_init(&p, &m)
		for frame in 0 ..< 120 {
			angle := f64(frame) * .1
			lens := vrm.transform_matrix({{3, 1.5, -7}, vrm.turn(0, 2.1 * angle, 0) * vrm.turn(.4 * math.sin(angle), 0, 0), 1})
			ahead := vrm.transform_point(lens, {.1, 0, -.45})
			motion := Motion{
				time = f64(frame) / 60, dt = 1. / 60, position = {3, 0, -7}, yaw = angle,
				steps = {cycle = angle, stride = .7, weight = 1, forward = 1},
				hold = {raised = 1, touching = 1, button = ahead, above = .11, inside = 1, lens = lens, side = .2},
			}
			view := advance(&p, &m, motion, nil)
			drink := vrm.transform_point(view.sleeves[.Right].to_lens, view.grip.position)
			testing.expectf(t, linalg.length(drink - {.2, -.29, -.46}) < .03, "holds it at %v", drink)
			hand := view.sleeves[.Left].to_lens * vrm.bone_world(&m, .Left_Hand, m.base)
			tip := vrm.transform_point(hand, {p.front * (REACH_OF_PALM + REACH_OF_TIP), 0, 0})
			testing.expectf(t, linalg.length(tip - {.1, 0, -.45}) < .02, "touches %v", tip)
			testing.expect(t, view.sleeves[.Left].is_shown && view.sleeves[.Right].is_shown)
		}
		view := advance(&p, &m, {dt = 1. / 60, steps = {forward = 1}}, nil)
		testing.expect(t, !view.sleeves[.Left].is_shown && !view.sleeves[.Right].is_shown)
	}
}

// The hips end on the cushion and the feet stay on the ground before it, all the way down.
@(test)
whoever_sits_has_a_seat_and_the_ground_under_them :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)
	for turned in ([?]bool{false, true}) {
		m: vrm.Model
		stick_figure(&m, turned)
		p: Puppet
		puppet_init(&p, &m)
		last: f64 = 10
		for frame in 0 ..= 60 {
			seated := f64(frame) / 60
			_ = advance(&p, &m, Motion{time = f64(frame) / 60, dt = 1. / 60, seated = seated, steps = {forward = 1}}, nil)
			at :: proc(m: ^vrm.Model, bone: vrm.Bone) -> vrm.Vector {
				return vrm.position_of(m.worlds[m.bone_nodes[bone]])
			}
			for foot in ([?]vrm.Bone{.Left_Foot, .Right_Foot}) {
				testing.expectf(t, abs(at(&m, foot).y - .07) < .012, "%v is at %v, %v down", foot, at(&m, foot), seated)
			}
			hips := at(&m, .Hips)
			testing.expect(t, hips.y < last + 1e-9)
			last = hips.y
			if seated == 1 {
				ahead := p.front
				testing.expectf(t, abs(hips.y - benches.CUSHION - .085) < .02 && abs(ahead * hips.z + benches.BACK) < .02, "%v", hips)
				for knee in ([?]vrm.Bone{.Left_Lower_Leg, .Right_Lower_Leg}) {
					// Thighs lie on the seat, and shins stand before it.
					testing.expectf(t, abs(at(&m, knee).y - hips.y) < .1 && ahead * at(&m, knee).z > -.25, "%v is at %v", knee, at(&m, knee))
				}
				for side in vrm.Side {
					hand := at(&m, vrm.sided(.Left_Hand, side))
					hip, knee := at(&m, vrm.sided(.Left_Upper_Leg, side)), at(&m, vrm.sided(.Left_Lower_Leg, side))
					above := hand.y - math.lerp(hip.y, knee.y, (hand.z - hip.z) / (knee.z - hip.z))
					testing.expectf(t, above > .07 && above < .18 && abs(hand.x - hip.x) < .08, "%v hand at %v, %v over the thigh", side, hand, above)
				}
			}
		}
	}
}

// Bent down, the hand closes around a drink in the tray, and the head stays before the machine.
@(test)
the_hand_gets_into_the_tray :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)
	AWAY, FRONT :: .44, .37 // From the player to the drink and to the machine, as in sim/purchase.odin.
	for turned in ([?]bool{false, true}) {
		m: vrm.Model
		stick_figure(&m, turned)
		p: Puppet
		puppet_init(&p, &m)
		tray := vrm.Vector{-.16 * p.front, .355, AWAY * p.front}
		for frame in 0 ..= 60 {
			reaching := f64(frame) / 60
			v := advance(&p, &m, Motion{time = reaching, dt = 1. / 60, crouch = 1, hold = {reaching = reaching, tray = tray}, steps = {forward = 1}}, nil)
			testing.expectf(t, p.front * v.eyes.z < FRONT - .03, "the eyes are at %v", v.eyes)
			for foot in ([?]vrm.Bone{.Left_Foot, .Right_Foot}) {
				height := vrm.position_of(m.worlds[m.bone_nodes[foot]]).y
				testing.expectf(t, abs(height - .07) < .012, "%v is at %v", foot, height)
			}
			if frame == 60 {
				up := linalg.mul(v.grip.rotation, vrm.Vector{0, 1, 0})
				around := v.grip.position + GRIP * up
				testing.expectf(t, linalg.distance(around, tray) < .02, "%v from the drink", around - tray)
				testing.expectf(t, up.x * p.front > .9, "it is held along %v", up)
			}
		}
	}
}

// The same for what stands on the ground or on a bench. The hand comes from the side.
@(test)
the_hand_gets_to_what_is_left :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)
	for at in ([?][2]f64{{0, .46}, {benches.CUSHION, .56}}) { // How high, and how far from the player.
		for turned in ([?]bool{false, true}) {
			m: vrm.Model
			stick_figure(&m, turned)
			p: Puppet
			puppet_init(&p, &m)
			tray := vrm.Vector{-.16 * p.front, at[0] + GRIP, at[1] * p.front}
			for frame in 0 ..= 60 {
				reaching := f64(frame) / 60
				v := advance(&p, &m, Motion{time = reaching, dt = 1. / 60, crouch = 1, hold = {reaching = reaching, tray = tray, stands = true}, steps = {forward = 1}}, nil)
				for foot in ([?]vrm.Bone{.Left_Foot, .Right_Foot}) {
					height := vrm.position_of(m.worlds[m.bone_nodes[foot]]).y
					testing.expectf(t, abs(height - .07) < .012, "%v is at %v", foot, height)
				}
				if frame == 60 {
					up := linalg.mul(v.grip.rotation, vrm.Vector{0, 1, 0})
					around := v.grip.position + GRIP * up
					testing.expectf(t, linalg.distance(around, tray) < .02, "%v from the drink at %v", around - tray, at)
					testing.expectf(t, up.y > .85, "it is held along %v", up)
				}
			}
		}
	}
}

// Both hands meet before the hips, inside the reach of the arms.
@(test)
hands_come_together_in_front :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)
	for turned in ([?]bool{false, true}) {
		m: vrm.Model
		stick_figure(&m, turned)
		p: Puppet
		puppet_init(&p, &m)
		_ = advance(&p, &m, Motion{dt = 1. / 60, relieved = 1, steps = {forward = 1}}, nil)
		at :: proc(m: ^vrm.Model, bone: vrm.Bone) -> vrm.Vector {
			return vrm.position_of(m.worlds[m.bone_nodes[bone]])
		}
		hips, left, right := at(&m, .Hips), at(&m, .Left_Hand), at(&m, .Right_Hand)
		for hand in ([?]vrm.Vector{left, right}) {
			ahead := p.front * (hand.z - hips.z)
			testing.expectf(t, ahead > .08 && ahead < .3 && abs(hand.y - hips.y) < .15, "%v before %v", hand, hips)
		}
		testing.expectf(t, abs(left.x - right.x) > .03 && abs(left.x - right.x) < .22, "%v and %v", left, right)
	}
}
