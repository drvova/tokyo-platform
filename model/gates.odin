#+private file
package model

import "core:math"

INOX :: Paint{0xc6cbc6, .32, .69, 0}
POLISH :: Paint{0xd9dcd6, .21, .77, 0}
SATIN :: Paint{0x898981, .56, .56, 0}
BLACK :: Paint{0x202322, .75, .1, 0}
RUBBER :: Paint{0x343836, .81, .1, 0}
ORANGE :: Paint{0xe75e10, .48, .1, 0}
YELLOW :: Paint{0xfab620, .47, .1, 0}
IVORY :: Paint{0xd6d8d1, .47, .18, 0}
RED :: Paint{0xbf2314, .45, .1, 0}
LIGHT :: Paint{0xa1fdb6, .18, .15, 1.4}

Art :: struct {
	glass, boards, notice: ^Material,
	red, stop, brushed:    ^Material,
	panels:                [3]^Material,
}

gate_art :: proc() -> Art {
	art := Art{
		glass   = label("gate-glass"),
		boards  = label("gate-numbers"),
		notice  = label("gate-notice"),
		red     = label("gate-hands-off"),
		panels  = {label("gate-panel-24"), label("gate-panel-573"), label("gate-panel-4612")},
		stop    = label("gate-release"),
		brushed = label("gate-steel"),
	}
	art.glass.transparent = true
	art.glass.two_sided = true
	art.glass.roughness = .17
	art.glass.metalness = .24
	for panel in art.panels {
		panel.roughness = .5
		panel.metalness = .18
	}
	art.brushed.roughness = .35
	art.brushed.metalness = .73
	return art
}

// Sliding glazing is mounted behind the fixed faces in a black gasket.
leaf :: proc(g: ^Node, dir: f64, art: Art) {
	x := dir * .55
	sheet(g, art.glass, x, .614, 0, 1.048, .815)
	for entry in ([?][2]f64{{.171, .104}, {1.05, .126}}) {
		y, h := expand_values(entry)
		slab(g, INOX, x, y, 0, 1.089, h, .069, .008)
		box(g, BLACK, x, .984 if y > .5 else .226, .003, 1.08, .014, .043)
		box(g, POLISH, x, y + h / 2 - .006, .035, 1.076, .008, .004)
	}
	box(g, RUBBER, dir * .009, .618, 0, .017, .966, .054)
	box(g, BLACK, dir * .065, .604, 0, .017, .762, .037)
	box(g, INOX, dir * .041, .611, 0, .049, .819, .061)
	box(g, YELLOW, dir * .04, .611, .031, .036, .81, .003)
	box(g, BLACK, dir * 1.079, .601, 0, .025, .8, .069)
	box(g, ORANGE, x, 1.038, .0356, 1.054, .049, .003)
	box(g, ORANGE, x, .154, .035, 1.048, .011, .003)
	for i in 0 ..< 2 {
		for sign in ([?]f64{-1, 1}) {
			box(g, IVORY, dir * (.124 + f64(i) * .033), 1.038 + sign * .01, .038, .01, .03, .002, 0, 0, dir * sign * .78)
		}
	}
	if dir == 1 {
		sheet(g, art.red, .906, .775, .004, .106, .12)
	}
}

// Motor cabinets flank the aperture. Local x increases along the train.
cabinet :: proc(g: ^Node, dir: f64, n: int, art: Art) {
	x := dir * 1.39
	box(g, RUBBER, x, .026, 0, .61, .05, .348)
	box(g, SATIN, x, .089, 0, .555, .095, .29)
	slab(g, IVORY, x, .646, 0, .58, 1.111, .307, .02)
	box(g, BLACK, x, .654, .151, .534, 1.064, .012)
	sheet(g, art.panels[(n + int(dir) + 3) % 3], x, .654, .159, .527, 1.056)
	slab(g, SATIN, x, 1.209, 0, .574, .038, .307, .009)
	slab(g, INOX, x, 1.229, 0, .582, .033, .315, .013)
	sheet(g, art.brushed, x, 1.246, 0, .555, .287).angles.x = -math.PI / 2
	if dir > 0 && n % 4 != 0 {
		sheet(g, art.notice, x, 1.247, .008, .312, .081).angles.x = -math.PI / 2
	} else {
		box(g, BLACK, x, 1.248, .044, .202, .004, .049)
		box(g, RUBBER, x, 1.251, .044, .177, .003, .029)
		box(g, LIGHT, x, 1.253, .044, .118, .002, .013)
	}
	box(g, RUBBER, dir * 1.096, .657, 0, .017, 1.067, .217)
	box(g, BLACK, dir * 1.112, 1.061, .073, .034, .244, .085)
	box(g, YELLOW, dir * 1.12, .615, .146, .012, 1.013, .016)
	for s in ([?]f64{-1, 1}) {
		// Captive bolt heads, escutcheons and fasteners
		for y in ([?]f64{.166, 1.142}) {
			bx := x + .229 * s
			rod(g, SATIN, bx, y, .159, bx, y, .164, .009, 6)
			box(g, BLACK, bx, y, .1645, .009, .0026, .001, 0, 0, s * .69)
		}
		rod(g, INOX, x + s * .172, .046, .156, x + s * .172, .062, .156, .018, 6)
	}
	rod(g, SATIN, x, .866, .159, x, .866, .174, .021, 10)
	box(g, BLACK, x, .866, .175, .006, .022, .002)
	box(g, BLACK, x, 1.196, .155, .243, .026, .012)
	box(g, LIGHT, x, 1.196, .162, .149, .012, .005)
	if dir == 1 {
		face(g, art.boards, x, 1.047, .162, .313, .118, n)
		if n % 4 == 0 {
			sheet(g, art.stop, x, .656, .162, .192, .184)
			rod(g, BLACK, x, .656, .163, x, .656, .187, .054, 12)
			rod(g, RED, x, .656, .187, x, .656, .219, .042, 12)
			box(g, INOX, x, .745, .213, .206, .008, .104)
		} else {
			sheet(g, art.notice, x, .693, .161, .359, .094)
		}
	} else {
		sheet(g, art.red, x, 1.046, .161, .091, .102)
	}
}
fixed_panel :: proc(g: ^Node, n: int, art: Art) {
	box(g, BLACK, 2.5, 1.186, 0, 1.646, .045, .242)
	slab(g, INOX, 2.5, 1.213, 0, 1.636, .05, .258, .012)
	slab(g, IVORY, 2.5, 1.061, 0, 1.637, .242, .217, .014)
	box(g, ORANGE, 2.5, 1.037, .109, 1.63, .086, .004)
	box(g, ORANGE, 2.5, .972, .109, 1.63, .015, .004)
	box(g, SATIN, 2.5, .925, 0, 1.64, .037, .151)
	box(g, SATIN, 2.5, .105, 0, 1.64, .133, .182)
	box(g, IVORY, 2.5, .195, 0, 1.64, .083, .2)
	if n % 4 == 3 {
		box(g, RUBBER, 2.5, .566, 0, 1.641, .69, .158)
		for s in ([?]f64{-1, 1}) {
			x := 2.5 + s * .407
			slab(g, IVORY, x, .57, .054, .808, .667, .093, .01)
			for y in ([?]f64{.34, .81}) {
				rod(g, INOX, x + s * .39, y - .045, .113, x + s * .39, y + .045, .113, .014, 8)
			}
			box(g, BLACK, x - s * .317, .622, .104, .069, .108, .01)
			box(g, INOX, x - s * .317, .617, .115, .024, .077, .012)
		}
		sheet(g, art.notice, 2.5, 1.058, .117, .434, .113)
	} else {
		for i in -5 ..= 5 {
			box(g, INOX, 2.5 + f64(i) * .14, .57, -.003, .025 if i != 0 else .049, .69, .052)
		}
	}
}

// 21 openings on each platform edge. Left-hand geometry is rotated, not mirrored,
// so glass markings, cabinet lettering, and the order of cars stay readable.
@(private="package")
build_gates :: proc(scene: ^Node) {
	art := gate_art()
	for side in ([?]f64{1, -1}) {
		for i in 0 ..= 20 {
			g := group(scene, side * 3.9, 0, (f64(i) - 10) * 5 * side, -side * math.PI / 2)
			for dir in ([?]f64{-1, 1}) {
				leaf(g, dir, art)
				cabinet(g, dir, i, art)
			}
			if i < 20 {
				fixed_panel(g, i, art)
			} else {
				end_rail(g, 1)
			}
			if i == 0 {
				end_rail(g, -1)
			}
		}
	}
}

end_rail :: proc(g: ^Node, dir: f64) {
	for i in 0 ..< 12 {
		x := dir * (1.77 + f64(i) * .164)
		rod(g, SATIN, x, .159, 0, x, 1.121, 0, .013)
	}
	for i in ([?]f64{2.68, 3.65}) {
		box(g, SATIN, dir * i, .566, 0, .077, 1.132, .077)
		box(g, BLACK, dir * i, .022, 0, .161, .044, .193)
	}
	for y in ([?]f64{.159, 1.121}) {
		rod(g, INOX, dir * 1.68, y, 0, dir * 3.72, y, 0, .034)
	}
}
