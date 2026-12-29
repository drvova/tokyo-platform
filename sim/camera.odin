package sim

import "core:math"

import "../stairs"

INITIAL_ZOOM :: 2.75
EYE_HEIGHT   :: 1.563

Mode :: enum {
	First_Person,
	Third_Person,
	Stream,
}

Chase :: struct {
	mode:           Mode,
	target, zoom:   f64,
	clearance:      f64,
	framing, view:  f64,
	orbit:          struct {yaw, pitch: f64},
	avoidance:      f64,
	progress:       f64,
	blend:          f64,
	view_yaw:       f64,
	start_yaw, arc: f64,
	turn_progress:  f64,
	eye:            f64,
	height:         f64,
	roll:           f64,
}

// YXZ Euler pose of the lens, and how much of the avatar is visible from it.
Lens :: struct {
	position:         [3]f64,
	pitch, yaw, roll: f64,
	opacity:          f64,
}

Chase_Input :: struct {
	dt, time:       f64,
	// Vertical field of view in degrees.
	fov:            f64,
	subject:        [3]f64,
	subject_yaw:    f64,
	yaw, pitch:     f64,
	crouch, motion: f64,
	seated:         f64,
	cycle:          f64,
	strafe, turn:   f64,
}

@(private)
Ray :: struct {
	origin, direction: [3]f64,
}

@(private)
Box :: struct {
	lo, hi: [3]f64,
}

// The platform edge gates, with a margin for the near plane.
@(private, rodata)
RAILS := [4]Box {
	{{-3.9 - 0.28, 0, -54}, {-3.9 + 0.28, 1.36, 54}},
	{{-4, 0, -53.72 - 0.13}, {4, 1.36, -53.72 + 0.13}},
	{{3.9 - 0.28, 0, -54}, {3.9 + 0.28, 1.36, 54}},
	{{-4, 0, 53.72 - 0.13}, {4, 1.36, 53.72 + 0.13}},
}

chase_init :: proc "contextless" (c: ^Chase) {
	c^ = {
		target        = INITIAL_ZOOM,
		zoom          = INITIAL_ZOOM,
		clearance     = 1,
		framing       = 0.81,
		view          = 0.81,
		turn_progress = 1,
		eye           = 1,
		height        = EYE_HEIGHT,
	}
}

chase_restart :: proc "contextless" (c: ^Chase) {
	c.target = INITIAL_ZOOM
	c.zoom = INITIAL_ZOOM
	c.clearance = 1
	c.eye = 1 if c.mode == .First_Person else 0
	c.height = EYE_HEIGHT
	c.roll = 0
	c.progress = 0
	c.blend = 0
	c.arc = 0
	c.avoidance = 0
	c.turn_progress = 1
}

chase_next_mode :: proc "contextless" (c: ^Chase) {
	switch c.mode {
	case .First_Person: c.mode = .Third_Person
	case .Third_Person: c.mode = .Stream
	case .Stream:       c.mode = .First_Person
	}
	if c.mode != .Third_Person {
		c.start_yaw = c.view_yaw
		c.turn_progress = 0
		c.arc = 0
	}
}

chase_wheel :: proc "contextless" (c: ^Chase, delta: f64) {
	factor := math.exp(clamp(delta * 0.001, -0.24, 0.24))
	switch c.mode {
	case .First_Person:
	case .Third_Person: c.target = clamp(c.target * factor, 1.15, 4)
	case .Stream:       c.framing = clamp(c.framing * factor, 0.55, 1.75)
	}
}

chase_orbit :: proc "contextless" (c: ^Chase, yaw, pitch: f64) {
	c.orbit.yaw -= yaw
	c.orbit.pitch = clamp(c.orbit.pitch - pitch, -0.95, 0.85)
}

// Distance to the first surface of `box`, or infinity. Inside, the exit counts.
@(private, require_results)
ray_box :: proc "contextless" (ray: Ray, box: Box) -> f64 {
	near, far := math.NEG_INF_F64, math.INF_F64
	for axis in 0 ..< 3 {
		o, d := ray.origin[axis], ray.direction[axis]
		if d == 0 {
			if o < box.lo[axis] || o > box.hi[axis] {
				return math.INF_F64
			}
			continue
		}
		a, b := (box.lo[axis] - o) / d, (box.hi[axis] - o) / d
		near = max(near, min(a, b))
		far = min(far, max(a, b))
	}
	if near > far || far < 0 {
		return math.INF_F64
	}
	return near if near >= 0 else far
}

// Distance at which a ray from somebody on the stairs or below comes down to `clearance`
// above the ground, or infinity. Walls keep it from passing between the stairs and the rooms
// next to them.
@(private, require_results)
ray_stairs :: proc "contextless" (ray: Ray, clearance: f64) -> f64 {
	above :: proc "contextless" (ray: Ray, t, clearance: f64) -> f64 {
		at := ray.origin + ray.direction * t
		return at.y - stairs.slope(at.z) - clearance
	}
	entry := ray.origin
	if ray.origin.z <= stairs.BOTTOM && ray.direction.z > 0 {
		entry += ray.direction * ((stairs.BOTTOM - ray.origin.z) / ray.direction.z)
	}
	if abs(entry.x) > 1 && (ray.origin.z > stairs.BOTTOM || ray.direction.z > 0) {
		return max(0, (stairs.FLOOR + clearance - ray.origin.y) / ray.direction.y) if ray.direction.y < 0 else math.INF_F64
	}
	FARTHEST :: 100
	// The ground is straight between its two bends, so the first of these behind it tells
	// how far it is.
	bends := [3]f64{FARTHEST, FARTHEST, FARTHEST}
	if ray.direction.z != 0 {
		a := (stairs.place_of(0) - ray.origin.z) / ray.direction.z
		b := (stairs.place_of(stairs.FLOOR) - ray.origin.z) / ray.direction.z
		bends[0], bends[1] = min(a, b), max(a, b)
	}
	from, height := 0.0, above(ray, 0, clearance)
	if height <= 0 {
		return 0
	}
	for bend in bends {
		to := min(bend, FARTHEST)
		if to <= from {
			continue
		}
		next := above(ray, to, clearance)
		if next < 0 {
			return from + (to - from) * height / (height - next)
		}
		from, height = to, next
	}
	return math.INF_F64
}

// Both views cast from the subject towards the lens. The boxes include
// a margin for the near plane, including when orbiting past a corner.
// `is_below` is for a subject on the stairs or in the concourse. One inside a box sits there, and
// can be seen past it.
@(private, require_results)
available_distance :: proc "contextless" (obstacles: []Obstacle, ray: Ray, radius: f64, is_below := false) -> f64 {
	MARGIN :: 0.09
	pivot, dir := ray.origin, ray.direction
	limit := math.INF_F64
	if dir.y > 0 {
		limit = min(limit, (2.96 - pivot.y) / dir.y)
	}
	CLEARANCE :: 0.18
	if is_below {
		limit = min(limit, ray_stairs(ray, CLEARANCE))
	} else if dir.y < 0 {
		limit = min(limit, (CLEARANCE - pivot.y) / dir.y)
	}
	if dir.x != 0 {
		limit = min(limit, (math.sign(dir.x) * 4.22 - pivot.x) / dir.x)
	}
	for o in obstacles {
		wall := Box {
			{o.x - o.w - MARGIN, o.base - (MARGIN if o.base != 0 else 0), o.z - o.d - MARGIN},
			{o.x + o.w + MARGIN, o.base + o.height + MARGIN, o.z + o.d + MARGIN},
		}
		is_inside := pivot.x > wall.lo.x && pivot.x < wall.hi.x && pivot.y > wall.lo.y && pivot.y < wall.hi.y && pivot.z > wall.lo.z && pivot.z < wall.hi.z
		if !is_inside {
			limit = min(limit, ray_box(ray, wall))
		}
	}
	// A lens above the platform gates can see the face over them even
	// when the ray from a lower, full-body pivot crosses the railing.
	if pivot.y + dir.y * radius < 1.45 {
		for rail in RAILS {
			limit = min(limit, ray_box(ray, rail))
		}
	}
	return limit
}

// In a tight spot, find a clear side shot instead of pushing the avatar
// away from the wall or zooming into its face.
@(private, require_results)
side_shot :: proc "contextless" (
	c: ^Chase, obstacles: []Obstacle, pivot: [3]f64, yaw, pitch, radius, from: f64, is_below: bool,
) -> f64 {
	side := math.sign(c.avoidance if c.avoidance != 0 else math.sin(from - yaw))
	if side == 0 {
		side = 1
	}
	sin_pitch, cos_pitch := math.sincos(pitch)
	for i in 0 ..= 18 {
		angle := f64((i + 1) / 2) * math.PI / 18 * (side if i % 2 == 1 else -side)
		sin_yaw, cos_yaw := math.sincos(yaw + angle)
		ray := Ray{pivot, {cos_pitch * sin_yaw, -sin_pitch, cos_pitch * cos_yaw}}
		if available_distance(obstacles, ray, radius, is_below) >= min(radius, 0.6) {
			return angle
		}
	}
	return 0
}

@(require_results)
chase_update :: proc "contextless" (c: ^Chase, obstacles: []Obstacle, input: Chase_Input) -> (lens: Lens) {
	streaming := c.mode == .Stream
	is_below := input.subject.y < 0
	// Keep the eye and orbit on one continuous camera path, including
	// when the next switch interrupts an unfinished transition.
	c.eye = clamp(c.eye + (input.dt if c.mode == .First_Person else -input.dt) / 0.76, 0, 1)
	shift, bob, beat := math.sin(input.cycle), -math.cos(input.cycle * 2), math.sin(input.cycle * 4)
	breath := 0.0039 * math.sin(input.time * 1.74)
	c.height = damp(c.height, EYE_HEIGHT - 0.603 * input.crouch - SEATED_DROP * input.seated + input.motion * (bob * 0.026 + beat * 0.004) + breath, 39, input.dt)
	c.roll = damp(c.roll, clamp(input.turn * 0.087, -0.048, 0.048) - 0.013 * input.strafe - 0.014 * input.motion * shift, 12, input.dt)
	c.zoom = damp(c.zoom, c.target, 16, input.dt)
	focus_lift := 0.28 * clamp((2.5 - c.zoom) / 1.35, 0, 1)
	span := 2 * math.tan(math.to_radians(input.fov * 0.5))
	c.view = damp(c.view, c.framing, 16, input.dt)
	depth := c.view / span + 0.09
	rise := 1.56 - (1.69 - c.view * 0.37)
	portrait_pitch := c.orbit.pitch - math.atan2(rise, depth)
	// Follow the change in stance, not each individual footfall.
	portrait_height := 1.69 - 0.059 * min(1, input.motion) - SEATED_DROP * input.seated
	portrait_yaw := input.subject_yaw + c.orbit.yaw
	portrait_radius := math.hypot(depth, rise)
	pivot := input.subject
	pivot.y = input.subject.y + portrait_height - c.view * 0.37
	if streaming {
		bias := side_shot(c, obstacles, pivot, portrait_yaw, portrait_pitch, portrait_radius, input.yaw, is_below)
		c.avoidance = damp(c.avoidance, bias, 18, input.dt) if c.progress != 0 else bias
	} else if c.progress == 0 {
		c.avoidance = 0
	}

	// The FPS heading may differ from the last TPS view. Start each
	// input.turn from the actual view, even if the previous orbit was cut short.
	destination := portrait_yaw + c.avoidance if streaming else input.yaw
	c.turn_progress = min(1, c.turn_progress + input.dt / 0.9)
	if c.turn_progress == 1 {
		c.view_yaw = destination
	} else {
		c.arc += wrap_angle(destination - c.start_yaw - c.arc)
		c.view_yaw = c.start_yaw + c.arc * math.smoothstep(0.0, 1.0, c.turn_progress)
	}
	c.progress = clamp(c.progress + (input.dt if streaming else -input.dt) / 0.9, 0, 1)
	c.blend = math.smoothstep(0.0, 1.0, c.progress)
	fps := math.smoothstep(0.0, 1.0, c.eye) * (1 - c.blend)
	pivot_height := math.lerp(1.045 + focus_lift, portrait_height - c.view * 0.37, c.blend) - 0.32 * input.crouch - 0.22 * input.seated * (1 - c.blend)
	pivot.y = input.subject.y + math.lerp(pivot_height, c.height, fps)
	eye_pitch := input.pitch + 0.134 + input.motion * (bob * 0.005 + 0.0037 * beat) + breath * 0.41
	lens.pitch = math.lerp(math.lerp(input.pitch, portrait_pitch, c.blend), eye_pitch, fps)
	lens.yaw = c.view_yaw + fps * (0.007 * shift * input.motion + 0.0014 * math.sin(input.time * 1.22))
	lens.roll = fps * (c.roll + 0.0018 * math.cos(input.time * 0.84))
	sway := fps * (input.motion * 0.04 * shift + 0.002 * math.sin(input.time * 1.4))
	pivot.x += math.cos(input.yaw) * sway
	pivot.z -= math.sin(input.yaw) * sway
	radius := math.lerp(c.zoom, portrait_radius, c.blend) * (1 - fps)
	if radius == 0 {
		lens.position = pivot
		c.clearance = 1
		return
	}

	sin_pitch, cos_pitch := math.sincos(lens.pitch)
	sin_yaw, cos_yaw := math.sincos(lens.yaw)
	ray := Ray{pivot, {sin_yaw * cos_pitch, -sin_pitch, cos_yaw * cos_pitch}}
	// Only damp the recovery from occlusion, not the requested zoom.
	c.clearance = min(damp(c.clearance, 1, 9, input.dt), available_distance(obstacles, ray, radius, is_below) / radius)
	if c.blend != 0 && c.clearance < 1 {
		ray.origin.y += c.blend * (1 - fps) * 0.37 * c.view * (1 - c.clearance)
		c.clearance = min(c.clearance, available_distance(obstacles, ray, radius, is_below) / radius)
	}
	lens.position = ray.origin + ray.direction * (radius * c.clearance)
	// A shortened arm at the platform edge must still clear the gate.
	if abs(lens.position.x) > 3.62 || abs(lens.position.z) > 53.59 {
		lens.position.y = max(lens.position.y, min(1.45, ray.origin.y + ray.direction.y * radius))
	}
	// Let the lens clear the head before the avatar starts to appear.
	// A nearby wall can shorten the orbit independently of the switch.
	lens.opacity = min(
		math.smoothstep(0.25, 0.98, 1 - fps),
		math.smoothstep(0.27, 0.52, radius * c.clearance),
	)
	return
}
