package render

import "core:math"
import "core:math/linalg"

// As in sim/purchase.odin.
Button :: struct {
	at:           [3]f64,
	out:          f64,
	is_wide:      bool,
	pressed, lit: f64,
	is_refused:   bool,
}

// Show `button` pressed and lit from the next frame on, or none.
light_button :: proc(button: Maybe(Button)) {
	TRAVEL :: .009
	// What it adds to the button's own light.
	SOLD, REFUSED :: [3]f32{3.4, 4.6, 4.0}, [3]f32{8, .3, .12}
	SIZE, WIDE :: [2]f32{.034, .019}, [2]f32{.06, .035}
	b, ok := button.?
	if !ok {
		r.button = {}
		return
	}
	// The first of it is the easiest to see.
	light := f32(math.pow(b.lit, 1.4))
	r.button = {
		at     = linalg.array_cast(b.at, f32),
		travel = 0 if b.is_wide else f32(b.out * b.pressed * TRAVEL),
		light  = light * (REFUSED if b.is_refused else SOLD),
		per    = 1 / (WIDE if b.is_wide else SIZE),
	}
}

// Show the flap that hangs from `at` as far open as `angle`, in radians, towards `out` along X.
// Without one, all are closed.
swing_flap :: proc(at: [3]f64, out, angle: f64) {
	r.flap = {at = linalg.array_cast(at, f32), turn = {f32(out * math.sin(angle)), f32(1 - math.cos(angle))}}
}
