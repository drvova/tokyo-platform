package puppet

import "core:math"
import "core:math/linalg"

import "../vrm"

// Turns the head and the eyes towards the lens, on top of what the presenter does.
@(private)
Gaze :: struct {
	turn, nod, tilt:    f64,
	eye_yaw, eye_pitch: f64,
}

// Preserve small turns, then ease into the limit rather than hitting a stop.
@(private, require_results)
soften :: proc(angle, limit: f64) -> f64 {
	knee := limit * .65
	if abs(angle) <= knee {
		return angle
	}
	range := limit - knee
	return math.sign(angle) * (knee + range * math.tanh((abs(angle) - knee) / range))
}

@(private)
gaze_reset :: proc(g: ^Gaze, m: ^vrm.Model) {
	g^ = {}
	m.pose[.Neck] = 1
	m.look.yaw = 0
	m.look.pitch = 0
}

// The angles to a point as seen from the eyes.
@(private, require_results)
bearings :: proc(offset: vrm.Vector, front: f64) -> (azimuth, elevation: f64) {
	return math.atan2(front * offset.x, front * offset.z), -math.atan2(offset.y, math.hypot(offset.x, offset.z))
}

@(private)
gaze_aim :: proc(p: ^Puppet, m: ^vrm.Model, base: vrm.Matrix, lens: vrm.Vector, dt, yaw, pitch, roll, twist, lean: f64, motion: vrm.Quaternion) {
	g := &p.gaze
	// Work in the upper body's frame, before this frame's neck rotation.
	// The actual lens position includes zoom, walking and obstacle avoidance.
	m.pose[.Neck] = 1
	offset := vrm.transform_point(linalg.matrix4_inverse(vrm.bone_parent_world(m, .Head, base)), lens) - m.rests[.Head]
	// Dampen deliberate turns separately from the rhythmic chest rotation.
	// Counter the latter directly so gaze does not lag a step behind.
	offset = linalg.mul(motion, offset)
	offset.y -= p.eyes.y
	azimuth, elevation := bearings(offset, p.front)
	follow := (1 - math.smoothstep(f64(1.2), 2.15, abs(azimuth))) * (1 - math.smoothstep(f64(.75), 1.35, abs(elevation)))

	// At the side, release eye contact gradually. Behind the avatar the
	// camera has no influence, including at the +/- pi angle discontinuity.
	y := math.lerp(yaw - twist, azimuth * .91 + yaw * .55, follow)
	x := math.lerp(pitch, elevation * .8 + pitch * .68, follow)
	ry := soften(y, .92)
	rx := soften(x, .48 if x < 0 else .35)
	scale := 1 / max(1, math.hypot(ry / .98, rx / .53))
	g.turn = damp(g.turn, ry * scale, 10, dt)
	g.nod = damp(g.nod, rx * scale, 12, dt)
	g.tilt = damp(g.tilt, soften(roll - lean, .44), 16, dt)
	// Yield to the neck's range of motion when looking far to the side.
	limit := max(abs(g.turn) / .92, abs(g.nod) / (.48 if g.nod < 0 else .35), abs(g.tilt) / .44)
	counter := linalg.quaternion_slerp_f64(1, motion, 1 - math.smoothstep(f64(.45), .95, limit))
	rotation := conj(counter) * vrm.turn(g.nod * p.front, g.turn, g.tilt * p.front)
	if .Neck in m.present {
		m.pose[.Neck] = linalg.quaternion_slerp_f64(1, rotation, .35)
		m.pose[.Head] = linalg.quaternion_slerp_f64(1, rotation, .65)
	} else {
		m.pose[.Head] = rotation
	}

	if m.look.kind == .None {
		return
	}
	// Only the angle left after the head turn belongs to the eyes.
	horizontal, vertical := bearings(vrm.transform_point(linalg.matrix4_inverse(vrm.bone_world(m, .Head, base)), lens) - p.eyes, p.front)
	// Fade after limiting the angles so a distant side view doesn't keep
	// the pupils pinned to the corners. Share one budget for diagonal looks.
	h := soften(math.to_degrees(horizontal), 8)
	v := soften(math.to_degrees(vertical) * .8, 5)
	contact := follow * (1 - math.smoothstep(f64(.52), 1.15, math.hypot(horizontal, vertical)))
	gaze := contact / max(1, math.hypot(h / 8, v / 5))
	g.eye_yaw = damp(g.eye_yaw, h * gaze, 24, dt)
	g.eye_pitch = damp(g.eye_pitch, v * gaze, 24, dt)
	look := &m.look
	#partial switch look.kind {
	case .Bones:
		// VRM bone maps convert input degrees into a usually much smaller
		// range. Respect the narrower eye and keep both away from the stops.
		vertical_range := look.down if g.eye_pitch < 0 else look.up
		look.yaw = min(look.inner.limit, look.outer.limit) * soften(g.eye_yaw / max(1, look.inner.scale, look.outer.scale), .72)
		look.pitch = vertical_range.limit * soften(g.eye_pitch / max(1, vertical_range.scale), .62)
	case .Expressions:
		vertical_range := look.up if g.eye_pitch < 0 else look.down
		look.yaw = look.outer.limit * (g.eye_yaw / 20)
		look.pitch = vertical_range.limit * (g.eye_pitch / 16)
	}
}
