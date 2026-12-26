package webcam

import "core:math"
import "core:math/linalg"

import "../puppet"

// What the trackers of MediaPipe answer. Matches src/tracking.worker.ts, which writes
// every number as an f64. Points on the picture run from 0 to 1, with Y down. Points in
// the world are in meters.

@(private)
Point :: [3]f64

@(private)
Face_Result :: struct {
	size:   [2]f64, // Of the picture.
	pose:   matrix[4, 4]f64,
	points: [478]Point, // On the picture.
	scores: [52]f64, // By `Blendshape`.
}

// Those that the avatar follows, of the presenter's own left and right.
@(private)
Blendshape :: enum {
	Blink_Left  = 9,
	Blink_Right = 10,
	Jaw_Open    = 25,
	Funnel      = 32,
	Pucker      = 38,
	Smile_Left  = 44,
	Smile_Right = 45,
}

@(private)
Joint :: struct {
	using point: Point,
	visibility:  f64,
}

@(private)
Body_Result :: struct {
	picture, world: [33]Joint,
}

@(private)
Hand_Result :: struct {
	is_left:        f64, // One, or zero for the right.
	score:          f64, // How sure it is of the side.
	picture, world: [21]Point,
}

@(private, require_results)
read :: proc(answer: []f64, $T: typeid) -> ^T {
	assert(len(answer) * size_of(f64) == size_of(T))
	return cast(^T)raw_data(answer)
}

@(private)
see_face :: proc(w: ^Webcam, r: ^Face_Result) {
	UPPER_LIP, LOWER_LIP, LEFT_CORNER, RIGHT_CORNER :: 13, 14, 61, 291
	// Extract YXZ rotation, reflecting yaw and roll for a mirrored preview.
	w.head = {
		-math.asin(clamp(r.pose[1, 2], -1, 1)),
		-math.atan2(r.pose[0, 2], r.pose[2, 2]),
		-math.atan2(r.pose[1, 0], r.pose[1, 1]),
	}
	gap := linalg.distance(r.points[UPPER_LIP].xy, r.points[LOWER_LIP].xy)
	width := linalg.distance(r.points[LEFT_CORNER].xy, r.points[RIGHT_CORNER].xy)
	score :: proc(r: ^Face_Result, shape: Blendshape) -> f64 {
		return r.scores[int(shape)]
	}
	w.expression = {
		opening     = gap * r.size.y / max(1, width * r.size.x),
		blink_left  = score(r, .Blink_Left),
		blink_right = score(r, .Blink_Right),
		jaw_open    = score(r, .Jaw_Open),
		smile_left  = score(r, .Smile_Left),
		smile_right = score(r, .Smile_Right),
		pucker      = score(r, .Pucker),
		funnel      = score(r, .Funnel),
	}
}

@(private)
see_body :: proc(w: ^Webcam, r: ^Body_Result) {
	LEFT_SHOULDER :: 11
	for &landmark, i in w.body {
		joint, place := r.world[LEFT_SHOULDER + i], r.picture[LEFT_SHOULDER + i]
		// The tracker may predict wrists even when they're outside a webcam crop.
		is_outside := min(place.x, place.y) < 0 || max(place.x, place.y) > 1
		landmark = {
			position   = joint.point,
			visibility = 0 if is_outside else joint.visibility,
			screen     = place.point.xy,
		}
	}
}

@(private)
see_hands :: proc(w: ^Webcam, answer: []f64) {
	SIZE :: size_of(Hand_Result) / size_of(f64)
	WRIST :: 0
	clear(&w.hands)
	for rest := answer; len(rest) > 0; rest = rest[SIZE:] {
		r := read(rest[:SIZE], Hand_Result)
		append(&w.hands, puppet.Hand{
			is_left = r.is_left != 0,
			score   = r.score,
			x       = r.picture[WRIST].x,
			y       = r.picture[WRIST].y,
			points  = r.world,
		})
	}
}
