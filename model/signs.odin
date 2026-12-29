#+private file
package model

import "core:math"

SILVER :: Paint{0xa9aeab, .41, .65, 0}
TRIM :: Paint{0x494d4e, .49, .46, 0}
SEAL :: Paint{0x191e1e, .47, .1, 0}
FRAME :: Paint{0xe0ddd2, .4, .06, 0}

station_name :: proc(west: bool) -> ^Material {
	enamel := label(.Name_West if west else .Name_East, .9)
	enamel.look = .Enamel
	return enamel
}

destination :: proc(out: bool) -> ^Material {
	return label(.Line_To_Tachikawa if out else .Line_To_Tokyo, .65)
}

departure :: proc(out: bool) -> ^Material {
	return label(.Departures_To_Tachikawa if out else .Departures_To_Tokyo, 2.1)
}

exit_sign :: proc() -> ^Material {
	return label(.Way_Out, .81)
}

suspend :: proc(parent: ^Node, x: f64, z: f64, w: f64, h: f64, front, back: ^Material, casing := TRIM, y := 2.42, yaw := 0.0, roof := 4.03) {
	g := group(parent, x, y + h / 2, z, yaw)
	g.angles.z = seeded(g.position, -.006, .006) // No hanger is as long as the other.
	roof_height :: proc(roof: f64, x: f64, yaw: f64, g: ^Node, offset: f64) -> f64 {
		return roof + .051 * abs(x + offset * math.cos(yaw)) - g.position.y
	}
	slab(g, casing, 0, 0, 0, w, h, .17, .015)
	for dir in ([?]f64{-1, 1}) {
		offset := dir * w * .35
		ceiling := roof_height(roof, x, yaw, g, offset)
		rod(g, SILVER, offset, h / 2, 0, offset, ceiling, 0, .017)
		put(g, carving(.Collar), TRIM, {offset, h / 2 + .037, 0})
		box(g, casing, offset, ceiling - .046, 0, .17, .096, .21)
		box(g, SEAL, 0, 0, dir * .087, w - .043, h - .044, .008)
		face := front if dir == 1 else back
		face.decal = true
		raise(sheet(g, face, 0, 0, dir * .092, w - .063, h - .062, 0 if dir == 1 else math.PI))
		for side in ([?]f64{-1, 1}) {
			for top in ([?]f64{-1, 1}) {
				sx := side * (w / 2 - .016)
				sy := top * (h / 2 - .016)
				rod(g, SILVER, sx, sy, dir * .082, sx, sy, dir * .089, .005)
			}
		}
		for i in 0 ..< 5 {
			box(g, SEAL, dir * (w / 2 + .001), f64(i) * .021 - h * .33, 0, .003, .008, .103)
		}
	}
	// The power lead is strapped to the right hanger.
	top := roof_height(roof, x, yaw, g, w * .35)
	rod(g, SEAL, w * .35 - .032, h / 2, 0, w * .35 - .032, top, 0, .008)
}

// Both islands have a local centre line at x = 0. Hang the two faces along
// the tracks, with Asagaya always toward -Z, regardless of the viewing side.
@(private="package")
suspend_name :: proc(g: ^Node, z: f64, beam: f64, west, east: ^Material) {
	suspend(g, 0, z, 2.32, .767, west, east, FRAME, 2.38, math.PI / 2, beam)
}

clock :: proc(g: ^Node, z: f64, dial, glass: ^Material) {
	body := group(g, 0, 2.78, z)
	rod(body, SILVER, 0, .24, 0, 0, 1.21, 0, .023)
	put(body, carving(.Clock_Case), TRIM, 0)
	for sign in ([?]f64{-1, 1}) {
		rod(body, FRAME, 0, 0, sign * .092, 0, 0, sign * .123, .27, 48)
		face := group(body, 0, 0, sign * .124, 0 if sign > 0 else math.PI)
		put(face, carving(.Clock_Rim), SILVER, {0, 0, -.012})
		raise(sheet(face, dial, 0, 0, 0, .52, .52))
		for entry in ([?][3]f64{{5.4 / 12, .152, .011}, {24. / 60, .218, .008}, {46. / 60, .23, .003}}) {
			frac, len, radius := expand_values(entry)
			mat := Paint{0xee512a, .65, .1, 0} if radius < .005 else SEAL
			rod(face, mat, 0, 0, .008, len * math.sin(frac * 2 * math.PI), len * math.cos(frac * 2 * math.PI), .008, radius)
		}
		rod(face, SEAL, 0, 0, .003, 0, 0, .021, .018)
		put(face, carving(.Clock_Glass), glass, {0, 0, .011})
	}
}

columns :: proc(g: ^Node) {
	plate := label(.Column_Name, .08)
	warning := label(.Emergency_Stop)
	for i in -6 ..= 6 {
		if i == -2 {
			continue
		}
		for sign in ([?]f64{-1, 1}) {
			side := group(g, .201 * sign, 0, f64(i) * 8, math.PI * .5 * sign)
			if i % 3 != 0 || sign < 0 {
				box(side, TRIM, 0, 1.745, 0, .218, 1.141, .032)
				raise(sheet(side, plate, 0, 1.745, .017, .211, 1.127))
			} else {
				box(side, SILVER, 0, 2.12, .025, .027, 1.94, .039)
				put(side, carving(.Stop_Housing), Paint{0xd35013, .38, .06, 0}, {0, 1.29, .09})
				box(side, SEAL, 0, 1.29, .192, .202, .285, .014)
				put(side, carving(.Button_Ring), Paint{0xf1ba22, .36, .06, 0}, {0, 1.31, .197})
				button := put(side, carving(.Button), Paint{0xdb1917, .25, .13, .27}, {0, 1.31, .198})
				button.scale, button.aim = 1.12, upright_to({0, 0, 1})
				box(side, SILVER, 0, 1.66, .042, .368, .248, .023)
				raise(sheet(side, warning, 0, 1.66, .055, .36, .231))
			}
		}
	}
}

@(private="package")
install_signs :: proc(g: ^Node) {
	east := station_name(false)
	west := station_name(true)
	exit := exit_sign()
	glass := new_material({tint = linear(0xb9c6c6), opacity = .05, roughness = .06, transparent = true})
	dial := label(.Clock_Dial, .47)
	dial.cutoff = .5
	for z in ([?]f64{-37.7, -21.7, -5.7, 5.7, 21.7, 37.7}) {
		suspend_name(g, z, 3.96, west, east)
	}
	for sign in ([?]f64{-1, 1}) {
		destination_board := destination(sign > 0)
		led := departure(sign > 0)
		for z in ([?]f64{-26.4, 13.7, 45.7}) {
			suspend(g, sign * 1.83, z, 2.19, .655, destination_board, destination_board)
		}
		for z in ([?]f64{-9.3, 25.9}) {
			suspend(g, sign * 1.66, z, 2.34, .70, led, led)
		}
	}
	suspend(g, 0, -19.82, 1.78, .54, exit, exit)
	for z in ([?]f64{-9.3, 25.9}) {
		clock(g, z, dial, glass)
	}
	columns(g)
}
