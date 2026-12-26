/*
What the presenter does, as MediaPipe's three trackers see it in the pictures of their
webcam. The trackers run beside each other at their own pace. `now` is in seconds, on a
clock that never stands still.
*/
package webcam

import "core:math"

import "../puppet"

Tracker :: enum i32 {
	Face,
	Body,
	Hands,
}

// What there is to tell the presenter.
Sight :: enum i32 {
	Waiting, // For the first answer about the face.
	Searching, // For the face.
	Tracking,
	Centered, // They have just set how they usually hold their head.
}

Webcam :: struct {
	trackers:       [Tracker]Progress,
	has_looked:     bool, // For the face.
	centered_until: f64,
	neutral:        [3]f64, // How the presenter usually holds their head.
	head:           [3]f64,
	expression:     puppet.Face, // Without the head.
	body:           puppet.Body,
	hands:          [dynamic; 2]puppet.Hand,
}

@(private)
Progress :: struct {
	is_busy: bool, // Also until it has loaded.
	is_seen: bool,
	last:    f64, // When it was given a picture.
	expires: f64,
}

@(private)
Rule :: struct {
	interval: f64, // At least, between pictures.
	// Tolerate a missed detection, but never hold a frozen smile or arm.
	patience: f64,
}

@(private, rodata)
RULES := [Tracker]Rule {
	.Face  = {0, .22},
	.Body  = {.06, .22},
	.Hands = {.05, .13},
}

// Before each session, and after it.
reset :: proc(w: ^Webcam) {
	w^ = {}
	for &tracker in w.trackers {
		tracker = {is_busy = true, last = math.NEG_INF_F64}
	}
}

// The tracker has loaded.
ready :: proc(w: ^Webcam, tracker: Tracker) {
	w.trackers[tracker].is_busy = false
}

// The tracker will not answer any more.
lose :: proc(w: ^Webcam, tracker: Tracker) {
	w.trackers[tracker].is_busy = true
	w.trackers[tracker].is_seen = false
}

// Whether to give the tracker the picture of `now`. Expects an answer if so.
@(require_results)
wants :: proc(w: ^Webcam, tracker: Tracker, now: f64) -> bool {
	t := &w.trackers[tracker]
	if t.is_busy || now - t.last < RULES[tracker].interval {
		return false
	}
	t.is_busy = true
	t.last = now
	return true
}

// Take the tracker's answer, in the layout of its `_Result`, or nothing if it found none.
see :: proc(w: ^Webcam, tracker: Tracker, answer: []f64, now: f64) {
	t := &w.trackers[tracker]
	t.is_busy = false
	w.has_looked ||= tracker == .Face
	if len(answer) == 0 {
		return
	}
	switch tracker {
	case .Face:  see_face(w, read(answer, Face_Result))
	case .Body:  see_body(w, read(answer, Body_Result))
	case .Hands: see_hands(w, answer)
	}
	t.is_seen = true
	t.expires = now + RULES[tracker].patience
}

// Forget what has not been seen for too long. Call it for each frame.
look :: proc(w: ^Webcam, now: f64) -> Sight {
	for &t in w.trackers {
		t.is_seen &&= now < t.expires
	}
	if !w.trackers[.Face].is_seen {
		w.centered_until = 0
		return .Searching if w.has_looked else .Waiting
	}
	return .Centered if now < w.centered_until else .Tracking
}

// The presenter now holds their head as they usually do.
center :: proc(w: ^Webcam, now: f64) {
	if w.trackers[.Face].is_seen {
		w.neutral = w.head
		w.centered_until = now + 1.2
	}
}

// What the avatar follows. The body and the hands point into `w`.
@(require_results)
face :: proc(w: ^Webcam) -> (face: puppet.Face, ok: bool) {
	face = w.expression
	head := w.head - w.neutral
	face.pitch, face.yaw, face.roll = head.x, head.y, head.z
	return face, w.trackers[.Face].is_seen
}

@(require_results)
body :: proc(w: ^Webcam) -> ^puppet.Body {
	return &w.body if w.trackers[.Body].is_seen else nil
}

@(require_results)
hands :: proc(w: ^Webcam) -> []puppet.Hand {
	return w.hands[:] if w.trackers[.Hands].is_seen else nil
}
