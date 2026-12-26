package vrm

import "core:math"
import "core:math/linalg"

// The left side comes in the same order as the right, and parents before children.
Bone :: enum {
	Hips,
	Spine,
	Chest,
	Upper_Chest,
	Neck,
	Head,
	Left_Eye,
	Right_Eye,
	Jaw,
	Left_Upper_Leg,
	Left_Lower_Leg,
	Left_Foot,
	Left_Toes,
	Left_Shoulder,
	Left_Upper_Arm,
	Left_Lower_Arm,
	Left_Hand,
	Left_Thumb_Metacarpal,
	Left_Thumb_Proximal,
	Left_Thumb_Distal,
	Left_Index_Proximal,
	Left_Index_Intermediate,
	Left_Index_Distal,
	Left_Middle_Proximal,
	Left_Middle_Intermediate,
	Left_Middle_Distal,
	Left_Ring_Proximal,
	Left_Ring_Intermediate,
	Left_Ring_Distal,
	Left_Little_Proximal,
	Left_Little_Intermediate,
	Left_Little_Distal,
	Right_Upper_Leg,
	Right_Lower_Leg,
	Right_Foot,
	Right_Toes,
	Right_Shoulder,
	Right_Upper_Arm,
	Right_Lower_Arm,
	Right_Hand,
	Right_Thumb_Metacarpal,
	Right_Thumb_Proximal,
	Right_Thumb_Distal,
	Right_Index_Proximal,
	Right_Index_Intermediate,
	Right_Index_Distal,
	Right_Middle_Proximal,
	Right_Middle_Intermediate,
	Right_Middle_Distal,
	Right_Ring_Proximal,
	Right_Ring_Intermediate,
	Right_Ring_Distal,
	Right_Little_Proximal,
	Right_Little_Intermediate,
	Right_Little_Distal,
}

Side :: enum {
	Left,
	Right,
}

// The bone on `side` that corresponds to one on the left.
@(require_results)
sided :: proc "contextless" (left: Bone, side: Side) -> Bone {
	return left if side == .Left else left + (.Right_Upper_Leg - .Left_Upper_Leg)
}

REQUIRED_BONES :: bit_set[Bone]{
	.Hips, .Spine, .Head,
	.Left_Upper_Leg, .Left_Lower_Leg, .Left_Foot,
	.Right_Upper_Leg, .Right_Lower_Leg, .Right_Foot,
	.Left_Upper_Arm, .Left_Lower_Arm, .Left_Hand,
	.Right_Upper_Arm, .Right_Lower_Arm, .Right_Hand,
}

// What each bone hangs from in a complete skeleton.
@(private, rodata)
bone_parents := #partial [Bone]Bone {
	.Spine                     = .Hips,
	.Chest                     = .Spine,
	.Upper_Chest               = .Chest,
	.Neck                      = .Upper_Chest,
	.Head                      = .Neck,
	.Left_Eye                  = .Head,
	.Right_Eye                 = .Head,
	.Jaw                       = .Head,
	.Left_Upper_Leg            = .Hips,
	.Left_Lower_Leg            = .Left_Upper_Leg,
	.Left_Foot                 = .Left_Lower_Leg,
	.Left_Toes                 = .Left_Foot,
	.Left_Shoulder             = .Upper_Chest,
	.Left_Upper_Arm            = .Left_Shoulder,
	.Left_Lower_Arm            = .Left_Upper_Arm,
	.Left_Hand                 = .Left_Lower_Arm,
	.Left_Thumb_Metacarpal     = .Left_Hand,
	.Left_Thumb_Proximal       = .Left_Thumb_Metacarpal,
	.Left_Thumb_Distal         = .Left_Thumb_Proximal,
	.Left_Index_Proximal       = .Left_Hand,
	.Left_Index_Intermediate   = .Left_Index_Proximal,
	.Left_Index_Distal         = .Left_Index_Intermediate,
	.Left_Middle_Proximal      = .Left_Hand,
	.Left_Middle_Intermediate  = .Left_Middle_Proximal,
	.Left_Middle_Distal        = .Left_Middle_Intermediate,
	.Left_Ring_Proximal        = .Left_Hand,
	.Left_Ring_Intermediate    = .Left_Ring_Proximal,
	.Left_Ring_Distal          = .Left_Ring_Intermediate,
	.Left_Little_Proximal      = .Left_Hand,
	.Left_Little_Intermediate  = .Left_Little_Proximal,
	.Left_Little_Distal        = .Left_Little_Intermediate,
	.Right_Upper_Leg           = .Hips,
	.Right_Lower_Leg           = .Right_Upper_Leg,
	.Right_Foot                = .Right_Lower_Leg,
	.Right_Toes                = .Right_Foot,
	.Right_Shoulder            = .Upper_Chest,
	.Right_Upper_Arm           = .Right_Shoulder,
	.Right_Lower_Arm           = .Right_Upper_Arm,
	.Right_Hand                = .Right_Lower_Arm,
	.Right_Thumb_Metacarpal    = .Right_Hand,
	.Right_Thumb_Proximal      = .Right_Thumb_Metacarpal,
	.Right_Thumb_Distal        = .Right_Thumb_Proximal,
	.Right_Index_Proximal      = .Right_Hand,
	.Right_Index_Intermediate  = .Right_Index_Proximal,
	.Right_Index_Distal        = .Right_Index_Intermediate,
	.Right_Middle_Proximal     = .Right_Hand,
	.Right_Middle_Intermediate = .Right_Middle_Proximal,
	.Right_Middle_Distal       = .Right_Middle_Intermediate,
	.Right_Ring_Proximal       = .Right_Hand,
	.Right_Ring_Intermediate   = .Right_Ring_Proximal,
	.Right_Ring_Distal         = .Right_Ring_Intermediate,
	.Right_Little_Proximal     = .Right_Hand,
	.Right_Little_Intermediate = .Right_Little_Proximal,
	.Right_Little_Distal       = .Right_Little_Intermediate,
}

// The skeleton that all avatars share. Its axes are those of the avatar whatever way the
// file's own bones are turned, so that at rest nothing in it is rotated.
Humanoid :: struct {
	present:         bit_set[Bone],
	pose:            [Bone]Quaternion, // Set these for bones that are not present too.
	hips:            Vector, // Where they are, in the avatar's own space.
	rests:           [Bone]Vector, // From the closest bone above that is present.
	bone_nodes:      [Bone]int,
	before, after:   [Bone]Quaternion, // Turn a pose into the rotation of a node.
	above_hips:      Matrix, // From the avatar's own space to where their node is placed.
}

@(private, require_results)
closest_above :: proc "contextless" (h: ^Humanoid, bone: Bone) -> (above: Bone, ok: bool) {
	above = bone
	for above != .Hips {
		above = bone_parents[above]
		if above in h.present {
			return above, true
		}
	}
	return
}

// Take the pose the file came in as the one at rest. `present` and `bone_nodes` are set.
humanoid_init :: proc(m: ^Model) {
	m.base = 1
	update_worlds(m)
	for &rotation in m.pose {
		rotation = 1
	}
	for bone in m.present {
		node := m.bone_nodes[bone]
		above := parent_world(m, node)
		m.rests[bone] = position_of(m.worlds[node])
		if parent, ok := closest_above(m, bone); ok {
			m.rests[bone] -= position_of(m.worlds[m.bone_nodes[parent]])
		}
		rotation := decompose(above).rotation
		m.before[bone] = conj(rotation)
		m.after[bone] = rotation * m.locals[node].rotation
	}
	m.above_hips = linalg.matrix4_inverse(parent_world(m, m.bone_nodes[.Hips]))
	m.hips = m.rests[.Hips]
}

@(private)
pose_apply :: proc(m: ^Model) {
	for bone in m.present {
		m.locals[m.bone_nodes[bone]].rotation = m.before[bone] * m.pose[bone] * m.after[bone]
	}
	m.locals[m.bone_nodes[.Hips]].position = transform_point(m.above_hips, m.hips)
}

// Where the shared skeleton has a bone, for an avatar standing at `base`.
@(require_results)
bone_world :: proc(m: ^Model, bone: Bone, base: Matrix) -> Matrix {
	above := base
	if parent, ok := closest_above(m, bone); ok {
		above = bone_world(m, parent, base)
	}
	return above * transform_matrix({m.hips if bone == .Hips else m.rests[bone], m.pose[bone], 1})
}

// What `bone_world` is relative to.
@(require_results)
bone_parent_world :: proc(m: ^Model, bone: Bone, base: Matrix) -> Matrix {
	parent, ok := closest_above(m, bone)
	return bone_world(m, parent, base) if ok else base
}

// How the avatar turns its eyes. Angles are in degrees, as in the file.
Look :: struct {
	kind:                     Look_Kind,
	yaw, pitch:               f64,
	inner, outer, down, up:   Look_Range,
}

Look_Kind :: enum {
	None,
	Bones,
	Expressions,
}

Look_Range :: struct {
	limit: f64, // Of the angle that goes in.
	scale: f64, // What comes out there.
}

@(private, require_results)
look_map :: proc "contextless" (range: Look_Range, angle: f64) -> f64 {
	return range.scale * math.saturate(angle / range.limit)
}

@(private)
look_apply :: proc(m: ^Model) {
	l := m.look
	switch l.kind {
	case .None:
	case .Bones:
		eye :: proc "contextless" (m: ^Model, left, right: Look_Range) -> Quaternion {
			l := m.look
			pitch := -look_map(l.down, -l.pitch) if l.pitch < 0 else look_map(l.up, l.pitch)
			yaw := -look_map(right, -l.yaw) if l.yaw < 0 else look_map(left, l.yaw)
			return turn(math.to_radians(-pitch if m.faces_back else pitch), math.to_radians(yaw), 0)
		}
		m.pose[.Left_Eye] = eye(m, l.outer, l.inner)
		m.pose[.Right_Eye] = eye(m, l.inner, l.outer)
	case .Expressions:
		expression_set(m, .Look_Up, look_map(l.up, -l.pitch) if l.pitch < 0 else 0)
		expression_set(m, .Look_Down, 0 if l.pitch < 0 else look_map(l.down, l.pitch))
		expression_set(m, .Look_Right, look_map(l.outer, -l.yaw) if l.yaw < 0 else 0)
		expression_set(m, .Look_Left, 0 if l.yaw < 0 else look_map(l.outer, l.yaw))
	}
}
