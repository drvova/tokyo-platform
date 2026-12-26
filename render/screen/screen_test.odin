#+build !js
package screen

import "core:testing"

@(test)
pixels_follow_the_screen_up_to_a_limit :: proc(t: ^testing.T) {
	testing.expect_value(t, fit({1000, 600}, 1, 0, false).size, [2]u32{1000, 600})
	testing.expect_value(t, fit({1000, 600}, 3, 0, false).size, [2]u32{1600, 960})
	testing.expect_value(t, fit({800, 400}, 3, 0, true).size, [2]u32{1080, 540})
	large := fit({3840, 2160}, 1, 0, false).size
	testing.expect(t, abs(int(large.x * large.y) - 3_500_000) < 6000)
}

@(test)
visitors_choose_the_pixels_except_on_phones :: proc(t: ^testing.T) {
	testing.expect_value(t, fit({3840, 2160}, 1, 2, false).size, [2]u32{7680, 4320})
	testing.expect_value(t, fit({5000, 1000}, 1, 2, false).size, [2]u32{8192, 1639})
	testing.expect_value(t, fit({800, 400}, 1, 2, true).size, [2]u32{800, 400})
}

@(test)
upright_windows_see_more :: proc(t: ^testing.T) {
	testing.expect_value(t, fit({500, 500}, 1, 0, false).fov, 67)
	testing.expect_value(t, fit({1000, 500}, 1, 0, false).fov, 59)
	testing.expect_value(t, fit({4000, 500}, 1, 0, false).fov, 52)
	testing.expect_value(t, fit({500, 1000}, 1, 0, true).fov, 82)
}
