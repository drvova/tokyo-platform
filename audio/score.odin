package audio

import "../model"
import "core:math"

@(private="file")
RATE :: 32000

@(private="file")
Score :: struct {
	mix:   Bus,
	noise: Sound,
	rand:  model.Random,
}

// Mix the music of the crossing, off the main audio graph. A single stereo recording can
// then be stopped or re-synchronised to the crossing without leaving delayed voices.
@(private)
score :: proc(reveal, collapse, duration: f64) {
	recording := open_recording(i32(math.ceil(duration * RATE)), RATE)
	m := Score{mix = new_bus(recording, 1), rand = 117}
	noise := make_noise(RATE * 4, &m.rand)
	defer delete(noise)
	m.noise = new_sound(noise, 1, RATE)

	// A hall, in both ears.
	HALL :: RATE * 3
	hall := make([]f32, HALL * 2)
	defer delete(hall)
	for &sample, i in hall {
		t := f64(i % HALL) / RATE
		sample = f32((model.random(&m.rand) * 2 - 1) * math.exp(-t * 2.3) * min(1, t * 18))
	}
	room := new_sound(hall, 2, RATE)
	add_echo(m.mix, recording, room, .29)

	// Overhead relays drop out in succession, then a short breath of silence.
	air(&m, 0, .59, .21, 248, 1380, .48, -.61)
	tone(m, 0, .44, .71, 211, 49, .17, -.35)
	for i in 0 ..< 6 {
		at, pan := .32 + f64(i) * .082, f64(i) * .32 - .8
		air(&m, at, .002, .15, 2300, 520, .42, pan, 2)
		tone(m, at, .004, .22, 540, 313, .085, pan)
	}
	tone(m, 1.22, .012, .74, 74, 41, .25)
	air(&m, 1.65, .36, .089, 150, 2590, .204, .22)

	// Two differently tuned impacts bookend the stationary train.
	for hit in ([2]struct {
		at, pitch, level: f64,
	}{{reveal, 1, 1}, {collapse, .79, .84}}) {
		tone(m, hit.at, .012, 3.25, 118 * hit.pitch, 34, 1.14 * hit.level)
		tone(m, hit.at + .026, .021, 2.65, 188 * hit.pitch, 61, .49 * hit.level)
		air(&m, hit.at, .007, 2.42, 520, 44, 2.14 * hit.level, .12)
		air(&m, hit.at + .024, .012, 1.82, 1710, 136, .68 * hit.level, -.36)
		air(&m, hit.at, .003, .57, 4630, 928, .32, .28)
		for i in 0 ..< 12 {
			delay := f64(i) * .069 + model.random(&m.rand) * .085
			pan := model.random(&m.rand) * 1.7 - .85
			pitch := 1350 + model.random(&m.rand) * 3550
			air(&m, hit.at + delay, .007, .67, pitch, 545, .24 * math.exp(-delay * 4), pan, 2)
		}
	}

	// Slowly beating partials and fragments of a station chime hang in the air.
	for side in ([2]f64{-1, 1}) {
		air(&m, 2.3, 3.36, 11, 216, 60, 1.53, side * .72)
		air(&m, 6.55, 4.91, 1.54, 540, 96, .45, side * .8)
		for partial, index in ([?]f64{36.71, 73.416, 110, 146.83, 220, 277.18, 329.63}) {
			i := f64(index)
			pitch := partial * (1 + side * (.003 + model.random(&m.rand) * .002))
			tone(m, 2.17 + i * .23, 2.56 + i * .38, 13, pitch * .982, pitch, .21 / (1 + i * .71), side * .6)
			tone(m, 6.7 + i * .33, 4.96 - i * .33, .62, pitch, pitch * 1.005, .134 / (1 + i * .56), side * .68)
		}
	}
	for pitch, index in ([?]f64{587.33, 880, 1108.73, 659.25}) {
		i := f64(index)
		at := 3.48 + i * .92
		tone(m, at, .035, 4.91, pitch, pitch * .998, .074, i * .44 - .66)
		tone(m, at + .16, .06, 3.73, pitch * .5, pitch * .5, .063, .63 - i * .42)
		tone(m, at, .018, 2.1, pitch * 2.038, pitch * 2.026, .019)
	}
	air(&m, 10.37, 1.54, .201, 115, 1450, .59, .29)
	tone(m, 10.78, 1.07, .18, 72, 146, .32)
	record(recording, m.mix)
	forget_sound(room)
	forget_sound(m.noise)
}

// Rises to `level` for `attack` seconds and fades for `tail`, while the pitch slides.
@(private="file")
tone :: proc(m: Score, at, attack, tail, from, to, level: f64, pan := 0.0) {
	play(&{
		bus      = m.mix,
		start    = at,
		duration = attack + tail,
		pitch    = {{from, at, .Jump}, {to, at + attack + tail * .19, .Exponential}, {}, {}},
		level    = swell(at, attack, tail, level),
		pan      = pan,
	})
}

// Likewise, of noise around a pitch.
@(private="file")
air :: proc(m: ^Score, at, attack, tail, from, to, level, pan: f64, resonance := .68) {
	play(&{
		bus       = m.mix,
		sound     = m.noise,
		loops     = true,
		start     = at,
		offset    = model.random(&m.rand) * 3,
		duration  = attack + tail,
		speed     = 1,
		filter    = .Bandpass,
		pitch     = {{from, at, .Jump}, {to, at + attack + tail * .37, .Exponential}, {}, {}},
		resonance = resonance,
		level     = swell(at, attack, tail, level),
		pan       = pan,
	})
}

@(private="file", require_results)
swell :: proc(at, attack, tail, level: f64) -> Curve {
	SILENCE :: .00001
	return {
		{SILENCE, at, .Jump},
		{level, at + attack, .Linear},
		{SILENCE, at + attack + tail, .Exponential},
		{},
	}
}
