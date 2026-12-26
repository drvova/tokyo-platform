package audio

// Where sounds are mixed, by number. There is none at zero.
@(private)
Bus :: distinct i32

// A recording, by number. There is none at zero.
@(private)
Sound :: distinct i32

// A voice that can be stopped. There is none at zero.
@(private)
Playback :: distinct i32

// How a value gets to a point from the one before.
@(private)
Shape :: enum i32 {
	None, // The curve has ended.
	Always,
	Jump,
	Linear,
	Exponential, // Never from or to zero.
}

@(private)
Point :: struct {
	value, time: f64,
	shape:       Shape,
}

@(private)
Curve :: distinct [4]Point

@(private)
Filter :: enum i32 {
	None,
	Lowpass,
	Bandpass,
}

// Something to hear once. Matches `play` in src/audio.ts.
@(private)
Voice :: struct {
	bus:       Bus,
	sound:     Sound, // Without one, a sine wave.
	filter:    Filter,
	loops:     b32,
	start:     f64, // On the clock of the bus.
	offset:    f64, // Into the sound.
	duration:  f64, // Of the sound at its own speed. Infinite for one that stays.
	speed:     f64, // Of the sound.
	pitch:     Curve, // Of the wave, or of the filter. In hertz.
	resonance: f64,
	sway:      struct {
		rate, depth: f64, // Of the pitch. In hertz.
	},
	level:     Curve, // Without points, that of the sound.
	pan:       Maybe(f64), // From -1 on the left to 1. Without one, both sides are louder.
}
#assert(size_of(Voice) == 280)

@(private, require_results)
always :: proc(value: f64) -> Curve {
	return {0 = {value, 0, .Always}}
}
