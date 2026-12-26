#+build !js
package puppet

import "core:math"
import "core:math/linalg"
import "core:testing"

import "../vrm"

// A figure with the bones that a VRM must have, each a node of its own.
@(private = "file")
stick_figure :: proc(m: ^vrm.Model) {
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
