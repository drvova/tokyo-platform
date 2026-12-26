#+build js
package station

// The visitor's webcam, and the workers that look for them in its pictures: tracking/.

import "../render/webcam"
import "../ui"
import "../web"
import "core:fmt"

@(private)
Camera :: struct {
	sight:   webcam.Webcam,
	status:  ui.Camera,
	// Counts up whenever it starts or stops, so that late answers are recognized.
	session: int,
	is_on:   bool, // Or about to be.
	stream:  web.Value,
	video:   web.Value,
	workers: [webcam.Tracker]web.Value,
}

@(private)
camera_init :: proc() {
	on_click(s.retry, camera_start)
	on_click(s.center_face, camera_center)
	webcam.reset(&s.camera.sight)
}

@(private)
camera_center :: proc() {
	webcam.center(&s.camera.sight, seconds())
}

// For each frame, before the avatar moves.
@(private)
camera_update :: proc() {
	c := &s.camera
	if !c.is_on {
		return
	}
	status: ui.Camera
	switch webcam.look(&c.sight, seconds()) {
	case .Waiting:   return
	case .Searching: status = .Search
	case .Tracking:  status = .Tracking
	case .Centered:  status = .Centered
	}
	if status != c.status {
		c.status = status
		tell()
	}
}

@(private)
camera_stop :: proc() {
	c := &s.camera
	c.session += 1
	c.is_on = false
	for &worker in c.workers {
		if worker != nil {
			web.call(worker, "terminate")
			web.drop(worker)
			worker = nil
		}
	}
	if c.stream != nil {
		release(c.stream)
		web.set(c.video, "srcObject", nil)
		web.drop(c.stream)
		web.drop(c.video)
		c.stream, c.video = nil, nil
	}
	webcam.reset(&c.sight)
	tell()
}

@(private)
camera_start :: proc() {
	camera_stop()
	c := &s.camera
	c.is_on = true
	web.set(s.retry, "hidden", true)
	c.status = .Permission
	tell()
	devices := web.get(web.get(web.global, "navigator"), "mediaDevices")
	if devices == nil {
		fail_camera(.Unavailable)
		return
	}
	video, wanted := web.construct("Object"), web.construct("Object")
	for limit in ([?]struct {
		name:  string,
		ideal: f64,
	}{{"width", 640}, {"height", 480}, {"frameRate", 30}}) {
		ideal := web.construct("Object")
		web.set(ideal, "ideal", limit.ideal)
		web.call(web.get(web.global, "Reflect"), "set", video, limit.name, ideal)
	}
	web.set(wanted, "video", video)
	web.set(wanted, "audio", false)
	web.then(web.ask(devices, "getUserMedia", wanted), rawptr(uintptr(c.session)), on_stream, on_refused)
}

@(private="file")
on_refused :: proc(session: rawptr, error: web.Value) {
	if !is_now(session) {
		return
	}
	// The visitor knows that they have refused.
	if web.get_text(error, "name") == "NotAllowedError" {
		fail_camera(.Denied)
	} else {
		fail_camera(.Camera, error)
	}
}

@(private="file")
on_stream :: proc(session: rawptr, stream: web.Value) {
	// The visitor may have left stream mode during the permission prompt.
	if !is_now(session) {
		release(stream)
		return
	}
	c := &s.camera
	c.stream = web.keep(stream)
	c.video = web.keep(web.ask(s.document, "createElement", "video"))
	web.listen(web.at(web.ask(stream, "getVideoTracks"), 0), "ended", proc(session: rawptr, _: web.Value) {
		if is_now(session) {
			fail_camera(.Camera)
		}
	}, session)
	web.set(c.video, "muted", true)
	web.set(c.video, "srcObject", stream)
	c.status = .Loading
	tell()
	web.then(web.ask(c.video, "play"), session, proc(session: rawptr, _: web.Value) {
		if !is_now(session) {
			return
		}
		for tracker in webcam.Tracker {
			open_worker(tracker)
			if !is_now(session) {
				return
			}
		}
		sample_next()
	}, on_refused)
}

@(private="file")
open_worker :: proc(tracker: webcam.Tracker) {
	// main.js has the address of the worker. Its name tells it what to look for, and where
	// the site is.
	name := fmt.tprintf("%d %s", int(tracker), web.get_text(s.document, "baseURI"))
	opened, ok := web.attempt(web.global, "openTracker", name)
	if !ok {
		fail_camera(.Failed, opened)
		return
	}
	worker := web.keep(opened)
	s.camera.workers[tracker] = worker
	// The session and the tracker.
	data := rawptr(uintptr(s.camera.session * len(webcam.Tracker) + int(tracker)))
	web.listen(worker, "error", proc(data: rawptr, event: web.Value) {
		lose_worker(data, web.get(event, "message"))
	}, data)
	web.listen(worker, "message", proc(data: rawptr, event: web.Value) {
		tracker, ok := tracker_of(data)
		if !ok {
			return
		}
		message := web.get(event, "data")
		if error := web.get(message, "error"); error != nil {
			lose_worker(data, error)
		} else if web.get_bool(message, "ready") {
			webcam.ready(&s.camera.sight, tracker)
		} else {
			answer := web.numbers(web.get(message, "answer"), context.temp_allocator)
			webcam.see(&s.camera.sight, tracker, answer, seconds())
		}
	}, data)
}

// Not `ok` if the camera has stopped since.
@(private="file", require_results)
tracker_of :: proc(data: rawptr) -> (tracker: webcam.Tracker, ok: bool) {
	number := int(uintptr(data))
	return webcam.Tracker(number % len(webcam.Tracker)), number / len(webcam.Tracker) == s.camera.session
}

// The others go on without the one for the hands.
@(private="file")
lose_worker :: proc(data: rawptr, error: web.Value) {
	tracker, ok := tracker_of(data)
	if !ok {
		return
	}
	if tracker != .Hands {
		fail_camera(.Failed, error)
		return
	}
	web.call(s.camera.workers[tracker], "terminate")
	webcam.lose(&s.camera.sight, tracker)
	web.warn("Hand tracking disabled", error)
}

// Look at the next picture of the video.
@(private="file")
sample_next :: proc() {
	sample :: proc(session: rawptr, time: web.Value) {
		if !is_now(session) {
			return
		}
		now := web.number(time)
		for tracker in webcam.Tracker {
			if !webcam.wants(&s.camera.sight, tracker, now * .001) {
				continue
			}
			picture, ok := web.attempt_construct("VideoFrame", s.camera.video)
			if !ok {
				fail_camera(.Failed, picture)
				return
			}
			message := web.construct("Object")
			web.set(message, "time", now)
			web.set(message, "frame", picture)
			web.call(s.camera.workers[tracker], "postMessage", message, web.list(picture))
		}
		sample_next()
	}
	next := web.listener(sample, rawptr(uintptr(s.camera.session)))
	if error, ok := web.attempt(s.camera.video, "requestVideoFrameCallback", next); !ok {
		fail_camera(.Failed, error)
	}
}

@(private="file")
fail_camera :: proc(status: ui.Camera, error: web.Value = nil) {
	if error != nil {
		web.warn("Webcam", error)
	}
	s.camera.status = status
	camera_stop()
	web.set(s.retry, "hidden", false)
	help(true)
}

@(private="file")
release :: proc(stream: web.Value) {
	tracks := web.ask(stream, "getTracks")
	for i in 0 ..< int(web.get_number(tracks, "length")) {
		web.call(web.at(tracks, i), "stop")
	}
}

@(private="file")
tell :: proc() {
	c := &s.camera
	ui.show_camera(c.status)
	sees_face := c.is_on && (c.status == .Tracking || c.status == .Centered)
	web.set(s.center_face, "disabled", !sees_face)
	set_class(s.camera_status, "tracking", sees_face)
}

@(private="file", require_results)
is_now :: proc(session: rawptr) -> bool {
	return int(uintptr(session)) == s.camera.session
}

@(private="file")
seconds :: proc() -> f64 {
	return web.now() * .001
}
