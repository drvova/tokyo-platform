package vrm

// A material as MToon has it.
Material :: struct {
	is_unlit:                      bool, // Only its color counts.
	order:                         int, // The lowest is drawn first.
	veil:                          Veil,
	is_two_sided:                  bool,
	outline:                       Outline,
	cutoff:                        f64, // Of the opacity. Negative without one.
	toony:                         f64,
	shift, shift_strength:         f64,
	rim_lift, rim_power, rim_lit:  f64,
	outline_width, outline_lit:    f64,
	normal_strength:               f64,
	glow_strength:                 f64,
	scroll, scroll_speed:          [2]f64, // How far the maps have moved, and per second.
	turn, turn_speed:              f64,
	wrap:                          Wrap,
	maps:                          [Map_Slot]int, // Into the model's pictures, or `NONE`.
	rest, now:                     Finish,
}

// What expressions can change.
Finish :: struct {
	tints:    [Tint]Vector, // Linear.
	opacity:  f64,
	placings: [Map_Slot]Placing,
}

Tint :: enum {
	Color,
	Shade,
	Glow,
	Matcap,
	Rim,
	Outline,
}

Map_Slot :: enum {
	Color,
	Normal,
	Glow,
	Shade,
	Shift,
	Rim,
	Matcap,
	Outline_Width,
	Scroll_Mask,
}

// How an image lies on the surface.
Placing :: struct {
	offset, scale: [2]f64,
	rotation:      f64,
}

Veil :: enum {
	None,
	Sheer, // Blends over what is behind it.
	Dense, // Also hides what is drawn behind it later.
}

Outline :: enum {
	None,
	World, // As wide wherever it is.
	Screen, // As wide on the screen.
}

Wrap :: enum {
	Repeat,
	Mirror,
	Clamp,
}
