#+build !js
package webcam

import "core:math"
import "core:slice"
import "core:testing"

@(private="file")
numbers :: proc(result: ^$T) -> []f64 {
	return slice.from_ptr(cast(^f64)result, size_of(T) / size_of(f64))
}

@(private="file")
started :: proc() -> (w: Webcam) {
	reset(&w)
	for tracker in Tracker {
		ready(&w, tracker)
	}
	return
}

// A head that is turned by these angles, YXZ.
@(private="file")
turned :: proc(pitch, yaw, roll: f64) -> (r: Face_Result) {
	sx, cx := math.sincos(pitch)
	sy, cy := math.sincos(yaw)
	sz, cz := math.sincos(roll)
	r.size = {640, 480}
	r.pose = {
		cy * cz + sy * sx * sz, sy * sx * cz - cy * sz, sy * cx, 0,
		cx * sz, cx * cz, -sx, 0,
		cy * sx * sz - sy * cz, cy * sx * cz + sy * sz, cy * cx, 0,
		0, 0, 0, 1,
	}
	return
}

@(test)
trackers_get_pictures_at_their_pace :: proc(t: ^testing.T) {
	w: Webcam
	reset(&w)
	testing.expect(t, !wants(&w, .Body, 0), "still loading")
	ready(&w, .Body)
	testing.expect(t, wants(&w, .Body, 0))
	testing.expect(t, !wants(&w, .Body, 1), "still working")
	see(&w, .Body, nil, 1.01)
	testing.expect(t, wants(&w, .Body, 1.01))
	see(&w, .Body, nil, 1.02)
	testing.expect(t, !wants(&w, .Body, 1.05), "too soon")
	testing.expect(t, wants(&w, .Body, 1.08))
	lose(&w, .Body)
	testing.expect(t, !wants(&w, .Body, 9), "has failed")
}

@(test)
a_missed_detection_is_tolerated :: proc(t: ^testing.T) {
	w := started()
	testing.expect_value(t, look(&w, 0), Sight.Waiting)
	see(&w, .Body, nil, 0)
	testing.expect_value(t, look(&w, 0), Sight.Waiting)
	see(&w, .Face, nil, 0)
	testing.expect_value(t, look(&w, 0), Sight.Searching)

	seen := turned(0, 0, 0)
	see(&w, .Face, numbers(&seen), 1)
	testing.expect_value(t, look(&w, 1), Sight.Tracking)
	see(&w, .Face, nil, 1.1)
	testing.expect_value(t, look(&w, 1.2), Sight.Tracking)
	testing.expect_value(t, look(&w, 1.23), Sight.Searching)
	_, ok := face(&w)
	testing.expect(t, !ok)

	hand: Hand_Result
	see(&w, .Hands, numbers(&hand), 2)
	_ = look(&w, 2.12)
	testing.expect_value(t, len(hands(&w)), 1)
	_ = look(&w, 2.14)
	testing.expect_value(t, len(hands(&w)), 0)
}

@(test)
the_head_is_mirrored_and_centered :: proc(t: ^testing.T) {
	expect_head :: proc(t: ^testing.T, w: ^Webcam, pitch, yaw, roll: f64, loc := #caller_location) {
		f, ok := face(w)
		testing.expect(t, ok, loc = loc)
		off := max(abs(f.pitch - pitch), abs(f.yaw - yaw), abs(f.roll - roll))
		testing.expectf(t, off < 1e-12, "%v", f, loc = loc)
	}
	w := started()
	center(&w, 0) // Nobody is there yet.
	seen := turned(.2, .5, -.3)
	see(&w, .Face, numbers(&seen), 0)
	testing.expect_value(t, look(&w, 0), Sight.Tracking)
	expect_head(t, &w, .2, -.5, .3)

	center(&w, 0)
	testing.expect_value(t, look(&w, .1), Sight.Centered)
	expect_head(t, &w, 0, 0, 0)
	seen = turned(.3, .1, -.3)
	see(&w, .Face, numbers(&seen), 1.1)
	expect_head(t, &w, .1, .4, 0)
	testing.expect_value(t, look(&w, 1.25), Sight.Tracking)

	reset(&w)
	ready(&w, .Face)
	see(&w, .Face, numbers(&seen), 2)
	expect_head(t, &w, .3, -.1, .3)
}

@(test)
lips_open_by_the_shape_of_the_picture :: proc(t: ^testing.T) {
	w := started()
	seen := turned(0, 0, 0)
	seen.points[13] = {.5, .5, 0}
	seen.points[14] = {.5, .6, 0}
	seen.points[61] = {.4, .55, 0}
	seen.points[291] = {.6, .55, 0}
	seen.scores[25] = .7
	see(&w, .Face, numbers(&seen), 0)
	f, _ := face(&w)
	testing.expect(t, abs(f.opening - .375) < 1e-12) // 48 pixels by 128.
	testing.expect_value(t, f.jaw_open, .7)
}

@(test)
arms_outside_the_picture_are_not_trusted :: proc(t: ^testing.T) {
	w := started()
	seen: Body_Result
	for &joint, i in seen.world {
		joint = {{f64(i), 0, 0}, .9}
		seen.picture[i] = {{.5, .5, 0}, .9}
	}
	seen.picture[15].y = 1.01
	testing.expect(t, body(&w) == nil)
	see(&w, .Body, numbers(&seen), 0)
	b := body(&w)
	for joint, i in b {
		testing.expect_value(t, joint.x, f64(11 + i))
		testing.expect_value(t, joint.visibility, 0 if i == 4 else .9)
	}
}

@(test)
both_hands_are_read :: proc(t: ^testing.T) {
	w := started()
	seen := [2]Hand_Result{{is_left = 1, score = .8}, {score = .6}}
	seen[1].picture[0] = {.3, .4, 0}
	seen[1].world[20] = {1, 2, 3}
	for _ in 0 ..< 2 {
		see(&w, .Hands, numbers(&seen), 0)
		both := hands(&w)
		testing.expect_value(t, len(both), 2)
		testing.expect(t, both[0].is_left && !both[1].is_left)
		testing.expect_value(t, [3]f64{both[1].score, both[1].x, both[1].y}, [3]f64{.6, .3, .4})
		testing.expect(t, both[1].points[20] == {1, 2, 3})
	}
}
