package render

import "base:runtime"

import "webcam"

// The page opens the camera and runs the trackers, and the avatar follows what they see.
// `now` is in seconds.

// Before the trackers load, and when the camera stops.
@(export)
render_webcam_reset :: proc "c" () {
	context = runtime.default_context()
	webcam.reset(&r.webcam)
}

@(export)
render_webcam_ready :: proc "c" (tracker: webcam.Tracker) {
	context = runtime.default_context()
	webcam.ready(&r.webcam, tracker)
}

// The tracker has failed, and the others go on.
@(export)
render_webcam_lose :: proc "c" (tracker: webcam.Tracker) {
	context = runtime.default_context()
	webcam.lose(&r.webcam, tracker)
}

// Whether to give the tracker the picture of `now`.
@(export)
render_webcam_wants :: proc "c" (tracker: webcam.Tracker, now: f64) -> b32 {
	context = runtime.default_context()
	return b32(webcam.wants(&r.webcam, tracker, now))
}

// The tracker's answer to that. `answer` comes from `render_alloc`, or is nil if it found
// nothing.
@(export)
render_webcam_see :: proc "c" (tracker: webcam.Tracker, answer: [^]f64, count: i32, now: f64) {
	context = runtime.default_context()
	defer free(answer)
	webcam.see(&r.webcam, tracker, answer[:count], now)
}

// Take how the presenter holds their head as straight ahead.
@(export)
render_webcam_center :: proc "c" (now: f64) {
	context = runtime.default_context()
	webcam.center(&r.webcam, now)
}

// For each frame, before the avatar moves.
@(export)
render_webcam_look :: proc "c" (now: f64) -> webcam.Sight {
	context = runtime.default_context()
	return webcam.look(&r.webcam, now)
}
