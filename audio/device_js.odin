package audio

foreign import device "audio"

// The Web Audio API of the browser, which mixes on a thread of its own.
@(default_calling_convention = "contextless", private)
foreign device {
	// What everyone hears. Only answers to a click or key.
	open_speakers :: proc() -> Bus ---
	// Two channels to `record`.
	open_recording :: proc(frames: i32, rate: f64) -> Bus ---
	// Mixes everything played on it so far, faster than it sounds. Answered by
	// `audio_recorded`.
	record :: proc(recording: Bus) ---
	// For playing on `bus`. Answered by `audio_loaded`, unless the file is missing.
	load_sound :: proc(bus: Bus, name: string) ---
	// Copies the channels, one after the other.
	new_sound :: proc(samples: []f32, channels: i32, rate: f64) -> Sound ---
	// What is playing it still does.
	forget_sound :: proc(sound: Sound) ---

	// Mixes into `parent`.
	new_bus :: proc(parent: Bus, level: f64, pans := b32(false)) -> Bus ---
	// Sends `bus` through a room as well, on its way to `to`.
	add_echo :: proc(bus, to: Bus, room: Sound, level: f64) ---
	// Get closer to `target`, by 63 % in `seconds`.
	approach_level :: proc(bus: Bus, target, seconds: f64) ---
	approach_pan :: proc(bus: Bus, target, seconds: f64) ---

	play :: proc(voice: ^Voice) -> Playback ---
	stop :: proc(playback: Playback) ---

	sample_rate :: proc(bus: Bus) -> f64 ---
	// Seconds, which stand still while it is paused.
	clock :: proc(bus: Bus) -> f64 ---
	is_running :: proc(bus: Bus) -> b32 ---
	resume :: proc(bus: Bus) ---
	pause :: proc(bus: Bus) ---
}
