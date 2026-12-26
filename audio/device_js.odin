package audio

// Plays with the Web Audio API of the browser, which mixes on a thread of its own.

import "../web"
import "core:math"

// A `Bus` is the GainNode of its level, kept as a value of the browser. Those that pan have
// their StereoPannerNode in `panner`. Sounds are AudioBuffers.

// What everyone hears. Only answers to a click or key.
@(private)
open_speakers :: proc() -> Bus {
	ctx := web.construct("AudioContext")
	return add_bus(ctx, web.get(ctx, "destination"), 1, false)
}

// Two channels to `record`.
@(private)
open_recording :: proc(frames: i32, rate: f64) -> Bus {
	ctx := web.construct("OfflineAudioContext", 2, f64(frames), rate)
	return add_bus(ctx, web.get(ctx, "destination"), 1, false)
}

// Mixes everything played on it so far, faster than it sounds. Answered by `music_mixed`.
// The recording and its other buses are gone after that.
@(private)
record :: proc(recording: Bus, others: ..Bus) {
	mixing := web.ask(context_of(recording), "startRendering")
	web.drop(web.Value(uintptr(recording)))
	for bus in others {
		web.drop(web.Value(uintptr(bus)))
	}
	web.then(mixing, nil, proc(_: rawptr, buffer: web.Value) {
		music_mixed(add_sound(buffer), web.get_number(buffer, "duration"))
	}, proc(_: rawptr, error: web.Value) {
		web.warn("Cannot mix the music", error)
	})
}

// For playing on `bus`. Answered by `puddles_loaded`, unless the file is missing.
@(private)
load_puddles :: proc(bus: Bus, name: string) {
	on_failed :: proc(_: rawptr, error: web.Value) {
		web.warn("Cannot load the puddles", error)
	}
	web.load(name, rawptr(uintptr(bus)), proc(bus: rawptr, file: web.Value) {
		web.then(web.ask(context_of(Bus(uintptr(bus))), "decodeAudioData", file), nil, proc(_: rawptr, buffer: web.Value) {
			puddles_loaded(add_sound(buffer), web.get_number(buffer, "duration"))
		}, on_failed)
	}, on_failed)
}

// Copies the channels, one after the other.
@(private)
new_sound :: proc(samples: []f32, channels: i32, rate: f64) -> Sound {
	length := len(samples) / int(channels)
	options := web.construct("Object")
	web.set(options, "length", f64(length))
	web.set(options, "numberOfChannels", f64(channels))
	web.set(options, "sampleRate", rate)
	buffer := web.construct("AudioBuffer", options)
	for i in 0 ..< int(channels) {
		web.call(buffer, "copyToChannel", samples[i * length:][:length], f64(i))
	}
	return add_sound(buffer)
}

// What is playing it still does.
@(private)
forget_sound :: proc(sound: Sound) {
	web.drop(web.Value(uintptr(sound)))
}

// Mixes into `parent`.
@(private)
new_bus :: proc(parent: Bus, level: f64, pans := false) -> Bus {
	return add_bus(context_of(parent), web.Value(uintptr(parent)), level, pans)
}

// Sends `bus` through a room as well, on its way to `to`.
@(private)
add_echo :: proc(bus, to: Bus, room: Sound, level: f64) {
	hall := web.ask(context_of(bus), "createConvolver")
	web.set(hall, "buffer", web.Value(uintptr(room)))
	wet := new_gain(context_of(bus), level)
	web.call(web.Value(uintptr(bus)), "connect", hall)
	web.call(hall, "connect", wet)
	web.call(wet, "connect", web.Value(uintptr(to)))
}

// Get closer to `target`, by 63 % in `seconds`.
@(private)
approach_level :: proc "contextless" (bus: Bus, target, seconds: f64) {
	web.call(web.get(web.Value(uintptr(bus)), "gain"), "setTargetAtTime", target, clock(bus), seconds)
}
@(private)
approach_pan :: proc "contextless" (bus: Bus, target, seconds: f64) {
	web.call(web.get(web.get(web.Value(uintptr(bus)), "panner"), "pan"), "setTargetAtTime", target, clock(bus), seconds)
}

@(private)
play :: proc(voice: ^Voice) -> Playback {
	ctx := context_of(voice.bus)
	source, end, pitch: web.Value
	if voice.sound != 0 {
		source = web.ask(ctx, "createBufferSource")
		end = source
		web.set(source, "buffer", web.Value(uintptr(voice.sound)))
		web.set(source, "loop", voice.loops)
		web.set(web.get(source, "playbackRate"), "value", voice.speed)
		if voice.duration < math.INF_F64 {
			web.call(source, "start", voice.start, voice.offset, voice.duration)
		} else {
			web.call(source, "start", voice.start, voice.offset)
		}
		if voice.filter != .None {
			filter := web.ask(ctx, "createBiquadFilter")
			web.set(filter, "type", "lowpass" if voice.filter == .Lowpass else "bandpass")
			web.set(web.get(filter, "Q"), "value", voice.resonance)
			pitch = web.get(filter, "frequency")
			end = web.ask(end, "connect", filter)
		}
	} else {
		source = web.ask(ctx, "createOscillator")
		end = source
		pitch = web.get(source, "frequency")
		web.call(source, "start", voice.start)
		if voice.duration < math.INF_F64 {
			web.call(source, "stop", voice.start + voice.duration)
		}
	}
	if pitch != nil {
		follow(pitch, voice.pitch)
		if voice.sway.depth != 0 {
			sway := web.ask(ctx, "createOscillator")
			web.set(web.get(sway, "frequency"), "value", voice.sway.rate)
			depth := new_gain(ctx, voice.sway.depth)
			web.call(sway, "connect", depth)
			web.call(depth, "connect", pitch)
			web.call(sway, "start")
		}
	}
	if voice.level[0].shape != .None {
		level := web.ask(ctx, "createGain")
		follow(web.get(level, "gain"), voice.level)
		end = web.ask(end, "connect", level)
	}
	if pan, ok := voice.pan.?; ok {
		panner := web.ask(ctx, "createStereoPanner")
		web.set(web.get(panner, "pan"), "value", pan)
		end = web.ask(end, "connect", panner)
	}
	web.call(end, "connect", web.Value(uintptr(voice.bus)))
	kept := web.keep(source)
	web.set(source, "onended", web.listener(proc(source: rawptr, _: web.Value) {
		web.drop(web.Value(source))
	}, rawptr(kept)))
	return Playback(uintptr(kept))
}

// Does nothing to one that has ended.
@(private)
stop :: proc(playback: Playback) {
	web.attempt(web.Value(uintptr(playback)), "stop")
}

@(private)
sample_rate :: proc "contextless" (bus: Bus) -> f64 {
	return web.get_number(context_of(bus), "sampleRate")
}

// Seconds, which stand still while it is paused.
@(private)
clock :: proc "contextless" (bus: Bus) -> f64 {
	return web.get_number(context_of(bus), "currentTime")
}

@(private)
is_running :: proc(bus: Bus) -> bool {
	return web.get_text(context_of(bus), "state") == "running"
}

@(private)
resume :: proc "contextless" (bus: Bus) {
	web.call(context_of(bus), "resume")
}

@(private)
pause :: proc "contextless" (bus: Bus) {
	web.call(context_of(bus), "suspend")
}

@(private="file")
context_of :: proc "contextless" (bus: Bus) -> web.Value {
	return web.get(web.Value(uintptr(bus)), "context")
}

@(private="file")
add_bus :: proc(ctx, parent: web.Value, level: f64, pans: bool) -> Bus {
	gain := new_gain(ctx, level)
	if pans {
		panner := web.ask(ctx, "createStereoPanner")
		web.set(gain, "panner", panner)
		web.call(gain, "connect", panner)
		web.call(panner, "connect", parent)
	} else {
		web.call(gain, "connect", parent)
	}
	return Bus(uintptr(web.keep(gain)))
}

@(private="file")
add_sound :: proc(buffer: web.Value) -> Sound {
	return Sound(uintptr(web.keep(buffer)))
}

@(private="file")
new_gain :: proc(ctx: web.Value, level: f64) -> web.Value {
	gain := web.ask(ctx, "createGain")
	web.set(web.get(gain, "gain"), "value", level)
	return gain
}

@(private="file")
follow :: proc(parameter: web.Value, curve: Curve) {
	for point in curve {
		switch point.shape {
		case .None:        return
		case .Always:      web.set(parameter, "value", point.value)
		case .Jump:        web.call(parameter, "setValueAtTime", point.value, point.time)
		case .Linear:      web.call(parameter, "linearRampToValueAtTime", point.value, point.time)
		case .Exponential: web.call(parameter, "exponentialRampToValueAtTime", point.value, point.time)
		}
	}
}
