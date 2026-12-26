#+build !js
#+private file
package audio

import "core:math"
import "core:slice"
import "core:testing"

// All of them share `s` and `heard`, so this is the only entry point.
@(test)
soundscape :: proc(t: ^testing.T) {
	context.allocator = context.temp_allocator
	audio_step(1.5, 0, 1, false, 0)
	audio_update(0, 0, 0, 0, -1, 0, 0)
	testing.expect(t, len(heard.played) == 0, "silent before a click")

	audio_start(0, 2.05, 12.25, 14.65)
	for voice in heard.played {
		for curve in ([2]Curve{voice.pitch, voice.level}) {
			check_curve(t, curve)
		}
	}
	first_buses := s
	audio_start(0, 2.05, 12.25, 14.65)
	testing.expect(t, s == first_buses, "a second click only continues")

	mutes(t)
	splashes_vary(t)
	wheels_pass_joints(t)
	music_follows_the_crossing(t)
	birds_call_in_2126(t)
	pauses(t)
}

// Browsers throw when a curve goes back in time or reaches zero exponentially.
check_curve :: proc(t: ^testing.T, curve: Curve) {
	for i in 1 ..< len(curve) {
		if curve[i].shape == .None {
			break
		}
		testing.expect(t, curve[i].time > curve[i - 1].time)
		testing.expect(t, curve[i].shape != .Exponential || curve[i].value * curve[i - 1].value > 0)
	}
}

mutes :: proc(t: ^testing.T) {
	testing.expect(t, bool(audio_toggle()))
	testing.expect_value(t, heard.levels[s.master], 0)
	clear(&heard.played)
	audio_step(1.5, 0, 1, false, 1)
	testing.expect_value(t, len(heard.played), 0)
	testing.expect(t, !bool(audio_toggle()))
	testing.expect_value(t, heard.levels[s.master], LOUDNESS)
}

splashes_vary :: proc(t: ^testing.T) {
	clear(&heard.played)
	audio_step(1.5, 1, 1, false, 1)
	testing.expect_value(t, len(heard.played), 9) // Dry, on leaves, until the recording loads.

	audio_loaded(99, 9)
	recent: [dynamic]f64
	for _ in 0 ..< 200 {
		clear(&heard.played)
		audio_step(1.5, 1, 1, false, 1)
		testing.expect_value(t, len(heard.played), 2) // The weight of the foot, and the splash.
		splash := slice.last(heard.played[:])
		testing.expect_value(t, splash.sound, 99)
		testing.expect(t, splash.offset + splash.duration <= 9)
		testing.expect(t, !slice.contains(recent[max(0, len(recent) - 4):], splash.offset))
		append(&recent, splash.offset)
	}
	slice.sort(recent[:])
	testing.expect_value(t, len(slice.unique(recent[:])), 9)
}

// Every axle of the twelve cars crosses the nearest joint once, whatever the frame rate.
wheels_pass_joints :: proc(t: ^testing.T) {
	for step in ([?]f64{.1, .25, .7}) {
		clear(&heard.played)
		// From far enough to hear a single joint, at z = 75.
		for nose := 60.; nose < 330; nose += step {
			audio_update(0, 100, 0, nose, -1, 0, 0)
		}
		testing.expect_value(t, len(heard.played), 12 * 4 * 3)
		audio_update(0, 100, 0, 0, -1, 0, 0)
	}
	// A jump of the timetable is no wheel.
	clear(&heard.played)
	audio_update(0, 100, 0, 80, -1, 0, 0)
	testing.expect_value(t, len(heard.played), 0)
}

music_follows_the_crossing :: proc(t: ^testing.T) {
	FAR :: 1000
	clear(&heard.played)
	audio_update(0, 0, 0, FAR, 1, 0, 0)
	testing.expect_value(t, len(heard.played), 0) // Not mixed yet.

	audio_recorded(50, 14.65)
	audio_update(0, 0, 0, FAR, 1, 0, 0)
	testing.expect_value(t, len(heard.played), 1)
	testing.expect_value(t, slice.last(heard.played[:]).offset, 1)

	heard.time += .5
	audio_update(0, 0, 0, FAR, 1.4, 0, 0)
	testing.expect_value(t, len(heard.played), 1) // Close enough.
	heard.time += .5
	audio_update(0, 0, 0, FAR, 1.6, 0, 0)
	testing.expect_value(t, len(heard.played), 2)
	testing.expect_value(t, len(heard.stopped), 1)
	testing.expect_value(t, slice.last(heard.played[:]).offset, 1.6)

	audio_update(0, 0, 0, FAR, -1, 0, 0)
	testing.expect_value(t, len(heard.stopped), 2)
	testing.expect_value(t, len(heard.played), 2)
}

birds_call_in_2126 :: proc(t: ^testing.T) {
	clear(&heard.played)
	for _ in 0 ..< 60 {
		audio_update(0, 0, 0, 1000, -1, 1, 0)
		heard.time += 1
	}
	testing.expect(t, len(heard.played) >= 3 * 4 && len(heard.played) <= 5 * 16)
	for note in heard.played {
		testing.expect_value(t, note.bus, s.canopy)
		check_curve(t, note.pitch)
		check_curve(t, note.level)
	}
	testing.expect_value(t, heard.levels[s.street], 0)
	testing.expect_value(t, heard.levels[s.canopy], 1)
	testing.expect(t, math.abs(heard.levels[s.passage]) < 1e-9)
}

pauses :: proc(t: ^testing.T) {
	audio_pause()
	clear(&heard.played)
	heard.time += 100
	audio_update(0, 0, 0, 1000, 1, 1, 0)
	testing.expect_value(t, len(heard.played), 0)
	audio_start(1, 2.05, 12.25, 14.65)
	testing.expect(t, heard.is_awake)
}
