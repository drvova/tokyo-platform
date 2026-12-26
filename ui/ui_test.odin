#+build !js
package ui

import "core:testing"

@(test)
texts_follow_the_crossing :: proc(t: ^testing.T) {
	buffer: [8]byte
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
	buffer: [8]byte
	for has_touch in ([?]bool{false, true}) {
		for age in ([?]f64{0, .4, 1}) {
			for status in Camera {
				said: [Language][Place]string
				for language in Language {
					u: Ui
					ui_init(&u, language, has_touch, false, false)
					travel(&u, 0, age, age > 0)
					u.camera = status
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
