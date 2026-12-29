/*
Everything there is to hear: the city, the train, footsteps, the birds of 2126 and the
music of the crossing. Only the puddles are recorded. The browser mixes what this package
tells it to play.
*/
package audio

import "../model"
import "core:math"
import "core:math/rand"

@(private)
LOUDNESS :: .24

@(private)
Soundscape :: struct {
	master:        Bus, // Zero until someone clicks.
	street:        Bus, // The city of 2026.
	canopy:        Bus, // The trees of 2126.
	passage:       Bus, // Between the two.
	music:         Bus,
	train, hum:    Bus,
	tap, flush:    Bus, // The water in the toilets.
	trickle:       Bus,
	noise:         Sound,
	puddles:       Sound, // Once it has loaded.
	puddle_length: f64,
	recent:        [4]int, // The last of the steps in it that were heard.
	next_recent:   int,
	cue:           Sound, // The music, once it is mixed.
	cue_length:    f64,
	playback:      Playback,
	started_at:    f64, // When the crossing did, on the clock of the music.
	next_call:     f64, // Of a bird.
	previous_nose: f64,
	is_muted:      bool,
}

@(private)
s: Soundscape

// Start or continue. Browsers only allow it in answer to a click or key. `age` runs from 0
// in 2026 to 1 in 2126. The others are the moments of the crossing in sim/timeline.odin.
start :: proc(age, reveal, collapse, duration: f64) {
	if s.master != 0 {
		resume(s.master)
		return
	}
	s.master = new_bus(open_speakers(), 0 if s.is_muted else LOUDNESS)
	s.street = new_bus(s.master, 1 - age)
	s.canopy = new_bus(s.master, age)
	s.passage = new_bus(s.master, 0)
	s.music = new_bus(s.master, 1)
	s.train = new_bus(s.street, 0, pans = true)
	s.hum = new_bus(s.street, 0)
	s.tap = new_bus(s.master, 0)
	s.flush = new_bus(s.master, 0)
	s.trickle = new_bus(s.master, 0)
	s.previous_nose = math.INF_F64
	s.recent = -1
	score(reveal, collapse, duration)
	load_puddles(s.master, "puddles.wav")

	rate := sample_rate(s.master)
	seed := model.Random(39)
	noise := make_noise(int(rate) * 6, &seed)
	defer delete(noise)
	s.noise = new_sound(noise, 1, rate)

	// Spatially quiet layers of traffic, overhead air and fluorescent ballast.
	wind(s.street, 142, 1.12, .065, 33)
	wind(s.street, 1442, .049, .127, 275)
	wind(s.street, 7450, .02, .225, 417)
	wind(s.canopy, 285, .46, .071, 109)
	wind(s.canopy, 1540, .12, .16, 431)
	wind(s.canopy, 6840, .036, .238, 925)
	wind(s.passage, 74, 2.4, .19, 32)
	wind(s.passage, 690, .37, .32, 460)
	wind(s.passage, 3500, .11, .28, 1980)
	wind(s.train, 85, 1.36, .149, 5)
	wind(s.train, 320, .41, .21, 15)
	wind(s.train, 1260, .115, .115, 38)
	wind(s.train, 4450, .042, .081, 145)
	// Water that falls into a basin, that rushes through a pipe, and that patters on ceramic.
	wind(s.tap, 3100, .5, 3.1, 620)
	wind(s.tap, 720, .34, 5.3, 180)
	wind(s.flush, 210, 2.2, 1.7, 60)
	wind(s.flush, 860, 1.3, 2.9, 240)
	wind(s.flush, 2900, .3, 1.3, 700)
	wind(s.trickle, 1350, .34, 7.7, 420)
	wind(s.trickle, 480, .2, 5.9, 130)
	for pitch in ([?]f64{99.89, 201.5, 298, 417}) {
		play(&{bus = s.hum, pitch = always(pitch), duration = math.INF_F64})
	}
}

@(private)
music_mixed :: proc(sound: Sound, seconds: f64) {
	s.cue, s.cue_length = sound, seconds
}

@(private)
puddles_loaded :: proc(sound: Sound, seconds: f64) {
	s.puddles, s.puddle_length = sound, seconds
}

suspend :: proc() {
	if s.master != 0 {
		pause(s.master)
	}
}

// Returns whether it is silent now.
toggle_mute :: proc() -> bool {
	s.is_muted = !s.is_muted
	if s.master != 0 {
		approach_level(s.master, 0 if s.is_muted else LOUDNESS, .04)
	}
	return s.is_muted
}

// A foot lands at `foot_speed`, on the tactile paving or beside it. `water` is how wet it gets,
// up to one, and `side` negative for the left one.
step :: proc(foot_speed, water, side: f64, on_tiles: bool, age: f64) {
	if s.master == 0 || s.is_muted {
		return
	}
	speed := min(foot_speed, 2.65)
	wet := water if s.puddles != 0 else 0
	impact(s.master, 168, 0, (1.18 - .41 * wet) * speed, .21, 3)
	if wet > 0 {
		splash(speed, wet, side)
	}
	dry := speed * (1 - wet)
	if dry == 0 {
		return
	}
	impact(s.master, 980, .016, .195 * dry, .126, 1)
	impact(s.master, 3640 if on_tiles else 2450, .082, .086 * dry, .19, 0)
	if age > .05 {
		// Small, staggered transients as the heel breaks dry leaf litter.
		for i in 0 ..< 6 {
			impact(
				s.canopy,
				1860 + rand.float64() * 4160,
				.018 * f64(i) + rand.float64() * .02,
				dry * (.038 + .063 * rand.float64()),
				.024 + .08 * rand.float64(),
				1.5,
			)
		}
	}
}

// A card is touched to the reader of a vending machine.
pay :: proc() {
	beep(1976, 0, .07)
	beep(2637, .085, .16)
}

// The machine wants more than is on the card.
refuse :: proc() {
	beep(415, 0, .09)
	beep(330, .13, .2)
}

// The rack of a vending machine lets go of a drink.
release_drink :: proc() {
	if s.master == 0 || s.is_muted {
		return
	}
	impact(s.master, 900, 0, .16, .04, 4)
	impact(s.master, 260, .05, .5, .09, 5)
}

// What is softer than this goes unheard, in meters per second.
@(private="file")
SOFTEST :: .16

// A drink hits the tray at `speed`. A can rings, and a bottle thuds.
knock_drink :: proc(speed: f64, is_can: bool) {
	if s.master == 0 || s.is_muted || speed < SOFTEST {
		return
	}
	hard := min(speed / 1.8, 1.2)
	// The steel of the tray, and the drink itself.
	impact(s.master, 190, 0, 1.7 * hard, .1 + .13 * hard, 5)
	if is_can {
		impact(s.master, 1480, .003, .5 * hard, .05 + .08 * hard, 8)
		impact(s.master, 3300, .002, .2 * hard, .04 + .05 * hard, 9)
	} else {
		impact(s.master, 620, .003, .55 * hard, .05 + .06 * hard, 5)
	}
}

// The flap falls shut at `speed`.
knock_flap :: proc(speed: f64) {
	if s.master == 0 || s.is_muted || speed < SOFTEST {
		return
	}
	impact(s.master, 1050, 0, .35 * min(speed, 1.6), .06, 4)
}

// The ring of a can, or the seal of a bottle.
open_drink :: proc(is_can: bool) {
	if s.master == 0 || s.is_muted {
		return
	}
	if is_can {
		impact(s.master, 3900, 0, .55, .035, 5)
		impact(s.master, 6200, .05, .3, .3, 1)
		return
	}
	for i in 0 ..< 5 {
		impact(s.master, 2700, .032 * f64(i), .2, .022, 5)
	}
}

gulp :: proc() {
	if s.master == 0 || s.is_muted {
		return
	}
	impact(s.master, 330, 0, .75, .09, 11)
	impact(s.master, 520, .07, .4, .07, 13)
}

// How loud the water is that falls from a tap, that a flush lets go, and at a urinal, up to one.
pour :: proc(tap, flush, trickle: f64) {
	if s.master == 0 {
		return
	}
	approach_level(s.tap, tap, .05)
	approach_level(s.flush, flush, .12)
	approach_level(s.trickle, trickle, .15)
}

zip :: proc() {
	if s.master == 0 || s.is_muted {
		return
	}
	LENGTH :: .32
	at := clock(s.master)
	play(&{
		bus       = s.master,
		sound     = s.noise,
		start     = at,
		offset    = rand.float64() * 4,
		duration  = LENGTH,
		speed     = 1,
		filter    = .Bandpass,
		pitch     = {{1900, at, .Jump}, {5200, at + LENGTH, .Exponential}, {}, {}},
		resonance = 5,
		level     = {{.001, at, .Jump}, {.5, at + .03, .Linear}, {.4, at + LENGTH - .05, .Linear}, {.001, at + LENGTH, .Exponential}},
	})
}

@(private="file")
beep :: proc(pitch, delay, length: f64) {
	if s.master == 0 || s.is_muted {
		return
	}
	at := clock(s.master) + delay
	play(&{
		bus      = s.master,
		start    = at,
		duration = length,
		pitch    = always(pitch),
		level    = {{.0001, at, .Jump}, {.16, at + .004, .Linear}, {.0001, at + length, .Exponential}, {}},
	})
}

// Follow whoever listens at `x` and `z`, for each frame. `nose` is the front of the train,
// `seconds` the time since the crossing, negative outside one, and `night` its darkness.
update :: proc(x, z, yaw, nose, seconds, age, night: f64) {
	if s.master == 0 || !is_running(s.master) {
		return
	}
	follow_crossing(seconds)
	now := math.smoothstep(0., 1., age)
	approach_level(s.music, 1 - now, .04)
	approach_level(s.street, (1 - now) * (1 - .991 * night), .033)
	approach_level(s.canopy, now, .08)
	approach_level(s.passage, math.pow(math.sin(age * math.PI), 2), .04)
	if now > .82 && clock(s.master) >= s.next_call && !s.is_muted {
		birdsong()
	}

	// Two of the lamps hum.
	near_lamp := min((z - 4) * (z - 4) + (x - .48) * (x - .48), (z + 28.3) * (z + 28.3) + (x + .48) * (x + .48))
	approach_level(s.hum, .0014 + .023 / (1 + near_lamp), .16)

	along := nose - z
	away := max(-along, along - model.TRAIN_LENGTH, 0)
	dx, dz := model.TRAIN_X - x, min(0, along) + max(0, along - model.TRAIN_LENGTH)
	sin, cos := math.sincos(yaw)
	approach_pan(s.train, (dx * cos - dz * sin) / math.hypot(dx, dz) * .72, .052)
	rail_joints(z, nose)
	rumble := 12 / (7 + math.hypot(dx, away))
	approach_level(s.train, rumble * max(0, 1 - away / 100), .082)
}

// Uniform between -1 and 1.
@(private, require_results)
make_noise :: proc(count: int, seed: ^model.Random) -> []f32 {
	samples := make([]f32, count)
	for &sample in samples {
		sample = f32(model.random(seed) * 2 - 1)
	}
	return samples
}

@(private="file")
wind :: proc(bus: Bus, pitch, level, rate, drift: f64) {
	play(&{
		bus       = bus,
		sound     = s.noise,
		loops     = true,
		offset    = rate * 19, // Elsewhere in the noise for each layer.
		duration  = math.INF_F64,
		speed     = 1,
		filter    = .Bandpass,
		pitch     = always(pitch),
		resonance = .85 if bus == s.train else 1.25,
		sway      = {rate, drift},
		level     = always(level),
	})
}

// A short burst of noise, after `delay`.
@(private="file")
impact :: proc(bus: Bus, cutoff, delay, level, length, resonance: f64) {
	at := clock(bus) + delay
	play(&{
		bus       = bus,
		sound     = s.noise,
		start     = at,
		offset    = rand.float64() * 4,
		duration  = length + .01,
		speed     = 1,
		filter    = .Lowpass,
		pitch     = always(cutoff * (.96 + rand.float64() * .09)),
		resonance = resonance,
		level     = {{.001, at, .Jump}, {level, at + .005, .Linear}, {.001, at + length, .Exponential}, {}},
	})
}

@(private="file")
splash :: proc(speed, wet, side: f64) {
	// Nine equal slots, each including the spray and the release of the sole.
	SLOTS :: 9
	choices: [dynamic; SLOTS]int
	search: for slot in 0 ..< SLOTS {
		for heard in s.recent {
			if slot == heard {
				continue search
			}
		}
		append(&choices, slot)
	}
	slot := choices[int(rand.float64() * f64(len(choices)))]
	s.recent[s.next_recent] = slot
	s.next_recent = (s.next_recent + 1) % len(s.recent)
	length := s.puddle_length / SLOTS
	play(&{
		bus      = s.canopy,
		sound    = s.puddles,
		start    = clock(s.canopy),
		offset   = f64(slot) * length,
		duration = length,
		speed    = .85 + .049 * speed + .09 * rand.float64(),
		level    = always(wet * math.pow(speed / 1.69, .61) * (1.01 + .12 * rand.float64())),
		pan      = .12 * math.sign(side),
	})
}

@(private="file")
birdsong :: proc() {
	now := clock(s.canopy)
	s.next_call = now + 3.8 + rand.float64() * 8
	pan := rand.float64() * 1.75 - .875
	base := 1750 + rand.float64() * 990
	level := .016 + rand.float64() * .025
	notes := []f64{1, 1.17, .91} if rand.float64() < .42 else {.87, 1.14, 1.08, 1.22, .97}
	for note, i in notes {
		at, pitch := now + f64(i) * .164, base * note
		play(&{
			bus      = s.canopy,
			start    = at,
			duration = .15,
			pitch    = {
				{pitch * .83, at, .Jump},
				{pitch * 1.07, at + .052, .Exponential},
				{pitch * (.97 if i % 2 == 0 else .76), at + .141, .Exponential},
				{},
			},
			level    = {
				{0, at, .Jump},
				{level * (1 - .095 * f64(i)), at + .032, .Linear},
				{.0001, at + .142, .Exponential},
				{},
			},
			pan      = pan,
		})
	}
}

// Wheels pass the joints of the track.
@(private="file")
rail_joints :: proc(z, nose: f64) {
	SPEED_OF_SOUND :: 343
	from := s.previous_nose
	s.previous_nose = nose
	if s.is_muted || nose <= from || nose - from > 2 {
		return
	}
	// Each 20 m car has two bogies. Only the closest few track joints carry.
	for joint := -75.; joint <= 75; joint += 25 {
		distance := abs(z - joint)
		passed := nose - joint
		if distance > 31 || passed < 0 || passed >= model.TRAIN_LENGTH {
			continue
		}
		car := joint + 20 * math.floor(passed / 20)
		for axle in ([?]f64{2.34, 4.32, 15.68, 17.66}) {
			if from >= car + axle || nose < car + axle {
				continue
			}
			level := (.84 + rand.float64() * .30) / (1 + .021 * distance * distance)
			delay := distance / SPEED_OF_SOUND
			impact(s.train, 234, delay, 1.56 * level, .222, 6)
			impact(s.train, 1940, delay + .004, .186 * level, .098, 5)
			impact(s.train, 790, delay + .026, .112 * level, .231, 14)
		}
	}
}

// Keep the music at `seconds`, also after a pause or a slow frame.
@(private="file")
follow_crossing :: proc(seconds: f64) {
	now := clock(s.music)
	if s.playback != 0 && (seconds < 0 || abs(now - s.started_at - seconds) > .18) {
		stop(s.playback)
		s.playback = 0
	}
	if s.cue != 0 && s.playback == 0 && seconds >= 0 && seconds < s.cue_length {
		s.started_at = now - seconds
		s.playback = play(&{bus = s.music, sound = s.cue, offset = seconds, duration = s.cue_length, speed = 1})
	}
}
