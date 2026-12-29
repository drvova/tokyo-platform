/*
What the page says around the picture, in Japanese and English, and when it does.

Whatever has to show without this package, such as that it could not load, is in
index.html.
*/
package ui

import "../benches"
import "../restroom"
import "../vending"
import "core:fmt"
import "core:math"
import "core:strconv"

Ui :: struct {
	language:    Language,
	has_touch:   bool,
	age:         f64, // From 0 in 2026 to 1 in 2126.
	is_leaving:  bool, // For 2126, or already there.
	has_crossed: bool, // To 2126, in this playthrough.
	has_arrived: bool, // There just now, by crossing.
	knows_way:   bool, // Has once travelled by hand.
	travels_to:  f64, // Seconds.
	camera:      Maybe(Camera), // Nil until there is one.
	using goods: Goods,
}

// What the visitor can do about drinks, benches and in the toilets.
Goods :: struct {
	offer:    Maybe(vending.Offer),
	seat:     benches.Offer, // While there is no other.
	fixture:  restroom.Offer, // While there is neither.
	card:     int, // What is left on it, in yen.
	drink:    Maybe(vending.Drink), // In hand, to drink.
	keep:     vending.Keep, // About a drink that is left, or could be.
	is_aimed: bool, // The middle of the picture chooses what is offered.
}

// What only shows at times.
Show :: enum {
	Reflections,
	Way_Back, // The button of phones that travels.
	Return_Hint,
	Date,
	Offer,
	Aim, // The middle of the picture.
	Drink,
	Keep,
	Keeps, // Something can be done about that.
}
Shows :: bit_set[Show]

ui_init :: proc(u: ^Ui, language: Language, has_touch, in_future, knows_way: bool) {
	u^ = {
		language    = language,
		has_touch   = has_touch,
		age         = f64(int(in_future)),
		is_leaving  = in_future,
		has_crossed = in_future,
		knows_way   = knows_way,
	}
}

// Returns whether the texts have changed.
travel :: proc(u: ^Ui, seconds, age: f64, is_leaving: bool) -> bool {
	if u.age == age && u.is_leaving == is_leaving {
		return false
	}
	// The date stays a little after the last change.
	DATE_SECONDS :: 2.15
	u.travels_to = seconds + DATE_SECONDS
	u.age = age
	u.is_leaving = is_leaving
	// Only a completed crossing can prompt. Loading directly in 2126 doesn't count.
	u.has_arrived = age == 1 && is_leaving
	u.has_crossed |= age == 1
	return true
}

@(require_results)
shows :: proc(u: Ui, seconds: f64) -> (s: Shows) {
	if u.age > 0 {
		s += {.Reflections}
	}
	if u.has_crossed {
		s += {.Way_Back}
	}
	if u.has_arrived && !u.knows_way {
		s += {.Return_Hint}
	}
	if seconds < u.travels_to {
		s += {.Date}
	}
	if u.offer != nil || u.seat != .None || u.fixture != .None {
		s += {.Offer, .Aim} if u.is_aimed && u.seat != .Rise && u.fixture != .Finish else {.Offer}
	}
	if u.drink != nil {
		s += {.Drink}
	}
	switch u.keep.kind {
	case .None:
	case .Leave, .Take:              s += {.Keep, .Keeps}
	case .Found, .No_Room, .Bag_Full: s += {.Keep}
	}
	if u.keep.kind != .None && u.is_aimed {
		s += {.Aim}
	}
	return
}

// Room for the texts with numbers or names in them.
BUFFER_SIZE :: 440

// All but that of the avatar, which passes. Some are in `buffer`, of `BUFFER_SIZE`.
@(require_results)
texts :: proc(u: Ui, buffer: []byte) -> (t: [Place]string) {
	l := u.language
	for words, place in labels {
		t[place] = words[l]
	}
	t[.Title] = (future_title if u.age >= .5 else present_title)[l]
	t[.Canvas] = (touch_canvas if u.has_touch else canvas)[l]
	t[.Year] = strconv.write_int(buffer[:8], 2026 + i64(math.round(u.age * 100)), 10)
	switch u.age {
	case 0: t[.Era] = present[l]
	case 1: t[.Era] = future[l]
	case:   t[.Era] = station[l]
	}
	t[.Destination] = (back if u.is_leaving else forward)[l]
	t[.Mobile_Destination] = t[.Destination]
	if status, ok := u.camera.?; ok {
		t[.Camera] = camera[status][l]
	}
	t[.Offer] = seating[u.seat][l] if u.seat != .None else washing[u.fixture][l]
	if offer, ok := u.offer.?; ok {
		name := drinks[offer.drink][l]
		room := buffer[8:200]
		switch offer.kind {
		case .Sale:     t[.Offer] = fmt.bprintf(room, buying[l], name, offer.price, u.card)
		case .Too_Dear: t[.Offer] = fmt.bprintf(room, too_dear[l], name, offer.price, u.card)
		case .Bag_Full: t[.Offer] = bag_full[l]
		case .Top_Up:   t[.Offer] = fmt.bprintf(room, topping_up[l], offer.price, u.card)
		}
	}
	if drink, ok := u.drink.?; ok {
		t[.Drink] = fmt.bprintf(buffer[200:320], drinking[l], drinks[drink][l])
	}
	if u.keep.kind != .None {
		t[.Keep] = fmt.bprintf(buffer[320:], keeping[u.keep.kind][l], drinks[u.keep.drink][l])
	}
	return
}
