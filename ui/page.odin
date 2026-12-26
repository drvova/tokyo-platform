#+build js
package ui

import "base:runtime"

foreign import page "page"

@(default_calling_convention = "contextless", private)
foreign page {
	// Set a property of the element, unless it is that already: screen readers would say
	// it again.
	write :: proc(selector, property, text: string) ---
}

@(private, rodata)
places := [Place]struct {
	selector, property: string,
}{
	.Title              = {"title", "textContent"},
	.Canvas             = {"canvas", "ariaLabel"},
	.Year               = {"#year", "textContent"},
	.Era                = {"#era", "textContent"},
	.Destination        = {"#destination", "textContent"},
	.Mobile_Destination = {"#mobileCross", "textContent"},
	.Reflections        = {"#reflectionTitle", "textContent"},
	.Planar             = {"#planar", "textContent"},
	.Automatic_Ratio    = {"#ratioAuto", "textContent"},
	.Crouch             = {"#btnCrouch", "ariaLabel"},
	.Mute               = {"#btnMute", "ariaLabel"},
	.Restart            = {"#btnRestart", "ariaLabel"},
	.Stats              = {"#btnPerf", "ariaLabel"},
	.Camera             = {"#cameraStatus", "textContent"},
	.Avatar             = {"#avatarStatus", "textContent"},
}

@(private)
u: Ui

main :: proc() {}

@(private)
write_all :: proc() {
	buffer: [8]byte
	for text, place in texts(u, buffer[:]) {
		if place != .Avatar {
			write(places[place].selector, places[place].property, text)
		}
	}
}

// Before any other. `knows_way` is whether the visitor has travelled by hand before.
@(export)
ui_start :: proc "c" (language: Language, touch, in_future, knows_way: b32) {
	context = runtime.default_context()
	ui_init(&u, language, bool(touch), bool(in_future), bool(knows_way))
	write_all()
}

@(export)
ui_speak :: proc "c" (language: Language) {
	context = runtime.default_context()
	u.language = language
	write_all()
}

// For each frame. Returns what to show.
@(export)
ui_display :: proc "c" (seconds, age: f64, future: b32) -> Shows {
	context = runtime.default_context()
	if travel(&u, seconds, age, bool(future)) {
		write_all()
	}
	return shows(u, seconds)
}

// The visitor travels by hand.
@(export)
ui_travelled :: proc "c" () {
	u.knows_way = true
}

@(export)
ui_restart :: proc "c" () {
	u.has_crossed = false
}

@(export)
ui_camera :: proc "c" (status: Camera) {
	context = runtime.default_context()
	u.camera = status
	write_all()
}

@(export)
ui_avatar :: proc "c" (status: Avatar) {
	write(places[.Avatar].selector, places[.Avatar].property, avatar[status][u.language])
}
