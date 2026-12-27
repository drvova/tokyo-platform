package render

// The two years the station can be seen in. The page calls them by number.
@(private)
Era :: enum i32 {
	Present, // 2026, at sunrise.
	Future, // 2126, in summer.
}

@(private)
Daylight :: struct {
	direction:         [3]f32, // Towards the sun. Not normalized.
	power:             [3]f32,
	fog_color:         [3]f32,
	fog_density:       f32,
	fog_glow:          [3]f32, // Added towards the sun.
	fog_height:        f32, // Meters up at which a little over a third of it is left.
	probes, panorama:  Asset,
	// Extent of the shadow map around the platform, in meters across the sunlight.
	half_width:        f32,
	bottom, top:       f32,
}

@(private, rodata)
daylights := [Era]Daylight {
	.Present = {
		direction   = {.55, .245, -.8},
		power       = {15.8, 9.18, 4.77},
		fog_color   = {.56, .52, .49},
		fog_density = .0076,
		fog_glow    = {.78, .43, .13},
		fog_height  = 34,
		probes      = .Daylight,
		panorama    = .Sunrise,
		half_width  = 46,
		bottom      = -22,
		top         = 24,
	},
	.Future = {
		direction   = {.729, 1, .534},
		power       = {9.6, 9.26, 8.12},
		fog_color   = {.255, .529, .83},
		fog_density = .0079,
		fog_glow    = {.23, .19, .1},
		fog_height  = 48,
		probes      = .Afterlight,
		panorama    = .Summer,
		half_width  = 54,
		bottom      = -38,
		top         = 38,
	},
}
