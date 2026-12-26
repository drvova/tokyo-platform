#+private file
package model

import "core:math"

SHELL :: Paint{0x898a81, .65, .36, 0}
ANGLE_IRON :: Paint{0x59554d, .72, .44, 0}
ALLOY :: Paint{0x85867e, .42, .64, 0}
POLE :: Paint{0x858177, .84, .05, 0}
CONDUCTOR :: Paint{0x302823, .46, .53, 0}
CABLE :: Paint{0x222421, .82, .14, 0}
ENAMEL :: Paint{0xcac8ae, .29, .04, 0}
RUST :: Paint{0x7b4530, .88, .25, 0}
DARK :: Paint{0x1f201f, .72, .29, 0}

portal :: proc(g: ^Node, z: f64, near: bool) {
	// Open truss joining concrete poles above both tracks.
	for y in ([?]f64{5.62, 6.21}) {
		box(g, ANGLE_IRON, 0, y, z, 16.12, .106, .292)
		if !near {
			continue
		}
		for sign in ([?]f64{-1, 1}) {
			box(g, SHELL, 0, y, z + sign * .132, 16.12, .135, .034)
		}
	}
	for i in 0 ..< 26 {
		x := (f64(i) - 12.5) * .61
		box(g, ALLOY, x, 5.916, z, .058, .847, .22, 0, 0, .802 if i % 2 != 0 else -.802)
		if i % 2 == 0 {
			box(g, SHELL, x - .305, 5.916, z, .069, .602, .252)
		}
	}
	for side in ([?]f64{-1, 1}) {
		x := 8.03 * side
		rod(g, POLE, x, -1.55, z, x, 6.82, z, .147, 12)
		box(g, POLE, x, -1.17, z, .438, .613, .484)
		box(g, ANGLE_IRON, x, 5.924, z, .408, .723, .459)
		rod(g, ANGLE_IRON, x, 4.32, z, 6.87 * side, 5.62, z, .054)
		for h in ([?]f64{5.15, 6.52}) {
			rod(g, ALLOY, x, h, z, x, h + .062, z, .17, 12)
		}
		box(g, SHELL, 7.341 * side, 6.562, z, 1.624, .108, .098)
		rod(g, ALLOY, x, 5.914, z, 6.651 * side, 6.562, z, .021)
		for line_x in ([?]f64{6.723, 7.58}) {
			lx := line_x * side
			rod(g, ENAMEL, lx, 6.6, z, lx, 6.843, z, .046)
			if near {
				for y in ([?]f64{6.664, 6.75, 6.8}) {
					rod(g, ENAMEL, lx, y, z, lx, y + .033, z, .089, 9)
				}
			}
		}
		if !near {
			continue
		}
		box(g, RUST, x, -.845, z, .342, .07, .344)
		for y in ([?]f64{-.62, 1.82, 3.45, 4.31}) {
			rod(g, ANGLE_IRON, x, y, z, x, y + .052, z, .166, 12)
		}
		rod(g, DARK, x - side * .164, -.86, z, x - side * .164, 4.312, z, .026)
		for k in 0 ..< 15 {
			h := .853 + f64(k) * .303
			outer := x + (.284 if k % 2 != 0 else -.284)
			rod(g, ANGLE_IRON, x, h, z, outer, h, z, .014)
			rod(g, ANGLE_IRON, outer, h - .026, z, outer, h + .031, z, .022)
		}
		box(g, DARK, x - side * .151, .198, z, .067, .831, .319)
		box(g, SHELL, x - side * .206, .205, z, .094, .807, .284)
		box(g, ALLOY, x - side * .228, .607, z, .183, .034, .376)
	}
}

suspension :: proc(g: ^Node, x: f64, side: f64, z: f64, near: bool) {
	mx := 8.03 * side
	rod(g, ALLOY, x, 5.028, z, x, 5.631, z, .028)
	rod(g, ENAMEL, x, 5.152, z, x, 5.484, z, .054)
	if near {
		for i in 0 ..< 5 {
			y := 5.172 + f64(i) * .065
			rod(g, ENAMEL, x, y, z, x, y + .026, z, .105, 10)
		}
	}
	rod(g, ALLOY, mx, 4.42, z, x + side * .385, 4.13, z, .038)
	rod(g, ALLOY, mx, 3.3, z, x + side * .785, 4.2, z, .027)
	rod(g, ANGLE_IRON, x + side * .422, 4.139, z, x, 4, z, .023)
	box(g, ANGLE_IRON, x, 4.021, z, .074, .049, .116)
	if near {
		for i in 0 ..< 4 {
			j := .244 + f64(i) * .073
			rod(g, ENAMEL, mx - side * j, 4.42 - j * .171, z, mx - side * (j + .04), 4.42 - (j + .04) * .171, z, .089)
		}
	}
}

// The wire touching the pantograph stays level and alternates sideways at
// successive portals. Hangers follow the sag of the upper messenger wire.
span :: proc(g: ^Node, x: f64, to: f64, side: f64, z: f64) {
	rod(g, CONDUCTOR, x, 4, z, to, 4, z + 30, .012, 6)
	sag :: proc(s: f64) -> f64 {
		return 4 * s * (1 - s)
	}
	for i in 0 ..< 6 {
		s := f64(i) / 6
		t := (f64(i) + 1) / 6
		x1 := x + (to - x) * s
		x2 := x + (to - x) * t
		y1 := 5.04 - .53 * sag(s)
		y2 := 5.04 - .53 * sag(t)
		z1 := z + f64(i) * 5
		z2 := z1 + 5
		rod(g, CONDUCTOR, x1, y1, z1, x2, y2, z2, .018, 6)
		if i != 0 {
			rod(g, CONDUCTOR, x1, 4, z1, x1, y1, z1, .008, 4)
		}
		for lx in ([?]f64{6.723, 7.58}) {
			rod(g, CABLE, side * lx, 6.85 - .417 * sag(s), z1, side * lx, 6.85 - .417 * sag(t), z2, .023, 6)
		}
		u := 8.178 * side
		rod(g, CABLE, u, 3.473 - .369 * sag(s), z1, u, 3.473 - .369 * sag(t), z2, .019, 6)
	}
}

Signal :: struct {
	x, z:         f64,
	faces_north: bool,
	lamp:         int, // The lit one, from the bottom.
}

// In the order of their numbers on the picture.
@(rodata)
signals := [?]Signal{
	{4.086, -57, true, 2},
	{-4.086, 57, false, 0},
	{7.901, 75, false, 0},
	{-7.901, -75, true, 0},
	{4.086, -142, true, 0},
	{-4.086, 142, false, 0},
}

signal :: proc(scene: ^Node, plates: ^Material, s: Signal, index: int) {
	g := group(scene, s.x, 0, s.z, 0 if s.faces_north else math.PI)
	LAMPS := [?]Paint{{0xff2411, .2, .08, 10}, {0xffac17, .2, .08, 8}, {0x2ff2a3, .2, .08, 6}}
	UNLIT :: Paint{0x151c1d, .17, .36, 0}
	box(g, POLE, 0, -1.147, 0, .528, .672, .537)
	rod(g, SHELL, 0, -.992, 0, 0, 2.702, 0, .084, 12)
	rod(g, DARK, -.09, -1.24, 0, -.09, 2.417, 0, .025)
	for y in ([?]f64{-.62, .521, 1.42, 2.491}) {
		rod(g, ANGLE_IRON, 0, y, 0, 0, y + .065, 0, .143)
	}
	for side in ([?]f64{-1, 1}) {
		box(g, ALLOY, .204 * side, .751, -.297, .052, 3.339, .053)
		for y in ([?]f64{.362, 1.937}) {
			rod(g, ANGLE_IRON, 0, y, 0, .204 * side, y, -.297, .026)
		}
	}
	for i in 0 ..< 12 {
		h := -.756 + f64(i) * .279
		rod(g, ANGLE_IRON, -.204, h, -.297, .204, h, -.297, .017)
	}
	slab(g, DARK, 0, 2.235, .239, .566, 1.256, .361, .18)
	for i in 0 ..< 3 {
		y := 1.878 + f64(i) * .356
		rod(g, SHELL, 0, y, .405, 0, y, .452, .161, 20)
		rod(g, DARK, 0, y, .446, 0, y, .478, .146, 20)
		rod(g, LAMPS[i] if i == s.lamp else UNLIT, 0, y, .469, 0, y, .487, .109, 20)
		for j in -3 ..= 3 {
			theta := f64(j) * .368
			box(g, DARK, math.sin(theta) * .161, y + math.cos(theta) * .156, .569, .064, .013, .28, 0, 0, -theta)
		}
	}
	box(g, DARK, 0, 1.416, .101, .309, .251, .053)
	face(g, plates, 0, 1.416, .129, .303, .247, index, len(signals), 1)
}

@(private="package")
build_rails :: proc(scene: ^Node) {
	build_gates(scene)
	build_track(scene)
	for i in -6 ..= 6 {
		z := 30 * f64(i)
		near := abs(z) < 80
		portal(scene, z, near)
		for side in ([?]f64{-1, 1}) {
			offset := .152 if i % 2 != 0 else -.152
			x := 5.99 * side + offset
			suspension(scene, x, side, z, near)
			if i < 6 {
				span(scene, x, x - 2 * offset, side, z)
			}
		}
	}
	plates := label("signal-numbers")
	for s, i in signals {
		signal(scene, plates, s, i)
	}
}
