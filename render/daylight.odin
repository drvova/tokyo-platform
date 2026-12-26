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
		fog_color   = {.65, .556, .46},
		fog_density = .0076,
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
		probes      = .Afterlight,
		panorama    = .Summer,
		half_width  = 54,
		bottom      = -38,
		top         = 38,
	},
}
