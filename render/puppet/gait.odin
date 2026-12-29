package puppet

import "core:math"
import "core:math/linalg"

import "../../benches"
import "../vrm"

// Stride of the player, advanced by sim/steps.odin.
Steps :: struct {
	cycle, stride, weight, run, turn, pivot, direction, lateral, forward, heading: f64,
}

@(private)
Limb :: struct {
	sign:                  f64, // Left is positive.
	upper, lower:          f64, // How long the leg's bones are.
	thigh_axis, shin_axis: vrm.Vector,
	ankle:                 vrm.Vector, // At rest, from the hips.
	toe:                   f64, // How far it is in front of the ankle.
	height:                f64, // Of the ankle.
	plant:                 Foot_Plant,
}

@(private, require_results)
limb_init :: proc(m: ^vrm.Model, side: vrm.Side) -> (l: Limb) {
	thigh := m.rests[vrm.sided(.Left_Upper_Leg, side)]
	shin := m.rests[vrm.sided(.Left_Lower_Leg, side)]
	foot := m.rests[vrm.sided(.Left_Foot, side)]
	l.sign = 1 if side == .Left else -1
	l.upper = linalg.length(shin)
	l.lower = linalg.length(foot)
	l.thigh_axis = shin / l.upper
	l.shin_axis = foot / l.lower
	l.ankle = thigh + shin + foot
	size := limb_size(l)
	toes := vrm.sided(.Left_Toes, side)
	toe := m.rests[toes].z if toes in m.present else .13 * size
	l.toe = clamp(abs(toe) + .045 * size, .13 * size, .22 * size)
	l.height = clamp(m.rests[.Hips].y + l.ankle.y, .065 * size, .15 * size)
	return
}

// Relative to an ordinary adult, whose legs are 80 cm long.
@(private, require_results)
limb_size :: proc(l: Limb) -> f64 {
	return (l.upper + l.lower) / .8
}

// Solve in normalized avatar space. Neither the pelvis rotation nor its
// sideways travel should pull a planted foot away from its target.
@(private)
leg_solve :: proc(m: ^vrm.Model, l: Limb, front: f64, target: vrm.Vector, pitch, yaw, leg_yaw, tracking: f64) {
	side := vrm.Side.Left if l.sign > 0 else vrm.Side.Right
	thigh := vrm.sided(.Left_Upper_Leg, side)
	pelvis := m.pose[.Hips]
	hip := linalg.mul(pelvis, m.rests[thigh])
	// Solve in the leg's walking plane. Carry the turn through the thigh
	// and shin so the ankle doesn't have to absorb the entire twist.
	leg_frame := linalg.quaternion_angle_axis_f64(leg_yaw, {0, 1, 0})
	axis := linalg.mul(conj(leg_frame), target - hip)
	// Soften extension earlier on the trailing leg as the heel lifts.
	reach := l.upper + l.lower
	behind := -front * (target.x * math.sin(leg_yaw) + target.z * math.cos(leg_yaw)) / reach
	soft := (.015 + .047 * math.smoothstep(f64(.24), .5, behind)) * reach
	distance := max(linalg.length(axis), abs(l.upper - l.lower) + .0001)
	d := distance
	if distance > reach - soft {
		d = reach - soft * math.exp((reach - soft - distance) / soft)
	}
	axis = linalg.normalize0(axis)
	along := (l.upper * l.upper - l.lower * l.lower + d * d) / (2 * d)
	bend := math.sqrt(max(0, l.upper * l.upper - along * along))
	// Keep the bend in the sagittal plane even with the heel tucked up.
	// Projecting a fixed pole along a folded leg amplifies sideways drift.
	pole := linalg.normalize0(vrm.Vector{0, axis.z * front, -axis.y * front})
	pole = linalg.mul(linalg.quaternion_angle_axis_f64(l.sign * tracking - .18 * math.sin(yaw - leg_yaw), axis), pole)
	knee := pole * bend + axis * along
	upper := leg_frame * between(l.thigh_axis, linalg.normalize0(knee))
	lower := leg_frame * between(l.shin_axis, linalg.normalize0(axis * d - knee))
	m.pose[thigh] = conj(pelvis) * upper
	m.pose[vrm.sided(.Left_Lower_Leg, side)] = conj(upper) * lower
	m.pose[vrm.sided(.Left_Foot, side)] = conj(lower) * vrm.turn(pitch * front, yaw, 0)
}

// Caches the sole's contact point before applying the heel/toe roll. During
// a turn the planted foot stays in station coordinates until it pushes off.
@(private)
Foot_Plant :: struct {
	world:       [2]f64, // Along X and Z.
	heading:     f64,
	is_grounded: bool,
	is_locked:   bool,
	x, z, yaw:   f64, // The correction, in the avatar's space.
}

// Returns how much of the correction applies.
@(private, require_results)
foot_plant :: proc(p: ^Foot_Plant, motion: Motion, scale, x, z, yaw, swing: f64) -> f64 {
	if motion.steps.weight == 0 && motion.steps.turn == 0 {
		p.is_locked = false
		p.x, p.z, p.yaw = 0, 0, 0
	}
	if swing > 0 {
		// Release the last correction gradually as the foot lifts.
		p.is_grounded = false
		p.is_locked = false
		return 1 - math.smoothstep(f64(0), .52, swing)
	}
	s, c := math.sincos(motion.yaw)
	if p.is_grounded && (abs(motion.steps.turn) > .055 || abs(motion.steps.heading) > .03) {
		p.is_locked = true
	}
	p.is_grounded = true
	if !p.is_locked {
		p.world = motion.position.xz + scale * [2]f64{x * c + z * s, z * c - x * s}
		p.heading = motion.yaw + yaw
		p.x, p.z, p.yaw = 0, 0, 0
		return 0
	}
	d := p.world - motion.position.xz
	// Limit reach when rapidly reversing input and let the sole pivot
	// rather than twisting the knee through the entire change of heading.
	limit := .28 / scale
	p.x = clamp((d.x * c - d.y * s) / scale - x, -limit, limit)
	p.z = clamp((d.y * c + d.x * s) / scale - z, -limit, limit)
	p.yaw = .4 * math.tanh((p.heading - motion.yaw - yaw) / .4)
	return 1
}

// How far a foot goes above or below the avatar's own height on stairs. It stands flat on a
// step, and clears their edges while it swings.
@(private, require_results)
footing :: proc(motion: Motion, scale, x, z, arc: f64) -> f64 {
	if motion.ground == nil || motion.position.y == 0 {
		return 0
	}
	EDGE :: .08
	s, c := math.sincos(motion.yaw)
	at := motion.position.xz + scale * [2]f64{x * c + z * s, z * c - x * s}
	step := motion.ground(at, motion.position.y) - motion.position.y
	return math.lerp(step, max(step, 0) + EDGE, arc) / scale
}

// Pose the whole avatar. `portrait` is how far it is into a stream.
@(private)
gait :: proc(p: ^Puppet, m: ^vrm.Model, motion: Motion, portrait: f64) {
	sin, cos :: math.sin, math.cos
	lerp :: math.lerp

	t := motion.time
	steps := motion.steps
	crouch := motion.crouch
	front := p.front
	size := limb_size(p.limbs[.Left])
	side := steps.lateral * steps.lateral
	stride := steps.stride / m.scale
	tps := 1 - portrait
	steer := tps * steps.turn
	pivoting := tps * steps.pivot
	travel := min(steps.weight / (1 - .58 * crouch), 1)
	walk := lerp(travel, 1, pivoting)
	drive := steps.run * walk
	run := drive * (1 - .68 * pivoting)
	idle := tps * (1 - walk) * (1 - crouch)
	breath := sin(1.62 * t + .22 * sin(.58 * t))
	balance := idle * math.tanh(1.8 * sin(.71 * t + .8) + .48 * sin(1.24 * t))
	// A single alternating gait in two parallel lanes. Shorten the
	// reach through a reversal while the legs turn under the chest.
	bearing := steps.heading * travel
	across, along := math.sincos(bearing)
	progress := steps.forward * along + steps.lateral * across
	sway := walk * sin(steps.cycle + .53 * run)
	hip_yaw := .29 * bearing
	twist := walk * progress * cos(steps.cycle + .61 * run)
	// Down to the tray of a machine, which an arm does not get to from a crouch alone.
	stoop := crouch * motion.hold.reaching * (1 - motion.hold.inside)
	// Farther down, to what stands on the ground.
	TRAY, GROUND :: .355, .085
	squat := stoop * clamp((TRAY - motion.hold.tray.y) / (TRAY - GROUND), 0, 1)
	sit := (.11 * crouch + .05 * stoop) * size
	// Walk over the support leg. At a run the knee compresses under
	// load and the pelvis reaches its high point during flight instead.
	walking := .045 + .029 * cos(2 * steps.cycle - .26)
	running := .056 + .041 * cos(2 * steps.cycle - 1.82)
	// Soften the vertical excursion in a close shot without losing the
	// compression on landing or the transfer from hip to hip.
	pivot_bounce := .045 + .006 * cos(2 * steps.cycle)
	stride_bounce := lerp(lerp(walking, running, run), pivot_bounce, pivoting)
	bounce := lerp(
		lerp(stride_bounce, .059 + .36 * (stride_bounce - .05), portrait),
		.015 + .011 * cos(2 * steps.cycle - .26) + .027 * run,
		side,
	)
	drop := size * (.009 + .31 * crouch + .13 * stoop + .16 * squat + .0025 * breath + walk * bounce)
	transfer := lerp(.026 - .015 * run, .012, pivoting) * sway
	bias := size * .023 * steps.lateral * travel
	shift := size * (.039 * balance + transfer * along) + bias
	depth := sit + size * transfer * across
	standing := m.rests[.Hips] + {front * shift, -drop, -front * depth}
	// Between the hip joints and what they sit on.
	FLESH :: .085
	seated := motion.seated
	seat := vrm.Vector{0, benches.CUSHION / m.scale + FLESH * size, -front * benches.BACK / m.scale}
	m.hips = math.lerp(standing, seat, seated)
	// The chest comes forward to keep the balance over the feet, on the way down and up.
	bow := .62 * sin(math.PI * seated)
	turn := hip_yaw - .115 * twist - .046 * balance - .045 * steer
	roll := .052 * balance + .028 * sway
	m.pose[.Hips] = vrm.turn(0, turn, front * roll)

	// Counter-rotate the ribcage and let the head stay nearly level.
	lean := .028 + (.063 * walk + .22 * drive) * lerp(1, .34 + .52 * steps.forward, portrait) + .52 * crouch + .5 * stoop + .3 * squat + .012 * breath + bow - .05 * seated
	chest := (.094 + .054 * run) * twist * (1 - .59 * side) + .031 * balance
	tilt := lerp(f64(.015), -.024, portrait) * sway + .032 * balance + steer * (.012 + .025 * travel)
	m.pose[.Spine] = conj(m.pose[.Hips]) * vrm.turn(lean * front, chest + .095 * steer, -tilt * front)
	glance := idle * (.083 * sin(.88 * t) + .047 * sin(1.54 * t + .5))
	m.pose[.Head] = vrm.turn(
		front * (-.8 * lean + .018 * idle * sin(1.14 * t)),
		glance - .84 * chest + .12 * steer,
		front * .72 * tilt,
	)

	// Feet pass under their respective hip sockets, between the
	// orientation of the pelvis and the direction of travel.
	lane_yaw := .66 * bearing
	leg_yaw := .84 * bearing
	support := lerp(f64(1.1), .65, run) - .12 * pivoting
	strike := lerp(f64(.49), .17, run)
	for &limb, limb_side in p.limbs {
		sign := limb.sign
		// One unit is the distance between successive footfalls. During
		// support the foot moves exactly against the avatar's translation.
		phase := math.mod(steps.cycle / math.PI + (1 if sign < 0 else 0), 2)
		swing := clamp((phase - support) / (2 - support), 0, 1)
		arc := sin(math.PI * swing)
		// Fold the heel under the hips before driving the knee forward.
		// The foot sweeps back beneath the body just before touchdown.
		step := stride * travel * (1 - .65 * pivoting) *
			(strike - phase + 2 * math.smoothstep(f64(0), 1, swing) - .145 * run * arc * arc)
		recovery := arc * arc * (.046 + run * (.297 + .17 * cos(math.PI * swing)) + .018 * pivoting)
		lift := recovery + .034 * (1 - run) * sin(math.PI * math.smoothstep(f64(.54), 1, swing))
		clearance := size * walk * lift * (1 - .28 * side)
		// Rotate about the heel on contact, then the toes on push-off.
		heel := (.19 - .16 * run) * (1 - math.smoothstep(f64(0), .19, phase) + math.smoothstep(f64(.71), .96, swing))
		push := (.58 + .19 * run) * math.smoothstep(support - .45, support, phase) * (1 - math.smoothstep(f64(.14), .79, swing))
		pitch := (push - heel + .33 * run * arc * arc) * progress * travel *
			(1 - .55 * crouch) * (1 - .6 * pivoting) * (1 - .24 * side)
		pivot := limb.toe if pitch > 0 else -.055 * size
		rise := pivot * sin(pitch) + limb.height * (cos(pitch) - 1)
		roll_forward := pivot * (1 - cos(pitch)) + limb.height * sin(pitch)
		// As one foot passes the other, keep them separated in depth
		// even when both legs overlap in the camera's front projection.
		lane := lerp(.052 - .009 * run, .071, pivoting) + (.048 + .014 * run) * side
		offset := lerp(front * limb.ankle.x + sign * size * .016 * idle, sign * size * lane, walk)
		x := bias + offset * cos(lane_yaw) + step * progress * across
		z := step * progress * along - offset * sin(lane_yaw) + .045 * size * sign * idle
		yaw := leg_yaw + sign * (.023 - .02 * run + .135 * idle) + .12 * steer
		lock := foot_plant(&limb.plant, motion, m.scale, x, z, yaw, swing) * min(1, walk * 3)
		plant := limb.plant
		if tps != 0 && steps.direction == 0 && abs(bearing) < .001 {
			x += plant.x * lock
			z += plant.z * lock
			yaw += plant.yaw * lock
			// Let the sole pivot when the old footprint moves too far from
			// the hip. Keep the passing foot clear of the supporting ankle.
			x = sign * (clamp(sign * x, .042 * size, .11 * size) + size * .016 * pivoting * arc * arc)
		} else if lock != 0 {
			// Hold the support foot through the first step and direction
			// changes. Allow it to pivot without crossing the opposite lane.
			correction := lock
			if from_plant := math.hypot(plant.x, plant.z); from_plant > .115 * size {
				correction *= .115 * size / from_plant
			}
			reach := (plant.x * across + plant.z * along) * correction
			width := sign * (plant.x * along - plant.z * across) * correction
			margin := max(0, abs(offset) * cos(bearing - lane_yaw) - .059 * size)
			adjust := sign * clamp(width, -margin, .035 * size)
			x += reach * across + adjust * along
			z += reach * along - adjust * across
		}
		y := limb.ankle.y + drop + clearance + rise + footing(motion, m.scale, x, z, arc)
		tracking := (.027 * walk + .016 * run) * (1 - crouch) - .04 * idle - .11 * side * walk
		target := vrm.Vector{front * (x - shift + roll_forward * sin(yaw)), y, front * (depth + z + roll_forward * cos(yaw))}
		// The feet stay before the seat, a little back and apart.
		target += standing - m.hips + seated * front * size * vrm.Vector{.035 * sign, 0, -.13}
		leg_solve(m, limb, front, target, pitch, yaw, leg_yaw, tracking)

		// The elbow trails the shoulder, folding more as the hand comes forward.
		pump := sign * walk * progress * cos(steps.cycle - .16 + .79 * run) * (1 - .34 * side)
		trail := sign * walk * progress * cos(steps.cycle - .49 + .79 * run)
		spread := side * (.07 * walk - sign * pump * steps.lateral * .15)
		swing_arm := .11 + .045 * walk - .155 * drive + (.34 + .4 * run) * pump - .45 * crouch
		bend := .26 + .19 * walk + 1.04 * drive - (.13 + .14 * run) * trail + .44 * crouch
		m.pose[vrm.sided(.Left_Shoulder, limb_side)] = twisted(
			0, .066 * twist, front * (sign * (tps * .025 * breath - .035 * idle) + .017 * side * sway),
		)
		m.pose[vrm.sided(.Left_Upper_Arm, limb_side)] = vrm.turn(
			front * (swing_arm + .032 * idle * sin(1.39 * t + sign)),
			-sign * .14 * run,
			-sign * front * (1.4 - .05 * run - .08 * crouch - spread),
		)
		m.pose[vrm.sided(.Left_Lower_Arm, limb_side)] = twisted(0, -sign * (bend + .028 * idle * sin(1.73 * t + sign)), 0)
		m.pose[vrm.sided(.Left_Hand, limb_side)] = twisted(0, -tps * sign * (.07 + .055 * trail), tps * sign * front * .062)
		curl := -sign * front * (1 + 1.44 * drive)
		for finger := vrm.Bone.Left_Index_Proximal; finger <= .Left_Little_Proximal; finger += vrm.Bone(3) {
			m.pose[vrm.sided(finger, limb_side)] = twisted(0, 0, .21 * curl)
			m.pose[vrm.sided(finger + vrm.Bone(1), limb_side)] = twisted(0, 0, .38 * curl)
			m.pose[vrm.sided(finger + vrm.Bone(2), limb_side)] = twisted(0, 0, .21 * curl)
		}
		m.pose[vrm.sided(.Left_Thumb_Metacarpal, limb_side)] = twisted(
			.52 * front * drive, .34 * sign * drive, -.3 * sign * front * drive,
		)
		m.pose[vrm.sided(.Left_Thumb_Proximal, limb_side)] = twisted(0, .54 * sign * drive, 0)
		m.pose[vrm.sided(.Left_Thumb_Distal, limb_side)] = 1
	}
	if seated > 0 {
		rest_hands(p, m, .Thighs, seated)
	}
	if motion.relieved > 0 && motion.fly.reach == 0 {
		rest_hands(p, m, .Front, motion.relieved)
	}
	blink := math.mod(t + .3 * sin(1.12 * t) + .19 * sin(.54 * t), 4.35)
	vrm.expression_set(m, .Blink, math.smoothstep(f64(4.13), 4.21, blink) * (1 - math.smoothstep(f64(4.22), 4.35, blink)))
}
