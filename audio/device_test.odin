#+build !js
package audio

// Stands in for device_js.odin and writes down what is played.

@(private="file")
Device :: struct {
	last:     i32,
	time:     f64,
	is_awake: bool,
	levels:   map[Bus]f64,
	played:   [dynamic]Voice,
	stopped:  [dynamic]Playback,
}

@(private)
heard: Device

@(private="file")
next :: proc() -> i32 {
	heard.last += 1
	return heard.last
}

@(private)
open_speakers :: proc() -> Bus {
	heard.is_awake = true
	return Bus(next())
}
@(private)
open_recording :: proc(frames: i32, rate: f64) -> Bus {return Bus(next())}
@(private)
record :: proc(recording: Bus, others: ..Bus) {}
@(private)
load_puddles :: proc(bus: Bus, name: string) {}
@(private)
new_sound :: proc(samples: []f32, channels: i32, rate: f64) -> Sound {return Sound(next())}
@(private)
forget_sound :: proc(sound: Sound) {}
@(private)
new_bus :: proc(parent: Bus, level: f64, pans := false) -> Bus {
	bus := Bus(next())
	heard.levels[bus] = level
	return bus
}
@(private)
add_echo :: proc(bus, to: Bus, room: Sound, level: f64) {}
@(private)
approach_level :: proc "contextless" (bus: Bus, target, seconds: f64) {
	if level, ok := &heard.levels[bus]; ok {
		level^ = target
	}
}
@(private)
approach_pan :: proc(bus: Bus, target, seconds: f64) {}
@(private)
play :: proc(voice: ^Voice) -> Playback {
	append(&heard.played, voice^)
	return Playback(next())
}
@(private)
stop :: proc(playback: Playback) {append(&heard.stopped, playback)}
@(private)
sample_rate :: proc(bus: Bus) -> f64 {return 8000}
@(private)
clock :: proc(bus: Bus) -> f64 {return heard.time}
@(private)
is_running :: proc(bus: Bus) -> bool {return heard.is_awake}
@(private)
resume :: proc "contextless" (bus: Bus) {heard.is_awake = true}
@(private)
pause :: proc "contextless" (bus: Bus) {heard.is_awake = false}
