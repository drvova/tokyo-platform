#+build !js
package ui

import "../vending"
import "core:strings"
import "core:testing"

@(test)
texts_follow_the_crossing :: proc(t: ^testing.T) {
	buffer: [BUFFER_SIZE]byte
	u: Ui
	ui_init(&u, .English, has_touch = false, in_future = false, knows_way = false)
	s := texts(u, buffer[:])
	testing.expect_value(t, s[.Year], "2026")
	testing.expect_value(t, s[.Era], "Present day")
	testing.expect_value(t, s[.Destination], "Travel to 2126")
	testing.expect(t, !travel(&u, 5, 0, false))
	testing.expect_value(t, shows(u, 5), Shows{})

	testing.expect(t, travel(&u, 10, .5, true))
	s = texts(u, buffer[:])
	testing.expect_value(t, s[.Year], "2076")
	testing.expect_value(t, s[.Era], "Kōenji")
	testing.expect_value(t, s[.Title], "Kōenji Station in Summer 2126 | Tokyo")
	testing.expect_value(t, s[.Mobile_Destination], "Back to 2026")
	testing.expect_value(t, shows(u, 12), Shows{.Reflections, .Date})

	testing.expect(t, travel(&u, 12, 1, true))
	testing.expect_value(t, shows(u, 15), Shows{.Reflections, .Way_Back, .Return_Hint})
	u.knows_way = true
	testing.expect_value(t, shows(u, 15), Shows{.Reflections, .Way_Back})
}

@(test)
starting_in_the_future_does_not_prompt :: proc(t: ^testing.T) {
	u: Ui
	ui_init(&u, .Japanese, has_touch = true, in_future = true, knows_way = false)
	testing.expect(t, !travel(&u, 0, 1, true))
	testing.expect_value(t, shows(u, 0), Shows{.Reflections, .Way_Back})
}

@(test)
nothing_is_left_untranslated :: proc(t: ^testing.T) {
	buffer: [BUFFER_SIZE]byte
	for has_touch in ([?]bool{false, true}) {
		for age in ([?]f64{0, .4, 1}) {
			for status in Camera {
				said: [Language][Place]string
				for language in Language {
					u: Ui
					ui_init(&u, language, has_touch, false, false)
					travel(&u, 0, age, age > 0)
					u.camera = status
					u.offer, u.drink = vending.Offer{.Sale, .Cola, 130}, .Cola
					u.keep = {.Leave, .Cola}
					said[language] = texts(u, buffer[:])
				}
				for place in Place {
					if place == .Year || place == .Avatar {
						continue
					}
					ja, en := said[.Japanese][place], said[.English][place]
					testing.expectf(t, ja != "" && en != "" && ja != en, "%v", place)
				}
			}
		}
	}
	for words, status in avatar {
		testing.expectf(t, words[.Japanese] != "" && words[.English] != "", "%v", status)
	}
}

@(test)
offers_name_the_drink_and_its_price :: proc(t: ^testing.T) {
	buffer: [BUFFER_SIZE]byte
	u: Ui
	ui_init(&u, .English, has_touch = false, in_future = false, knows_way = false)
	testing.expect_value(t, texts(u, buffer[:])[.Offer], "")
	testing.expect_value(t, shows(u, 5), Shows{})
	u.goods = {offer = vending.Offer{.Sale, .Green_Tea, 160}, card = 1000, is_aimed = true}
	testing.expect_value(t, texts(u, buffer[:])[.Offer], "Buy green tea · ¥160 (card ¥1000)")
	testing.expect_value(t, shows(u, 5), Shows{.Offer, .Aim})
	u.drink = .Black_Tea
	said := texts(u, buffer[:])
	testing.expect_value(t, said[.Offer], "Buy green tea · ¥160 (card ¥1000)")
	testing.expect_value(t, said[.Drink], "Drink the black tea")
	testing.expect_value(t, shows(u, 5), Shows{.Offer, .Aim, .Drink})
	u.offer = vending.Offer{kind = .Top_Up, price = 1000}
	testing.expect_value(t, texts(u, buffer[:])[.Offer], "Top up ¥1000 (card ¥1000)")
	u.offer, u.seat = nil, .Sit
	testing.expect_value(t, texts(u, buffer[:])[.Offer], "Sit down")
	testing.expect_value(t, shows(u, 5), Shows{.Offer, .Aim, .Drink})
	u.seat = .Rise
	testing.expect_value(t, shows(u, 5), Shows{.Offer, .Drink})
	u.seat = .None
	u.keep = {.Leave, .Black_Tea}
	testing.expect_value(t, texts(u, buffer[:])[.Keep], "Leave the black tea here")
	testing.expect_value(t, shows(u, 5), Shows{.Aim, .Drink, .Keep, .Keeps})
	u.keep, u.is_aimed = {.Found, .Cola}, false
	testing.expect_value(t, texts(u, buffer[:])[.Keep], "The cola you left 100 years ago")
	testing.expect_value(t, shows(u, 5), Shows{.Drink, .Keep})
	u.keep = {}
	testing.expect_value(t, shows(u, 5), Shows{.Drink})
	// Every one of them fits: whole letters only, and all of the template after the last number.
	for drink in vending.Drink {
		for words, language in too_dear {
			u.language, u.card, u.drink = language, 20000, drink
			u.offer = vending.Offer{.Too_Dear, drink, 160}
			said = texts(u, buffer[:])
			testing.expect(t, strings.has_suffix(said[.Offer], words[strings.last_index(words, "%d") + 2:]))
			testing.expect(t, strings.contains(said[.Drink], drinks[drink][language]))
			for kept, kind in keeping {
				u.keep = {kind, drink}
				last := texts(u, buffer[:])[.Keep]
				testing.expect(t, kind == .None || strings.has_suffix(last, kept[language][strings.last_index(kept[language], "%s") + 2:]))
			}
		}
	}
}
