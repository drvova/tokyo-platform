#+build js
package ui

import "../web"

// Where each text goes. The others are labels for screen readers.
@(private, rodata)
places := [Place]struct {
	selector: string,
	is_label: bool,
}{
	.Title              = {"title", false},
	.Canvas             = {"canvas", true},
	.Year               = {"#year", false},
	.Era                = {"#era", false},
	.Destination        = {"#destination", false},
	.Mobile_Destination = {"#mobileCross", false},
	.Reflections        = {"#reflectionTitle", false},
	.Planar             = {"#planar", false},
	.Automatic_Ratio    = {"#ratioAuto", false},
	.Crouch             = {"#btnCrouch", true},
	.Mute               = {"#btnMute", true},
	.Restart            = {"#btnRestart", true},
	.Stats              = {"#btnPerf", true},
	.Camera             = {"#cameraStatus", false},
	.Avatar             = {"#avatarStatus", false},
	.Offer              = {"#offerText", false},
	.Drink              = {"#drinkText", false},
	.Keep               = {"#keepText", false},
}

@(private)
u: Ui

// Leaves what is there already: screen readers would say it again.
@(private)
write :: proc(place: Place, text: string) {
	element := web.ask(web.get(web.global, "document"), "querySelector", places[place].selector)
	if places[place].is_label {
		if web.get_text(element, "ariaLabel") != text {
			web.set(element, "ariaLabel", text)
		}
	} else if web.get_text(element, "textContent") != text {
		web.set(element, "textContent", text)
	}
}

@(private)
write_all :: proc() {
	buffer: [BUFFER_SIZE]byte
	for text, place in texts(u, buffer[:]) {
		if place != .Avatar {
			write(place, text)
		}
	}
}

// Before any other. `knows_way` is whether the visitor has travelled by hand before.
start :: proc(language: Language, touch, in_future, knows_way: bool) {
	ui_init(&u, language, touch, in_future, knows_way)
	write_all()
}

speak :: proc(language: Language) {
	u.language = language
	write_all()
}

// For each frame. Returns what to show.
display :: proc(seconds, age: f64, future: bool, goods: Goods) -> Shows {
	has_changed := u.goods != goods
	u.goods = goods
	if travel(&u, seconds, age, future) || has_changed {
		write_all()
	}
	return shows(u, seconds)
}

// The visitor travels by hand.
travelled :: proc() {
	u.knows_way = true
}

restart :: proc() {
	u.has_crossed = false
}

show_camera :: proc(status: Camera) {
	u.camera = status
	write_all()
}

// Nothing without a status.
show_avatar :: proc(status: Maybe(Avatar)) {
	shown, ok := status.?
	write(.Avatar, avatar[shown][u.language] if ok else "")
}

// The visitor's avatar has loaded from this file.
show_avatar_name :: proc(name: string) {
	write(.Avatar, name)
}
