package puppet

import "core:math"
import "core:math/linalg"

import "../vrm"

// In metres from the waist, +Z towards the fixture. The shader and both
// hands follow this single path in either direction.
WAIST :: 1.02
Fly :: struct {
	reach, travel, grip: f64,
}

@(require_results)
pull_at :: proc(f: Fly) -> vrm.Vector {
	return {0, -.018 - f.travel, .161 + .5 * f.travel}
}

@(private, require_results)
zip_sleeves :: proc(p: ^Puppet, m: ^vrm.Model, f: Fly, player, base: vrm.Matrix) -> (sleeves: [vrm.Side]Sleeve) {
	away := 1 - math.smoothstep(0.0, .52, f.reach)
	to_model := linalg.matrix4_inverse(m.scene)
	for &sleeve, side in sleeves {
		inward, up, ahead := expand_values(axes_of(p, side))
		grasp := p.grasps[side]
		at := math.lerp(vrm.Vector{.09, -.07, .19}, vrm.Vector{0, -.12, .19}, f.grip)
		curl := .42 + .58 * f.grip
		if side == .Right {
			grasp = p.pinch
			at = pull_at(f) + vrm.Vector{-.11, .1, -.04} * math.smoothstep(.2, 1., f.grip)
			curl = 1 - .68 * f.grip
		}
		at.y += WAIST
		at.x += (.4 if side == .Left else -.4) * away
		at.z += .035 * away
		arm := vrm.sided(.Left_Upper_Arm, side)
		// Keep the open shoulder seams outside the downward-looking camera.
		shoulder := vrm.transform_point(to_model, {(.65 if side == .Left else -.65), 1.35, -.035})
		chest := vrm.decompose(vrm.bone_parent_world(m, arm, 1)).rotation
		to := Reach{
			point   = vrm.transform_point(to_model, at),
			fingers = linalg.normalize(inward - .45 * up + .42 * ahead),
			thumb   = up - .5 * ahead,
		}
		bones := [3]vrm.Bone{arm, vrm.sided(.Left_Lower_Arm, side), vrm.sided(.Left_Hand, side)}
		for turn, i in bend_arm(p, m, side, grasp.depth, shoulder, chest, to, 1) {
			m.pose[bones[i]] = turn
		}
		close_hand(m, side, grasp.joints, curl * (1 - away))
		// A short arm can run out of reach. Move the isolated sleeve as a
		// whole to keep the centre of its grip on the hardware.
		hand := vrm.bone_world(m, bones[2], base)
		out := -p.front if side == .Right else p.front
		center := vrm.transform_point(hand, {out * REACH_OF_PALM * arm_size(m, side), -grasp.depth, 0})
		sleeve.world_offset = vrm.transform_point(player, at) - center
		sleeve.is_shown = true
	}
	return
}
