#+build !js
package liquid

import "core:math"
import "core:math/linalg"
import "core:testing"

import "../../vending"

@(test)
as_much_of_it_however_the_bottle_is_turned :: proc(t: ^testing.T) {
	Vessel :: struct {
		outline: [][2]f64,
		brim:    f64,
		volume:  [2]f64, // Between these, in milliliters.
	}
	for v in ([?]Vessel{{vending.bottle[:], vending.BRIM, {400, 520}}, {vending.can[:], vending.CAN_BRIM, {340, 420}}}) {
		full := below(v.outline, {0, 1, 0}, v.brim)
		testing.expectf(t, full * 1e6 > v.volume[0] && full * 1e6 < v.volume[1], "%v ml", full * 1e6)
		for share in ([?]f64{0, .05, 1. / 3, 2. / 3, 1}) {
			for angle in 0 ..= 12 {
				sin, cos := math.sincos(f64(angle) * math.PI / 12)
				up := [3]f64{sin * .6, cos, sin * .8}
				testing.expectf(t, abs(below(v.outline, up, level(v.outline, v.brim, share, up)) - share * full) < full * .001, "%v at %v", share, up)
			}
		}
		testing.expect(t, abs(level(v.outline, v.brim, 1, {0, 1, 0}) - v.brim) < .002)
		testing.expect(t, level(v.outline, v.brim, 0, {0, 1, 0}) < .0015)
	}
}

@(test)
it_sloshes_and_calms :: proc(t: ^testing.T) {
	// At any frame rate.
	for rate in ([?]f64{14, 30, 60, 144}) {
		s: Slosh
		_ = sway(&s, 0, 0)
		at: [3]f64
		steepest: f64
		first: f64
		// Set off to walk, then stop.
		for frame in 0 ..< int(rate * 5) {
			if f64(frame) < rate * 2 {
				at.x += 1.69 / rate
			}
			up := sway(&s, at, 1 / rate)
			testing.expect(t, abs(linalg.length(up) - 1) < 1e-9)
			if first == 0 {
				first = up.x
			}
			if f64(frame) < rate * .5 {
				steepest = max(steepest, abs(up.x))
			}
			if f64(frame) == rate * 2 - 1 || f64(frame) == rate * 5 - 1 {
				testing.expectf(t, abs(up.x) < .03, "still %v at %v", up, rate)
			}
		}
		// It stays behind, so its surface leans forward and is higher at the back.
		testing.expectf(t, first > 0 && steepest > .2, "%v, %v at %v", first, steepest, rate)
	}
	s: Slosh
	_ = sway(&s, 0, .016)
	testing.expect_value(t, sway(&s, {5, 0, 0}, .016), [3]f64{0, 1, 0})
}
