#+private file
package model

import "core:math"
import "core:math/linalg"

SCALE :: Paint{0x5d3426, .83, .2, 0}
IRON :: Paint{0x342421, .83, .2, 0}
RUST :: Paint{0x8b4b2b, .83, .2, 0}
SEAM :: Paint{0x231f1d, .83, .2, 0}
CHALK :: Paint{0xb4a286, .83, .2, 0}
STEEL :: Paint{0x877864, .65, .38, 0}
SEAT :: Paint{0x5e453b, .91, 0, 0}

Wreck :: struct {
	dice:         Random,
	glass, metal: ^Material,
}

// Roll the roof over the ribs. On the side sheets, corrosion spreads in
// vertical runs beneath failed seams. Areas eaten through are real holes.
plate :: proc(g: ^Node, wreck: ^Wreck, x: f64, y: f64, z: f64, w: f64, h: f64, damage: f64, roof := false) -> ^Node {
	dice := &wreck.dice
	columns := max(3, int(math.ceil(w * 10)))
	rows := max(3, int(math.ceil(h * 12)))
	geometry := plane_geometry(w, h, columns, rows)
	geometry.shape = .Other
	geometry.colors = make([][3]f32, len(geometry.positions))
	erosion := make([]f32, len(geometry.positions), context.temp_allocator)
	Pit :: struct {
		at, reach: [2]f64,
	}
	pits := make([]Pit, int(math.ceil(w * h * 2.5 + damage)), context.temp_allocator)
	for &pit in pits {
		pit.at = {w * (random(dice) - .5), h * (random(dice) - .5)}
		pit.reach = {.06 + math.pow(random(dice), 2) * .48, .11 + random(dice) * .39}
	}
	for &position, i in geometry.positions {
		at := [2]f64{f64(position.x), f64(position.y)}
		u, v := i % (columns + 1), i / (columns + 1)
		oxide := .065 + .18 * damage + random(dice) * .19
		for pit in pits {
			d := (at - pit.at) / pit.reach
			oxide += max(0, 1 - d.x * d.x - d.y * d.y) * (.5 + damage * .59)
		}
		border := u == 0 || v == 0 || u == columns || v == rows
		if border {
			oxide += random(dice) * .24
		}
		erosion[i] = f32(oxide)
		depth := .206 * (1 - math.pow(at.x / 1.42, 6)) if roof else 0
		curl := min(.13, .013 + math.pow(oxide, 4) * .05)
		jitter := .009 if border else .051
		position.x = f32(at.x + (random(dice) - .5) * jitter)
		position.y = f32(at.y + (random(dice) - .5) * jitter)
		position.z = f32(depth + (random(dice) - .52) * curl)
		stripe := !roof && (abs(y + at.y - .445) < .13 || abs(y + at.y - 2.323) < .039)
		color := linear(0xe78728 if stripe else 0xb5b8ab if roof else 0xede6c9)
		color = linalg.lerp(color, linear(RUST.color), min(1, math.pow(oxide, 2.2) * 1.29))
		color = linalg.lerp(color, linear(IRON.color), min(1, max(0, oxide - .71) * 2.25))
		geometry.colors[i] = narrow(color * (.74 + random(dice) * .36))
	}
	kept := 0
	for i := 0; i < len(geometry.indices); i += 3 {
		corners := [3]u32{geometry.indices[i], geometry.indices[i + 1], geometry.indices[i + 2]}
		if f64(erosion[corners[0]]) + f64(erosion[corners[1]]) + f64(erosion[corners[2]]) < 3.28 - .77 * damage {
			copy(geometry.indices[kept:], corners[:])
			kept += 3
		}
	}
	geometry.indices = geometry.indices[:kept]
	geometry.normals = average_normals(geometry.positions, geometry.indices)
	return put(g, geometry, wreck.metal, {x, y, z}, {-math.PI / 2 if roof else 0, 0, 0})
}

// Thin irregular shards held in the channels. The clear centre is open,
// so the viewer can see across both window rows to the far platform.
shards :: proc(g: ^Node, wreck: ^Wreck, x: f64, y: f64, z: f64, w: f64, h: f64, glass_left: f64) {
	dice := &wreck.dice
	for d in ([?]f64{-1, 1}) {
		if random(dice) > .41 + glass_left {
			continue
		}
		pane: Outline
		line_to(&pane, -w / 2, 0)
		line_to(&pane, w / 2, 0)
		count := int(math.ceil(w * 14))
		for i := count; i >= 0; i -= 1 {
			u := f64(i) / f64(count)
			depth := glass_left * (.13 + math.pow(u - .5, 2) * 2.2) + .22 * math.pow(random(dice), 3)
			line_to(&pane, (u - .5) * w, -d * h * min(.463, depth))
		}
		put(g, flat_geometry(pane[:]), wreck.glass, {x, y + d * h / 2, z})
	}
}

underframe :: proc(g: ^Node, wreck: ^Wreck, car: int) {
	dice := &wreck.dice
	for side in ([?]f64{-1, 1}) {
		box(g, IRON, side * 1.31, -.115, 0, .148, .229, 19.45)
		box(g, SCALE, side * 1.407, -.049, 0, .056, .074, 19.5)
		rod(g, SEAM, side * .937, -.202, -9.6, side * .937, -.202, 9.6, .053)
	}
	for i in -9 ..= 9 {
		box(g, SCALE, 0, -.143, f64(i), 2.623, .126, .117)
		if car < 2 || random(dice) > .38 {
			box(g, Paint{0x423c30, .91, 0, 0}, 0, -.052, f64(i), 2.62, .092, .992)
		}
	}
	for base in ([?]f64{-6.65, 6.65}) {
		for t in ([?]f64{-1, 1}) {
			z := base + t * .978
			rod(g, IRON, -.883, -.695, z, .883, -.695, z, .096, 10)
			for d in ([?]f64{-1, 1}) {
				rod(g, SCALE, d * .498, -.695, z, d * .631, -.695, z, .41, 18)
				rod(g, IRON, d * .632, -.695, z, d * .677, -.695, z, .303, 16)
				rod(g, RUST, d * .79, -.695, z, d * .926, -.695, z, .137, 10)
				box(g, IRON, d * .849, -.584, z, .197, .269, .351)
			}
		}
		for s in ([?]f64{-1, 1}) {
			box(g, SCALE, s * .878, -.531, base, .22, .238, 2.72)
			rod(g, IRON, s * .78, -.54, base, s * .78, -.192, base, .233)
		}
	}
	for i in -3 ..= 3 {
		h := random(dice) * .138
		box(g, IRON if i % 2 != 0 else SCALE, 0, -.413 - h, f64(i), 2.21, .405, .974, 0, 0, h - .05)
		for j in 0 ..< 6 {
			box(g, SEAM, 1.102, -.456 + f64(j) * .043 - h, f64(i), .023, .024, .766)
		}
	}
}

roof :: proc(g: ^Node, wreck: ^Wreck, car: int) {
	dice := &wreck.dice
	for i in -9 ..= 9 {
		fallen := car == 2 && i < -1
		if fallen && random(dice) < .47 {
			continue
		}
		support := group(g, 0, .22 + random(dice) * .74 if fallen else 2.38, f64(i))
		if fallen {
			support.angles.z = random(dice) * .48 - .24
		}
		for d in ([?]f64{-1, 1}) {
			rod(support, SCALE, d * 1.411, 0, 0, d * 1.135, .145, 0, .044, 6)
			rod(support, IRON, d * 1.135, .145, 0, d * .758, .201, 0, .042, 6)
		}
		box(support, SCALE, 0, .202, 0, 1.558, .073, .078)
	}
	for d in ([?]f64{-1, 1}) {
		if car < 2 {
			box(g, IRON, d * .792, 2.526, 0, .085, .108, 19.5)
		}
		rod(g, RUST, d * 1.383, 2.381, -9.7 if car < 2 else -.94, d * 1.383, 2.381, 9.732, .045)
	}
	for i in -6 ..= 6 {
		if car == 2 && i < 0 {
			continue
		}
		if (car > 0 || i < 0) && random(dice) < .23 + .146 * f64(car) {
			continue
		}
		plate(g, wreck, 0, 2.412, f64(i) * 1.5, 2.844, 1.498, .45 + .2 * f64(car), true)
	}
	if car == 2 {
		return
	}
	vents := group(g, 0, 2.582, 0)
	box(vents, IRON, 0, .044, 0, 1.794, .123, 4.364)
	for i in -13 ..= 13 {
		if random(dice) > .79 {
			continue
		}
		box(vents, SCALE, 0, .158, f64(i) * .155, 1.822, .128, .046, random(dice) * .46)
	}
	if car == 1 {
		box(g, SEAM, 0, 2.648, 5.34, 1.657, .092, 1.917)
		for d in ([?]f64{-1, 1}) {
			rod(g, IRON, d * .246, 2.699, 5, d * .246, 3.06, 6.242, .041)
			rod(g, RUST, d * .246, 3.06, 6.242, .426 + d * .246, 2.89, 5.088, .034)
		}
		rod(g, SEAM, -.271, 2.967, 5.04, 1.215, 2.785, 5.091, .034)
	}
}

passenger_bay :: proc(g: ^Node, wreck: ^Wreck, x: f64, collapse: bool, damage: f64) {
	dice := &wreck.dice
	upper := .94 if collapse else 2.34
	// Seat pans survive long after the cloth and stuffing have gone.
	for i in -3 ..= 3 {
		cx := x + f64(i) * .439
		if random(dice) > .78 {
			continue
		}
		torn := random(dice) < .13 + damage * .4
		chair := group(g, cx, .119 if torn else .386, -.8 if torn else -.367)
		if torn {
			chair.angles = {-.31, .14, random(dice) - .52}
		}
		box(chair, SCALE, 0, 0, 0, .425, .062, .526)
		if random(dice) > .34 {
			slab(chair, SEAT, 0, .071, 0, .409, .103, .479, .039)
		}
		box(chair, SEAT, 0, .298, .213, .414, .536, .091, .11)
		if i % 2 == 0 && !torn {
			box(g, IRON, cx, .174, -.49, .054, .351, .044)
		}
	}
	box(g, IRON, x, .321, -.387, 3.201, .116, .203)
	box(g, SCALE, x, .692, 0, 3.11, .068, .077)
	for d in ([?]f64{-1, 1}) {
		post := x + d * 1.487
		rod(g, STEEL, post, .323, -.571, post + (random(dice) - .5) * .182, upper, -.556, .023)
		box(g, IRON, post, upper / 2, 0, .058, upper, .071)
	}
	if collapse {
		return
	}
	box(g, SEAM, x, 1.886, 0, 3.039, .061, .067)
	if random(dice) > .19 {
		box(g, IRON, x, 1.288, 0, .043, 1.149, .044, 0, 0, (random(dice) - .5) * .076)
		for d in ([?]f64{-1, 1}) {
			shards(g, wreck, x + d * .746, 1.289, .003, 1.46, 1.149, random(dice) * .79)
		}
	}
	if random(dice) > .4 {
		sag := math.pow(random(dice), 3) * .43
		rod(g, STEEL, x - 1.51, 1.016, .026, x + 1.51, 1.016 - sag, .026, .013)
	}
	// A few brittle straps still hang from the overhead grab rail.
	rod(g, SCALE, x - 1.63, 2.233, -.69, x + 1.63, 2.233, -.69, .027)
	for d in ([?]f64{-1, 1}) {
		rod(g, IRON, x + d * 1.51, 2.225, -.69, x + d * 1.51, 2.392, -.048, .023)
	}
	for j in -3 ..= 3 {
		if random(dice) > .61 {
			continue
		}
		px := x + f64(j) * .416
		base := 1.845 + .095 * random(dice)
		box(g, CHALK, px, (base + 2.24) * .5, -.69, .024, 2.24 - base, .012)
		if random(dice) > .71 {
			continue
		}
		for s in ([?]f64{-1, 1}) {
			rod(g, STEEL, px, base, -.69, px + .065 * s, base - .109, -.69, .012, 5)
		}
		box(g, STEEL, px, base - .109, -.69, .132, .022, .019)
	}
}

door_pair :: proc(g: ^Node, wreck: ^Wreck, x: f64, collapse: bool, damage: f64) {
	dice := &wreck.dice
	for d in ([?]f64{-1, 1}) {
		box(g, SCALE, x + d * .686, 1.024, 0, .054, 2.043, .079)
		if collapse || random(dice) < damage * .66 {
			continue
		}
		stuck := random(dice)
		jam := .463 if stuck < .31 else .166 if stuck < .48 else 0
		leaf := group(g, x + d * (.33 + jam), .016, -.078 if jam != 0 else .012)
		if stuck > .66 && damage > .37 {
			leaf.angles.x = -.14 - .39 * random(dice)
			leaf.angles.z = d * .027
		}
		plate(leaf, wreck, 0, .424, 0, .638, .808, damage)
		plate(leaf, wreck, 0, 1.899, 0, .638, .189, damage)
		for dir in ([?]f64{-1, 1}) {
			dx := dir * .268
			box(leaf, SCALE if dir == d else IRON, dx, 1.01, 0, .099, 2.008, .048)
			box(leaf, SEAM, dir * .315, 1.01, .018, .017, 2.008, .039)
		}
		for h in ([?]f64{.822, 1.81}) {
			box(leaf, SEAM, 0, h, .006, .447, .057, .065)
		}
		shards(leaf, wreck, 0, 1.31, .007, .446, .983, .27 + random(dice) * .48)
		box(leaf, STEEL, d * .28, .898, .039, .023, .138, .012)
		box(leaf, IRON, 0, .036, 0, .628, .061, .042)
	}
	box(g, IRON, x, 2.045, 0, 1.442, .065, .09)
	box(g, STEEL, x, .011, .019, 1.418, .037, .116)
	if !collapse {
		plate(g, wreck, x, 2.214, .043, 1.334, .321, damage)
	}
}

sides :: proc(g: ^Node, wreck: ^Wreck, car: int) {
	dice := &wreck.dice
	WEAR := [3]f64{.35, .59, .85}
	wear := WEAR[car]
	for d in ([?]f64{-1, 1}) {
		side := group(g, d * 1.421, 0, 0, d * math.PI / 2)
		for x in ([?]f64{-5, 0, 5}) {
			lost := car == 2 && x * d > 0
			passenger_bay(side, wreck, x, lost, wear)
			plate(side, wreck, x, .338, .042, 3.596, .663, wear)
			if !lost {
				plate(side, wreck, x, 2.136, .042, 3.592, .467, wear)
				for s in ([?]f64{-1, 1}) {
					plate(side, wreck, x + s * 1.642, 1.294, .041, .287, 1.211, wear)
				}
			}
			// Ribbons of the outer skirt peel away from the sill.
			if random(dice) < .72 {
				flap := plate(side, wreck, x - .44, .297, .064, 1.422, .098, wear)
				flap.angles = {.144, .066, -.225}
			}
		}
		for x in ([?]f64{-7.5, -2.5, 2.5, 7.5}) {
			fallen := car == 2 && x * d > 0
			door_pair(side, wreck, x, fallen, wear)
		}
		for end in ([?]f64{-1, 1}) {
			cab := end == -d && car == 0
			x := end * 8.977
			plate(side, wreck, x, .361, .042, 1.538, .711, wear)
			if car == 2 && end == d {
				continue
			}
			for s in ([?]f64{-1, 1}) {
				px := x + s * .592
				box(side, IRON, px, 1.194, 0, .088, 2.358, .068)
				plate(side, wreck, px, 1.347, .045, .325, 1.277, wear)
			}
			plate(side, wreck, x, 2.168, .041, 1.536, .442, wear)
			shards(side, wreck, x, 1.335, .003, .857, 1.251, .67 if cab else .23)
			for y in ([?]f64{.718, 1.956}) {
				box(side, SEAM, x, y, 0, .937, .061, .094)
			}
			if cab {
				box(side, STEEL, x + end * .542, 1.044, .073, .043, .23, .041)
			}
		}
		for i in -9 ..= 9 {
			z := -f64(i) * d
			short := car == 2 && z < -1
			h := .474 + .893 * random(dice) if short else 2.284
			if abs(i) % 5 == 2 && !short {
				continue
			}
			if i % 5 == 0 && !short {
				continue
			}
			tilt := .36 * (random(dice) - .5) if short else 0
			// Uprights terminate at the sill and header around each window.
			box(side, SCALE, f64(i), .327, -.047, .049, .651, .091)
			if short {
				box(side, SCALE, f64(i), h * .5, -.047, .061, h, .084, tilt)
			} else {
				box(side, SCALE, f64(i), 2.11, -.047, .049, .443, .091)
			}
		}
	}
}

cab :: proc(g: ^Node, wreck: ^Wreck) {
	dice := &wreck.dice
	front := group(g, 0, 0, 9.748)
	// The rounded surround is broken into sections to leave the windscreen
	// and the space below the instrument panel open to the light.
	slab(front, IRON, 0, 2.329, .017, 2.855, .493, .343, .131)
	slab(front, SEAM, 0, 2.303, .127, 2.662, .372, .185, .089)
	slab(front, SCALE, 0, .132, .037, 2.745, .25, .37, .108)
	slab(front, IRON, 0, .755, .048, 2.677, .189, .341, .076)
	plate(front, wreck, 0, .424, .223, 2.726, .653, .273)
	box(front, SEAM, 0, .817, .227, 2.609, .104, .057)
	box(front, RUST, 0, 1.482, .159, .064, 1.272, .086, 0, 0, -.027)
	box(front, STEEL, 0, 1.482, .213, .032, 1.278, .018, 0, 0, -.027)
	badge := label(.Wreck_Badge, seed = dice)
	sheet(front, badge, -.718, .723, .263, .683, .126, 0, 0, -.046)
	slab(front, SEAM, 0, 2.348, .231, 1.455, .263, .049, .018)
	for j in 0 ..< 5 {
		box(front, IRON, 0, 2.25 + f64(j) * .046, .258, 1.384, .017, .006)
	}
	for d in ([?]f64{-1, 1}) {
		slab(front, SCALE, d * 1.35, 1.28, .017, .187, 2.391, .328, .083)
		box(front, SEAM, d * 1.255, 1.484, .164, .061, 1.398, .083)
		box(front, STEEL, d * 1.389, 1.401, .146, .056, 1.744, .042, 0, 0, d * .035)
		x := d * 1.007
		slab(front, STEEL, x, 2.319, .221, .431, .201, .079, .038)
		box(front, SEAM, x, 2.319, .262, .38, .167, .024)
		for k in ([?]f64{-1, 1}) {
			rod(front, RUST, x + k * .091, 2.319, .268, x + k * .091, 2.319, .306, .073, 14)
			rod(front, SEAM, x + k * .091, 2.319, .304, x + k * .091, 2.319, .309, .058, 14)
			if d > 0 {
				rod(front, STEEL, x + k * .091, 2.319, .308, x + k * .091, 2.319, .315, .027, 10)
			}
		}
		shards(front, wreck, d * .633, 1.491, .164, 1.209, 1.277, .86 if d > 0 else .45)
		rod(front, IRON, d * .746, .832, .249, d * .41, 1.226 if d > 0 else .891, .278, .018)
		box(front, SEAM, d * .489, 1.172 if d > 0 else .938, .287, .702, .034, .027, 0, 0, .151 if d > 0 else -.073)
		box(front, SCALE, d * .863, -.314, .056, .876, .447, .225, .193, 0, -.147 * d)
		rod(front, IRON, d * .682, -.139, .11, d * .476, -.546, -.03, .042)
		rod(front, SEAM, d * .51, -.55, 0, d * .281, -.326, .088, .024)
	}
	// Detached glazing gasket and a length of the windscreen heater loom.
	last := [3]f64{1.252, 1.926, .203}
	for i in 1 ..= 12 {
		t := f64(i) / 12
		pt := [3]f64{1.252 - .176 * math.sin(t * 4.14), 1.926 - t * 1.123, .203 + .23 * t * t}
		rod(front, SEAM, last[0], last[1], last[2], pt[0], pt[1], pt[2], .015, 6)
		last = pt
	}
	for entry in ([?][2]f64{{-.983, 2.31}, {-1.056, 2.274}}) {
		x, y := expand_values(entry)
		rod(front, SCALE, x, y, .285, x + .052, y - .11, .383, .009, 5)
		rod(front, SEAM, x + .052, y - .11, .383, x + .061, y - .412, .341, .009, 5)
	}
	box(front, IRON, 0, -.175, .203, .563, .354, .632)
	box(front, SCALE, 0, -.194, .536, .686, .329, .197, .034, 0, -.102)
	box(front, SEAM, 0, -.171, .635, .39, .082, .024)
	// Through the broken windshield: a desk, a seat and the cab partition.
	box(front, IRON, 0, .777, -.281, 2.422, .116, .646)
	box(front, SEAM, .43, .897, -.351, 1.283, .207, .289, -.263)
	for j in 0 ..< 4 {
		rod(front, STEEL, .086 + .202 * f64(j), .961, -.415, .086 + .202 * f64(j), 1.048, -.426, .055, 10)
	}
	rod(front, SCALE, .648, 0, -1.07, .648, .66, -1.07, .062)
	slab(front, SEAT, .648, .638, -1.07, .571, .157, .527, .057)
	slab(front, SEAT, .648, 1.022, -1.32, .507, .773, .153, .059, -.256)
	for d in ([?]f64{-1, 1}) {
		plate(front, wreck, d * .881, .569, -1.578, .982, 1.123, .53)
		box(front, IRON, d * .415, 1.145, -1.574, .084, 2.284, .084)
	}
}

vestibule :: proc(g: ^Node, wreck: ^Wreck, d: f64) {
	end := group(g, 0, 0, 9.682 * d)
	for s in ([?]f64{-1, 1}) {
		plate(end, wreck, s * .951, 1.171, 0, .913, 2.321, .72)
		box(end, IRON, s * .508, 1.102, 0, .123, 2.21, .119)
		for j in 0 ..< 3 {
			box(end, SEAM, s * .628, 1.09, (.072 + f64(j) * .094) * d, .098, 2.239, .051)
		}
	}
	box(end, IRON, 0, 2.217, 0, 1.281, .171, .166)
	box(end, SCALE, 0, -.143, 0, .565, .312, .688)
}

@(private="package")
build_wreck :: proc(root: ^Node) {
	wreck := Wreck{
		dice  = 217033,
		glass = new_material({
			tint        = linear(0x48615a),
			opacity     = .67,
			roughness   = .23,
			metalness   = .32,
			two_sided   = true,
			transparent = true,
		}),
		metal = new_material({roughness = .83, metalness = .27, scan = scan(.Enamel, 0), two_sided = true, colored_vertices = true}),
	}
	dice := &wreck.dice
	train := group(root, -5.99, 0, -12.25)
	for car in 0 ..< 3 {
		g := group(train, 0, -.06 * f64(car), -20 * f64(car))
		LEAN := [3]f64{0, -.017, .042}
		g.angles.z = LEAN[car]
		underframe(g, &wreck, car)
		roof(g, &wreck, car)
		sides(g, &wreck, car)
		if car == 0 {
			cab(g, &wreck)
		} else {
			vestibule(g, &wreck, 1)
		}
		if car != 2 {
			vestibule(g, &wreck, -1)
		}
		// Dislodged trim, chips of oxidised metal and the remains of padding.
		for j in 0 ..< 166 {
			x := (random(dice) - .5) * 2.586
			z := (random(dice) - .5) * 18.4
			piece := CHALK if j % 4 == 0 else RUST if j % 3 != 0 else IRON
			box(g, piece, x, random(dice) * .04, z, .027 + math.pow(random(dice), 3) * .21, .024, .082 + math.pow(random(dice), 4) * .41, .016, random(dice) * math.PI, random(dice) * .123)
		}
	}
}
