/*
What the page says around the picture, in Japanese and English, and when it does.

Whatever has to show without this package, such as that it could not load, is in
index.html.
*/
package ui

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
	offer:       Maybe(Offer),
}

// A drink that the visitor can buy for `price` yen, or that is in hand already.
Offer :: struct {
	drink: vending.Drink,
	price: Maybe(int),
}

// What only shows at times.
Show :: enum {
	Reflections,
	Way_Back, // The button of phones that travels.
	Return_Hint,
	Date,
	Offer,
	Aim, // The middle of the picture, which chooses the drink.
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
	if offer, ok := u.offer.?; ok {
		s += {.Offer, .Aim} if offer.price != nil else {.Offer}
	}
	return
}

// Room for the texts with numbers or names in them.
BUFFER_SIZE :: 128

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
	if offer, ok := u.offer.?; ok {
		name := drinks[offer.drink][l]
		if price, is_sold := offer.price.?; is_sold {
			t[.Offer] = fmt.bprintf(buffer[8:], buying[l], name, price)
		} else {
			t[.Offer] = fmt.bprintf(buffer[8:], drinking[l], name)
		}
	}
	return
}
