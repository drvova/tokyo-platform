package sim

import "core:math"

// Seconds after the crossing starts.
REVEAL   :: 2.05
COLLAPSE :: 12.25
DURATION :: 14.65

// The train's nose reaches the viewer this far ahead of them.
CROSSING_LEAD :: 6
AGE_SECONDS   :: 3.35

// One crossing per playthrough. The clock for the train can stop while the
// camera, player's footfalls, and objects caught in the tide keep moving.
Timeline :: struct {
	running:      bool,
	triggered:    bool,
	future:       bool,
	// Manual travel takes priority, including during a crossing.
	manual:       bool,
	rail_seconds: f64,
	// Seconds from the crossing, or -1 outside one.
	seconds:      f64,
	impact_z:     f64,
	// 0 in 2026, 1 in 2126.
	age:          f64,
	// Speed of the train relative to its timetable.
	rate:         f64,
	// Loss of daylight and size of the black disk, both 0..1 (the disk rings).
	night:        f64,
	disk:         f64,
}

timeline_init :: proc "contextless" (t: ^Timeline) {
	t^ = {seconds = -1, rate = 1}
}

// Travelling back leaves the train timetable running without rearming the event.
timeline_travel :: proc "contextless" (t: ^Timeline) {
	t.future = !t.future
	t.triggered = true
	t.manual = true
}

timeline_restart :: proc "contextless" (t: ^Timeline) {
	t.future = false
	t.manual = false
	t.age = 0
	t.rail_seconds = 0
	t.triggered = false
	t.seconds = -1
	t.running = true
}

timeline_advance :: proc "contextless" (t: ^Timeline, dt, nose, viewer_z: f64, streaming: bool) {
	if !streaming && !t.triggered && t.running && nose >= viewer_z + CROSSING_LEAD && t.rail_seconds > 0 {
		t.seconds = 0
		t.impact_z = viewer_z
		t.triggered = true
	} else if t.seconds >= 0 {
		TURN :: COLLAPSE - 0.1
		if !t.manual && t.seconds < TURN && t.seconds + dt >= TURN {
			t.future = true
		}
		t.seconds += dt
		if t.seconds > DURATION {
			t.seconds = -1
		}
	}
	t.age = clamp(t.age + (dt if t.future else -dt) / AGE_SECONDS, 0, 1)
	// After travelling under the dark sky, let the eclipse continue behind the
	// advancing ruins. Cancel it only when it has completely disappeared.
	if t.age == 1 {
		t.seconds = -1
	}

	s := t.seconds
	rate := 1 - math.smoothstep(0.05, 1.12, s) + math.smoothstep(COLLAPSE, COLLAPSE + 0.66, s)
	if t.running {
		t.rail_seconds += dt * rate
	}
	t.rate = rate if t.running else 0
	t.night = math.smoothstep(0.47, 1.3, s) * (1 - math.smoothstep(COLLAPSE - 0.08, COLLAPSE + 0.74, s))
	size := math.smoothstep(REVEAL, REVEAL + 0.9, s) * (1 - math.smoothstep(10.94, COLLAPSE, s))
	ring := max(0, s - REVEAL - 0.89)
	t.disk = size * (1 + 0.12 * math.sin(ring * 4.6) * math.exp(-ring * 1.57))
}

// Decaying shudder that starts at `hit`.
@(private, require_results)
tremor :: proc "contextless" (seconds, hit: f64) -> f64 {
	u := seconds - hit
	return math.exp(-4.1 * u) * math.sin(22 * u) if u >= 0 else 0
}
