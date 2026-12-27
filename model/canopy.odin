#+private file
package model

import "core:math"
import "core:slice"

IRON :: Paint{0x77766b, .63, .42, 0}
GALVANIZED :: Paint{0x8c9190, .37, .69, 0}
TEAL :: Paint{0x709894, .53, .21, 0}
CREAM :: Paint{0xc9c9b9, .6, .24, 0}
WEB :: Paint{0xa9aaa0, .68, .29, 0}
OXIDE :: Paint{0x68503f, .89, .24, 0}
RUBBER :: Paint{0x282727, .66, .09, 0}
MILK :: Paint{0xe0e3dd, .53, .02, 0}
LIGHT :: Paint{0xe6fcff, .29, .07, 6.7}
RUST :: Paint{0x91502a, .81, .18, 0}
CAUTION :: Paint{0xce9e2f, .65, .1, 0}
LAMP_X :: 2.97

station_post :: proc(root: ^Node, z: f64, band: ^Material, number: ^Material) {
	block(0, z, .71, .72)
	slab(root, WEB, 0, .047, z, .668, .117, .66, .022)
	box(root, OXIDE, 0, .132, z, .536, .054, .54)
	slab(root, CREAM, 0, 1.92, z, .38, 3.61, .38, .017)
	box(root, TEAL, 0, 1.679, z, .383, 1.54, .383)
	box(root, Paint{0xb3cac5, .65, .1, 0}, 0, 1.684, z, .386, 1.346, .386)
	box(root, IRON, 0, .29, z, .399, .27, .397)
	for s in ([?]f64{-1, 1}) {
		box(root, IRON, s * .208, .27, z, .026, .234, .384)
		box(root, IRON, s * .222, .187, z, .074, .058, .29)
		for t in ([?]f64{-1, 1}) {
			x := .226 * s
			dz := .227 * t
			rod(root, IRON, x, .149, z + dz, x, .197, z + dz, .026, 6)
			rod(root, GALVANIZED, x, .188, z + dz, x, .209, z + dz, .014, 8)
		}
	}
	box(root, band, 0, 2.565, z, .389, .177, .39)
	box(root, number, 0, 2.229, z, .14, .184, .392)
	box(root, WEB, 0, 3.385, z, .44, .163, .464)
	box(root, IRON, 0, 3.383, z, .56, .044, .56)
	PIPE_X :: -.123
	for i in 0 ..< 2 {
		x := PIPE_X + .06 * f64(i)
		rod(root, IRON if i != 0 else CREAM, x, .05, z - .222, x, 3.37, z - .222, .017 if i != 0 else .024, 10)
		for y in ([?]f64{.46, 1.32, 2.78}) {
			box(root, GALVANIZED, x, y, z - .219, .066, .025, .07)
			rod(root, IRON, x, y, z - .254, x, y, z - .263, .009, 6)
		}
	}
	if math.mod(z, 16) == 0 {
		slab(root, WEB, 0, .83, z - .274, .309, .422, .148, .021)
		box(root, RUBBER, 0, .83, z - .349, .298, .411, .006)
		slab(root, CREAM, 0, .83, z - .359, .297, .408, .022, .01)
		box(root, IRON, -.111, .82, z - .383, .023, .125, .026)
		box(root, GALVANIZED, 0, .926, z - .373, .075, .029, .007)
	}
}

lighting :: proc(root: ^Node, x: f64, z: f64, dim: bool) {
	for s in ([?]f64{-1, 1}) {
		rod(root, IRON, x, 3.325, z + s * 1.045, x, 4.04, z + s * 1.045, .013)
		box(root, WEB, x, 3.292, z + s * 1.045, .19, .1, .033)
	}
	box(root, IRON, x, 3.291, z, .131, .098, 2.717)
	box(root, MILK, x, 3.237, z, .206, .032, 2.73)
	for s in ([?]f64{-1, 1}) {
		box(root, CREAM, x + s * .102, 3.213, z, .014, .064, 2.734, 0, 0, .32 * s)
		for t in ([?]f64{-1, 1}) {
			a := x + t * .045
			rod(root, MILK if dim && t < 0 else LIGHT, a, 3.198, z + s * .043, a, 3.198, z + s * 1.313, .021, 10)
			for l in ([?]f64{.029, 1.327}) {
				box(root, CREAM, a, 3.201, z + s * l, .058, .071, .038)
			}
		}
	}
}

frame :: proc(root: ^Node, z: f64, detail: bool) {
	for s in ([?]f64{-1, 1}) {
		tilt := .051 * s
		x := s * 2.064
		box(root, WEB, x, 3.735, z, 4.15, .38, .039, 0, 0, tilt)
		for h in ([?]f64{3.56, 3.91}) {
			box(root, CREAM, x, h, z, 4.162, .037, .177, 0, 0, tilt)
		}
		for k in 0 ..< 6 {
			w := .25 + .668 * f64(k)
			box(root, WEB, w * s, 3.632 + w * .051, z, .027, .328, .158, 0, 0, tilt)
		}
		if !detail {
			continue
		}
		for t in ([?]f64{-1, 1}) {
			side := z + t * .112
			box(root, IRON, s * .248, 3.633, z + .044 * t, .438, .298, .021)
			for i in 0 ..< 3 {
				for y in ([?]f64{3.533, 3.722}) {
					rod(root, GALVANIZED, s * (.109 + f64(i) * .124), y, z + .05 * t, s * (.109 + f64(i) * .124), y, z + .083 * t, .021, 6)
				}
			}
			// Knee brace, paired angle irons along the column web.
			if z != -16 {
				box(root, WEB, s * .689, 3.23, side, 1.35, .084, .027, 0, 0, s * .44)
				box(root, CREAM, s * .697, 3.206, side, 1.36, .016, .084, 0, 0, s * .44)
			}
		}
		box(root, TEAL, 4.058 * s, 3.842, z, .18, .275, .2)
		box(root, IRON, 4.148 * s, 3.844, z, .035, .319, .27)
		for y in ([?]f64{3.768, 3.887}) {
			rod(root, OXIDE, 4.149 * s, y, z, 4.189 * s, y, z, .023, 6)
		}
	}
}

cables :: proc(root: ^Node) {
	rnd := Random(46863)
	for side in ([?]f64{-1, 1}) {
		// Paired cable trays, cross straps, insulated feeder bundles.
		x := side * 1.307
		for t in ([?]f64{-1, 1}) {
			box(root, IRON, x + .181 * t, 3.321, 0, .022, .112, 99.98)
		}
		for i in 0 ..< 5 {
			rod(root, OXIDE if i == 3 else RUBBER, x + .064 * (f64(i) - 2), 3.315, -50, x + .064 * (f64(i) - 2), 3.315, 50, .029)
		}
		for i in -138 ..= 138 {
			box(root, WEB, x, 3.277, f64(i) * .36, .385, .022, .036)
		}
		rod(root, CREAM, side * .741, 3.331, -50, side * .741, 3.331, 50, .051, 12)
		rod(root, IRON, side * .603, 3.337, -50, side * .603, 3.337, 50, .032)
		rod(root, RUBBER, side * 3.133, 3.416, -50, side * 3.133, 3.416, 50, .015, 7)
		rod(root, IRON, side * LAMP_X, 3.391, -50, side * LAMP_X, 3.391, 50, .027)
		for z: f64 = -48; z <= 48; z += 2 {
			box(root, GALVANIZED, side * .998, 3.249, z, 1.225, .033, .045)
			for tx in ([?]f64{.47, 1.565}) {
				rod(root, IRON, side * tx, 3.235, z, side * tx, 3.966, z, .011)
			}
			rod(root, IRON, side * .741, 3.331, z - .044, side * .741, 3.331, z + .046, .065)
		}
		for i in -12 ..< 12 {
			z := f64(i) * 4
			lighting(root, side * LAMP_X, z + 2, i == 5 || i == -5)
			if i % 2 != 0 {
				continue
			}
			hang := .32 + random(&rnd) * .13
			for j in 0 ..< 2 {
				bend := [?][3]f64{
					{x, 3.341, z + .45},
					{x + side * .366, 3.45, z + .52},
					{side * 2.41, 3.69 - hang, z + .71 + f64(j) * .09},
					{side * 3.139, 3.446, z + .7},
				}
				tube(root, RUBBER if j != 0 else OXIDE, bend[:], 11, .01 + f64(j) * .004, 5)
			}
		}
	}
}

@(private="package")
build_canopy :: proc(root: ^Node) {
	band := label(.Column_Band)
	roofing := new_material({
		tint          = linear(0x929589),
		roughness     = 1,
		metalness     = .24,
		color_map     = File("corrugated_iron"),
		roughness_map = File("corrugated_iron"),
		scan          = scan(.Mineral, 0x929589),
	})
	plate := label(.Column_Number)
	rnd := Random(4131)
	for z: f64 = -48; z <= 48; z += 8 {
		frame(root, z, true)
		if z != -16 {
			station_post(root, z, band, plate)
		} else {
			for s in ([?]f64{-1, 1}) {
				box(root, CREAM, s * 1.002, 2.167, z, .226, 2.829, .25)
			}
		}
	}
	box(root, IRON, 0, 4.019, 0, .46, .151, 100)
	for s in ([?]f64{-1, 1}) {
		for w in ([?]f64{.28, 1.21, 2.24, 3.27, 4.078}) {
			y := 3.907 + w * .054
			box(root, IRON, w * s, y, 0, .064, .144, 100)
			box(root, WEB, w * s, y - .08, 0, .138, .024, 100)
		}
		for i in -25 ..< 25 {
			gap := (i + 24) % 8 == 0
			z := f64(i) * 2 + 1
			sheet := new_clone(carving(.Short_Roofing if gap else .Roofing)^)
			sheet.uvs = slice.clone(sheet.uvs)
			// Each is stained by other rain.
			stain := [2]f32{f32(pick(&rnd, 15)) / 15, f32(random(&rnd))}
			for &uv in sheet.uvs {
				uv += stain
			}
			panel := put(root, sheet, roofing,
				{s * 2.084, 4.131 + random(&rnd) * .006, z}, {(random(&rnd) - .5) * .008, 0, .051 * s + (random(&rnd) - .5) * .004})
			panel.scale = {4.199, .053, .913 if gap else 1.995}
			if gap {
				panel.position.z += .54
			}
			box(root, WEB, s * 2.08, 4.054, z + 1, 4.212, .131, .053, 0, 0, .051 * s)
			if gap {
				box(root, IRON, s * 2.08, 4.054, z + .08, 4.212, .131, .054, 0, 0, .051 * s)
			}
			box(root, OXIDE, s * 4.124, 4.087, z, .156, .055, .054)
		}
		box(root, TEAL, s * 4.153, 4.061, 0, .096, .39, 100)
		box(root, CREAM, s * 4.163, 3.878, 0, .14, .05, 100)
		box(root, RUST, s * 4.111, 3.906, 0, .018, .012, 100)
		for z: f64 = -48; z < 48; z += 8 {
			for t in ([?]f64{-1, 1}) {
				rod(root, IRON, s * (.38 if t == 1 else 3.95), 3.876, z, s * (3.95 if t == 1 else .38), 3.892, z + 8, .017)
			}
		}
	}
	cables(root)
}

@(private="package")
opposite :: proc(root: ^Node) -> ^Node {
	local := new_node()
	local.position = {-12.075, 0, 0}
	add(root, local)
	granite := concrete("concrete_floor_worn_001", 0xe4e2d4, .98, .74, sculpt(.Dressed), .Edge)
	paving(local, granite, 0, 0, 7.45, 112, 2.94)
	box(local, IRON, 0, -.902, 0, 7.45, 1.791, 112)
	for i in -28 ..< 28 {
		z := f64(i) * 2 + .99
		box(local, WEB if i % 4 == 0 else IRON, 3.708, -.119, z, .066, .229, 1.99)
		box(local, OXIDE, 3.718, -.416, z, .091, .042, 1.99)
		box(local, Paint{0xbf6228, .65, .1, 0}, 3.648, .003, z, .075, .007, 1.995)
		for j in 0 ..< 6 {
			box(local, RUBBER, 3.271, .003, z - .84 + f64(j) * .329, .009, .005, .286)
			box(local, CREAM, 3.548, .006, z - .842 + f64(j) * .329, .137, .008, .048)
		}
		if i % 2 == 0 {
			box(local, WEB, 3.667, -.804, z, .185, 1.33, .326)
		}
	}
	for y in ([?]f64{-.33, -.405, -.504}) {
		rod(local, RUBBER, 3.812, y, -56, 3.812, y, 56, .033)
	}
	box(local, IRON, 0, 3.895, 0, 7.38, .169, 99)
	name := label(.Koenji_Local, .52)
	for side in ([?]f64{-1, 1}) {
		box(local, CAUTION, side * 3.04, 0, 0, .354, .018, 112)
		for x in ([?]f64{.634, 1.9, 3.2}) {
			box(local, WEB, side * x, 3.755, 0, .126, .193, 99)
		}
		box(local, TEAL, side * 3.65, 3.734, 0, .134, .418, 99)
	}
	local_line := label(.Local_Line, .29)
	// The central columns are on an 8 m grid. Keep the signs between them.
	for z in ([?]f64{-44, -28, -12, 4, 12, 28, 44}) {
		suspend_name(local, z, 3.83, name, name)
	}
	for z: f64 = -48; z <= 48; z += 8 {
		box(local, CREAM, 0, 1.814, z, .411, 3.625, .411)
		box(local, TEAL, 0, 1.563, z, .426, 1.182, .426)
		box(local, WEB, 0, 3.46, z, 7.156, .317, .2)
		box(local, IRON, 0, .193, z, .521, .386, .524)
		for s in ([?]f64{-1, 1}) {
			box(local, WEB, s * .664, 3.155, z, 1.339, .114, .163, 0, 0, s * .449)
		}
		for s in ([?]f64{-1, 1}) {
			box(local, IRON, 2.61, 3.42, z + s * 2, .162, .215, 3.4)
			box(local, LIGHT, 2.61, 3.309, z + s * 2, .106, .042, 3.4)
		}
		if math.mod(z, 16) != 0 {
			box(local, IRON, 1.7, 2.74, z, .23, .739, 2.24)
			raise(box(local, local_line, 1.823, 2.74, z, 2.17, .678, .014, 0, math.PI / 2))
			for t in ([?]f64{-1, 1}) {
				rod(local, IRON, 1.7, 2.98, z + t * .908, 1.7, 3.906, z + t * .908, .024)
			}
		}
	}
	return local
}
