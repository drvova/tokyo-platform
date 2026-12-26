#+private file
package model

import "core:math"

SILVER :: Paint{0xc1c4c1, .39, .57, 0}
SHADE :: Paint{0x7e8584, .42, .7, 0}
EDGE :: Paint{0xced3cf, .29, .76, 0}
RUBBER :: Paint{0x1b2122, .49, .2, 0}
ENAMEL :: Paint{0xe3e1d4, .38, .24, 0}
SEATS :: Paint{0x815448, .76, 0, 0}
ORANGE :: Paint{0xdf5412, .44, .24, 0}
DARK :: Paint{0x343536, .59, .54, 0}
WARM :: Paint{0xfff6df, .46, .07, 1.67}
WINDSCREEN :: Paint{0x233238, .16, .55, 0}
CARS :: 12

Art :: struct {
	destination, notice, number: ^Material,
	glass:                       ^Material,
}

chassis :: proc(g: ^Node, power: bool) {
	box(g, DARK, 0, -.126, 0, 2.69, .284, 19.57)
	box(g, SHADE, 0, -.352, .42, 2.34, .448, 7.13)
	for z in ([?]f64{-6.67, 6.67}) {
		box(g, DARK, 0, -.559, z, 1.76, .489, 3.24)
		for k in ([?]f64{-1, 1}) {
			dz := z + k * .99
			rod(g, DARK, -.689, -.68, dz, .689, -.68, dz, .416, 16)
			rod(g, SHADE, -.821, -.68, dz, .821, -.68, dz, .18, 12)
		}
	}
	slab(g, SILVER, 0, 2.496, 0, 2.849, .46, 19.55, .213)
	box(g, SHADE, 0, 2.785, 0, 1.84, .204, 4.9)
	box(g, SILVER, 0, 2.897, 0, 1.789, .042, 4.64)
	for i in -12 ..= 12 {
		box(g, DARK, 0, 2.801, f64(i) * .176, 1.848, .107, .081)
	}
	if power {
		box(g, DARK, 0, 2.744, 5.72, 1.629, .144, 1.994)
		for s in ([?]f64{-1, 1}) {
			x := s * .24
			rod(g, DARK, x, 2.785, 5.34, x, 3.43, 6.71, .046)
			rod(g, DARK, x, 3.43, 6.71, x, 3.935, 5.47, .032)
			rod(g, SHADE, x, 3.43, 6.71, x, 3.924, 5.71, .021)
		}
		for k in ([?]f64{-1, 1}) {
			rod(g, DARK, -.786, 3.97, 5.6 + k * .129, .786, 3.97, 5.6 + k * .129, .025)
		}
	}
}

// Geometry inside the cars continues behind the tinted sliding windows.
carriage :: proc(g: ^Node, i: int, art: Art) {
	chassis(g, i % 3 == 2)
	PLATES := [CARS]string{"car-1", "car-2", "car-3", "car-4", "car-5", "car-6", "car-7", "car-8", "car-9", "car-10", "car-11", "car-12"}
	plate := label(PLATES[i])
	cab := i == 0 || i == CARS - 1
	for s in ([?]f64{-1, 1}) {
		side := group(g, s * 1.426, 0, 0, s * math.PI / 2)
		box(side, SILVER, 0, .332, 0, 19.511, .802, .044)
		box(side, SILVER, 0, 2.141, 0, 19.501, .531, .054)
		box(side, ORANGE, 0, .462, .025, 19.52, .216, .011)
		box(side, ORANGE, 0, 2.348, .031, 19.52, .044, .008)
		box(side, EDGE, 0, .032, .047, 19.53, .049, .054)
		rod(side, WARM, -9.653, 2.196, -.754, 9.653, 2.196, -.754, .037)
		for t in ([?]f64{-1, 1}) {
			box(side, SILVER, 9.132 * t, 1.288, 0, 1.244, 1.31, .057)
		}
		for x in ([?]f64{-7.5, -2.5, 2.5, 7.5}) {
			box(side, SILVER, x, 1.323, 0, 2.061, 1.22, .058)
			box(side, RUBBER, x, 1.065, .036, 1.397, 2.075, .038)
			for d in ([?]f64{-1, 1}) {
				px := x + .34 * d
				box(side, SHADE, px, 1.067, .063, .656, 2.034, .029)
				box(side, EDGE, px, 1.062, .08, .638, 1.997, .01)
				slab(side, RUBBER, px, 1.362, .095, .463, 1.058, .039, .019)
				box(side, WINDSCREEN, px, 1.36, .119, .402, .976, .015)
				box(side, ENAMEL, px, 1.255, .129, .391, .093, .004)
				box(side, ORANGE, px, 1.257, .132, .381, .026, .003)
				box(side, SHADE, px + d * .307, 1.057, .087, .024, 2, .025)
				box(side, RUBBER, px + d * .374, .89, .079, .026, .26, .012)
			}
			box(side, DARK, x, 2.18, .041, .056, .122, .042)
			box(side, Paint{0xd47345, .26, .32, 0}, x, 2.188, .066, .04, .064, .021)
		}
		for x in ([?]f64{-5, 0, 5}) {
			box(side, SEATS, x, .445, -2.383, 3.289, .173, .516)
			box(side, SEATS, x, .729, -2.574, 3.292, .526, .126)
			for y in ([?]f64{.749, 1.858}) {
				box(side, RUBBER, x, y, .019, 3.005, .066, .053)
			}
			for d in ([?]f64{-1, 1}) {
				box(side, art.glass, x + d * .741, 1.306, .032, 1.47, 1.08, .012)
				box(side, SHADE, x + d * 1.464, 1.306, .035, .039, 1.124, .051)
				rod(side, EDGE, x + d * 1.487, .343, -.457, x + d * 1.487, 2.201, -.457, .021)
			}
			box(side, RUBBER, x, 1.298, .048, .051, 1.092, .041)
			box(side, EDGE, x + .004, 1.29, .069, .023, 1.094, .015)
			box(side, SHADE, x, 1.004, .039, 2.93, .024, .022)
			for j in -3 ..= 3 {
				dx := x + .386 * f64(j)
				box(side, ENAMEL, dx, 2.033, -.726, .028, .297, .025)
				rod(side, ENAMEL, dx, 1.909, -.726, dx - .062, 1.808, -.726, .014, 5)
				rod(side, ENAMEL, dx, 1.909, -.726, dx + .062, 1.808, -.726, .014, 5)
				box(side, ENAMEL, dx, 1.808, -.726, .125, .022, .023)
			}
		}
		sheet(side, art.destination, 4.383, 2.122, .06, 1.39, .244)
		sheet(side, art.notice, -5.963, 1.236, .058, .46, .287)
		sheet(side, plate, 8.435, 1.809, .056, .228, .228)
		if cab {
			end := -s if i == 0 else s
			box(side, RUBBER, end * 9.082, 1.406, .04, .692, 1.268, .042)
			box(side, WINDSCREEN, end * 9.082, 1.418, .067, .642, 1.184, .025)
		}
	}
	for d in ([?]f64{-1, 1}) {
		box(g, SHADE, 0, 1.203, d * 9.702, 2.815, 2.435, .079)
		if (i == 0 && d == 1) || (i == CARS - 1 && d == -1) {
			continue
		}
		box(g, RUBBER, 0, 1.028, d * 9.862, 1.876, 2.269, .274)
		for j in 0 ..< 3 {
			box(g, DARK, 0, 1.056, d * (9.775 + f64(j) * .092), 1.972, 2.367, .045)
		}
	}
	if cab {
		nose_end(g, i == 0, art)
	}
}

nose_end :: proc(g: ^Node, lead: bool, art: Art) {
	n := group(g, 0, 0, 9.75 if lead else -9.75, 0 if lead else math.PI)
	slab(n, ENAMEL, 0, 1.273, 0, 2.88, 2.758, .449, .204)
	slab(n, RUBBER, 0, 1.564, .175, 2.694, 2.035, .195, .095)
	slab(n, WINDSCREEN, 0, 1.532, .25, 2.543, 1.325, .085, .038)
	box(n, SHADE, 0, 1.532, .302, .042, 1.336, .025)
	box(n, ORANGE, 0, .425, .231, 2.727, .38, .033)
	box(n, SHADE, 0, -.187, .01, 2.564, .388, .272)
	box(n, DARK, 0, -.184, .198, .698, .457, .262)
	sheet(n, art.destination, .089, 2.371, .287, 1.428, .246)
	sheet(n, art.number, -.898, .739, .289, .571, .173)
	for s in ([?]f64{-1, 1}) {
		box(n, Paint{0xffefc5, .2, .2, 6.3} if lead else Paint{0xcb2208, .2, .2, 3}, s * 1.012, 2.363, .279, .29, .142, .021)
		rod(n, RUBBER, s * .713, .939, .316, s * .366, 1.296, .316, .019)
		box(n, DARK, s * .488, 1.171, .339, .734, .032, .026, 0, 0, s * .211)
		box(n, EDGE, s * .835, -.485, .026, .689, .352, .257, .34)
	}
}

// Twelve cars, with the leading nose at the origin.
@(private="package")
build_train :: proc(root: ^Node) {
	art := Art{
		destination = label("train-destination", 1.65),
		notice      = label("train-notice"),
		number      = label("train-number", 1.65),
		glass       = new_material({
			tint        = linear(0x1a373b),
			roughness   = .12,
			metalness   = .33,
			opacity     = .56,
			transparent = true,
		}),
	}
	for i in 0 ..< CARS {
		carriage(group(root, 0, 0, -10 - f64(i) * 20), i, art)
	}
}
