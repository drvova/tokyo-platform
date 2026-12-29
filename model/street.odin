#+private file
package model

import "core:math"
import "core:math/linalg"

tree :: proc(scene: ^Node, rand: ^Random, crown: ^Material, x, y, z, height: f64) {
	BRANCH :: Paint{0x45372a, .82, .1, 0}
	rod(scene, BRANCH, x, y, z, x, y + .81 * height, z, .18, 7)
	middle := [3]f64{x, y + .62 * height, z}
	for i in 0 ..< 12 {
		angle := 2.4 * f64(i)
		// Boughs that grew unevenly.
		lobe := 1 + .3 * math.sin(f64(i) * 5.1 + x + z)
		reach := (1 - f64(i) / 15) * height * (.175 + .107 * random(rand)) * lobe
		px := x + reach * math.cos(angle)
		pz := z + reach * math.sin(angle)
		py := y + height * (.5 + .032 * f64(i) * (2 - lobe))
		// Each bough is round by itself, too.
		core := linalg.lerp(middle, [3]f64{px, py, pz}, .5)
		rod(scene, BRANCH, x, py - .17 * height, z, px, py, pz, .069, 5)
		for j in 0 ..< 5 {
			size := (.19 + random(rand) * .23) * height
			angles := [3]f64{random(rand) * 1.6 - .8, f64(j) * .79 + angle, random(rand) * 2 - 1}
			quad := plane_geometry(1, 1)
			spray := put(scene, quad, crown, {px, py + .074 * height, pz}, angles)
			spray.scale = {size, size, 1}
			round_off(spray, quad, core)
		}
	}
}

// Light the leaves on `spray` as part of something round about `middle`, rather than as a flat card,
// which also turns its front to the outside.
round_off :: proc(spray: ^Node, quad: ^Geometry, middle: [3]f64) {
	if linalg.dot(placement(spray).axes[2], spray.position - middle) < 0 {
		spray.scale.z = -1
	}
	place := placement(spray)
	for &normal, i in quad.normals {
		outward := linalg.normalize(place.axes * widen(quad.positions[i]) + place.origin - middle)
		card := linalg.normalize(place.axes[2])
		// The inverse of how `gather` turns normals.
		normal = narrow(linalg.normalize(linalg.transpose(place.axes) * (outward + card * .4)))
	}
}

// Poles with their wires.
distribution :: proc(scene: ^Node, x: f64, rand: ^Random) {
	POLE :: Paint{0x958f81, .89, .1, 0}
	INSULATOR :: Paint{0xc1c2af, .4, .1, 0}
	ARM :: Paint{0x767775, .45, .45, 0}
	LINE :: Paint{0x222425, .55, .1, 0}
	TRANSFORMER :: Paint{0x848888, .56, .5, 0}
	RUNGS := [2]f64{.1, -.1}
	CIRCUITS := [?][3]f64{{-1.24, .19, .014}, {.12, .19, .013}, {1.24, .19, .014}, {-.82, -2.49, .035}, {-.54, -2.5, .019}, {.92, -2.53, .025}, {.52, -3.58, .029}, {.32, -4.18, .031}, {.48, -4.46, .017}}
	Pole :: struct {
		z, h: f64,
	}
	previous: Maybe(Pole)
	for z := -108.0; z < 130; z += 22 + random(rand) * 6 {
		h := 5.4 + random(rand) * 1.7
		near := abs(z) < 82
		rod(scene, POLE, x, -7.5, z, x, h + .4, z, .148, 9)
		put(scene, carving(.Cross_Arm), ARM, {x, h, z + .16})
		put(scene, carving(.Cross_Arm), ARM, {x, h - 2.69, z + .17}).scale.x = .764
		put(scene, carving(.Cross_Arm), ARM, {x + .29, h - 4.18, z + .19}).scale.x = .405
		for s in ([?]f64{-1, 1}) {
			rod(scene, ARM, x, h - 1, z + .16, x + s * 1.16, h, z + .16, .035, 5)
			if !near || random(rand) < .27 {
				continue
			}
			tx := x + s * .63
			put(scene, carving(.Transformer), TRANSFORMER, {tx, h - 2.61, z})
			for a in ([?]f64{-1, 1}) {
				dx := a * .16
				put(scene, carving(.Line_Post), INSULATOR, {tx + dx, h - 1.5, z}).scale = {.7, .95, .7}
				rod(scene, LINE, tx + dx, h - 1.27, z, tx + dx * 2, h, z + .16, .017, 5)
			}
		}
		if near {
			put(scene, carving(.Pole_Box), TRANSFORMER, {x, h - 3.48, z + .27})
			for i in 0 ..< 13 {
				box(scene, ARM, x + RUNGS[i % 2] * 2, h - 5.2 + .36 * f64(i), z, .29, .033, .034)
			}
			for i in 0 ..< 8 {
				rod(scene, ARM, x, h - f64(i) * .76, z, x, h - f64(i) * .76 + .07, z, .17)
			}
		}
		for entry in CIRCUITS {
			offset, dy, radius := expand_values(entry)
			cx := x + offset
			if dy > -3 {
				put(scene, carving(.Line_Post), INSULATOR, {cx, h + dy - .23, z + .16}).scale = {.72, .95, .72}
			}
			last := previous.? or_continue
			sag := .28 + radius * 11 + random(rand) * .18
			steps := 7.0 if near else 4
			height :: proc(last: Pole, h, dy, sag, t: f64) -> f64 {
				return last.h + (h - last.h) * t + dy - sag * 4 * t * (1 - t)
			}
			span := z - last.z
			for j in 0 ..< int(steps) {
				a := f64(j) / steps
				b := (f64(j) + 1) / steps
				rod(scene, LINE, cx, height(last, h, dy, sag, a), last.z + a * span + .16, cx, height(last, h, dy, sag, b), last.z + b * span + .16, radius, 4)
			}
		}
		previous = Pole{z, h}
	}
}

viaduct :: proc(scene: ^Node, signal: ^Material, x: f64) {
	cast_ := concrete("concrete_floor_worn_001", 0xa6a3a0, .84, .4, sculpt(.Boards))
	IRON :: Paint{0x63635e, .55, .32, 0}
	DARK :: Paint{0x47433d, .88, .1, 0}
	CAP :: Paint{0xaca9a1, .82, .1, 0}
	edge := math.sign(x)
	inner := x - edge * .18
	box(scene, DARK, x, -1.14, 0, .24, 2.2, 360)
	box(scene, cast_, x - edge * .28, -1.965, 0, .39, .57, 360)
	for z := -178.5; z < 180; z += 3 {
		box(scene, cast_, x, -1.13, z, .3, 2.24, 2.983)
		put(scene, carving(.Coping), CAP, {x, 0, z})
		if abs(z) > 84 {
			continue
		}
		for y in ([?]f64{-.8, -.98}) {
			rod(scene, DARK, inner, y, z - 1.5, inner, y, z + 1.5, .04)
		}
		put(scene, carving(.Pipe_Post), IRON, {x - edge * .22, -.88, z})
		if math.mod((z - 1.5), 24) == 0 {
			box(scene, IRON, x - edge * .2, -.49, z, .09, .38, .55)
			box(scene, signal, x - edge * .252, -.49, z, .51, .31, .01, 0, -edge * math.PI / 2)
		}
	}
}

// The pointed orange entrance of the Junjo shopping street, beyond the
// north exit. The lettering, backboard and the arch have separate depths.
shopping_street :: proc(scene: ^Node) {
	g := group(scene, 29, .12, -3.18, -math.PI / 2)
	RUST :: Paint{0xb54b28, .63, .23, 0}
	STEEL :: Paint{0x563a32, .61, .45, 0}
	IVORY :: Paint{0xe7daba, .73, .1, 0}
	GLOW :: Paint{0xffebc1, .46, .06, .88}
	ribbon: Outline
	line_to(&ribbon, -3.46, .01)
	curve_to(&ribbon, -2.84, 1.93, 0, 3.05)
	curve_to(&ribbon, 2.84, 1.93, 3.46, .01)
	line_to(&ribbon, 3, .01)
	curve_to(&ribbon, 2.26, 1.73, 0, 2.67)
	curve_to(&ribbon, -2.26, 1.73, -3, .01)
		put(g, extruded_geometry(ribbon[:], .75, {.033, .03}), RUST, 0)
	panel: Outline
	line_to(&panel, -3.1, .29)
	line_to(&panel, -2.91, .6)
	curve_to(&panel, -1.17, 2.24, 0, 2.58)
	curve_to(&panel, 1.17, 2.24, 2.91, .6)
	line_to(&panel, 3.1, .29)
		put(g, extruded_geometry(panel[:], .42), IVORY, {0, 0, .15})
	for side in ([?]f64{-1, 1}) {
		rod(g, STEEL, side * 3.92, -7.62, .29, side * 3.92, .72, .29, .158, 12)
		put(g, carving(.Arch_Pier), RUST, {side * 3.92, .71, .33})
		box(g, RUST, side * 3.44, .82, .29, .64, .88, .57)
		for x in ([?]f64{side * .57, side * 1.77}) {
			put(g, carving(.Lantern_Cap), STEEL, {x, .3, .34})
			put(g, carving(.Lantern_Glass), GLOW, {x, .146, .34})
		}
	}
	rod(g, STEEL, -3.92, -.74, .28, 3.92, -.74, .28, .041)
	letters :: proc(g: ^Node, name: Artwork, width, height, y: f64) {
		material := label(name, .13)
		material.cutoff = .42
		raise(sheet(g, material, 0, y, .62, width, height))
	}
	letters(g, .Arch_Koenji, 2.14, .76, 1.67)
	letters(g, .Arch_Junjo, 4.57, .82, .82)
}

@(private="package")
build_streets :: proc(scene: ^Node) {
	rand := new_clone(Random(2966), context.temp_allocator)
	crown := new_material({
		color_map = picture(.Tree_Crown, rand),
		roughness = .82,
		cutoff    = .48,
		look      = .Crown,
		organic   = true,
		two_sided = true,
	})
	notice := label(.Viaduct_Notice)
	asphalt := concrete("asphalt_02", 0x8b8884, .86, .4, sculpt(.Gravel))
	CURB :: Paint{0xb7b4ae, .81, .1, 0}
	IVORY :: Paint{0xd8d5c3, .8, .1, 0}
	CHROME :: Paint{0x9c9e9d, .45, .52, 0}
	LAMP :: Paint{0xffecd5, .47, 0, 1.21}
	paving(scene, asphalt, 0, 0, 516, 530, 5, -7.5)
	for side in ([?]f64{1, -1}) {
		outer := 8.5 if side == 1 else -16
		center := outer + side * 5.45
		viaduct(scene, notice, outer)
		distribution(scene, outer + side * 2, rand)
		for lane in ([?]f64{-1, 1}) {
			put(scene, carving(.Curb), CURB, {center + lane * 4.1, -7.443, 0})
			box(scene, IVORY, center + lane * 3.05, -7.485, 0, .132, .02, 278)
		}
		for z := -117.0; z < 120; z += 9 {
			box(scene, IVORY, center, -7.48, z, .14, .025, 4.43)
		}
		for z in ([?]f64{-50, -11, 39}) {
			for i in -4 ..= 4 {
				box(scene, IVORY, center + f64(i) * .7, -7.463, z, .37, .019, 2.94)
			}
		}
		for z := -85.0; z < 96; z += 16.5 {
			px := center + side * 3.76
			rod(scene, CHROME, px, -7.5, z, px, -.41, z, .081)
			rod(scene, CHROME, px, -.53, z, px - side * 1.46, -.04, z, .055)
			put(scene, carving(.Street_Lamp), CHROME, {px - side * 1.49, -.08, z}, {0, 0 if side > 0 else math.PI, 0})
			box(scene, LAMP, px - side * 1.49, -.17, z, .625, .068, .33)
			tree(scene, rand, crown, px, -7.36, z + 5.4, 6.61 + random(rand) * 3.14)
		}
	}
	shopping_street(scene)
	for entry in ([?][2]f64{{21, 4.35}, {22, -9.83}, {25, -10.4}, {26, 3.95}}) {
		x, z := expand_values(entry)
		tree(scene, rand, crown, x, -7.5, z, 8.9 + random(rand) * 2.34)
	}
}
