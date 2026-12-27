#+private file
package model

import "core:math"

BLACK :: Paint{0x1f201e, .89, .09, 0}
RUST :: Paint{0x834125, .87, .24, 0}
IRON :: Paint{0x665345, .69, .49, 0}
FADED :: Paint{0xaeab96, .73, .24, 0}
COPPER :: Paint{0x91704f, .66, .43, 0}
DARK :: Paint{0x292928, .68, .38, 0}
SHARD :: Paint{0x708884, .27, .46, 0}

@(rodata)
leads := [5]Paint{BLACK, RUST, COPPER, DARK, {0x284140, .81, .14, 0}}

@(private="package")
wire :: proc(parent: ^Node, mat: Finish, radius: f64, points: ..[3]f64) {
	tube(parent, mat, points, len(points) * 3, radius, 5)
}

// Keep each torn edge as geometry. It casts a real silhouette and retains the
// original ink UVs, even where a corner has curled away from the back plate.
@(private="package")
torn :: proc(mesh: ^Node, left: f64, right: f64, rand: ^Random, curl := .016) {
	if !is_shape(mesh, .Plane) {
		return
	}
	// What stood out of it has come off. The print is still there.
	for letters in mesh.children {
		letters.hidden = true
	}
	w, h := expand_values(mesh.geometry.size)
	n := max(8, int(nearest(33 * w)))
	m := new_mold()
	phase := random(rand) * 6
	for i in 0 ..= n {
		u := f64(i) / f64(n)
		x := (u - .5) * w
		cut := math.lerp(left, right, u)
		rough := (.43 * math.sin(phase + u * 11) + random(rand) - .52) * min(.14, cut * .65)
		depth := min(1, max(.006, cut + rough))
		for j in 0 ..< 3 {
			v := depth * f64(j) * .5
			peel := curl * (.22 + .35 * math.cos(u * 17 + phase) + random(rand) * .44)
			vertex(&m, {x, (.5 - v) * h, max(0, peel) * math.pow(f64(j) * .5, 3)})
			append(&m.uvs, [2]f32{f32(u), f32(1 - v)})
			if i == 0 || j == 0 {
				continue
			}
			k := i * 3 + j
			triangle(&m, k - 4, k - 3, k - 1)
			triangle(&m, k - 3, k, k - 1)
		}
	}
	mesh.geometry = cast_mold(m)
}

broken_piece :: proc(parent: ^Node, mat: Finish, outline: [][2]f64, z, depth: f64) -> ^Node {
	return put(parent, extruded_geometry(outline, depth), mat, {0, 0, z})
}

broken_glazing :: proc(g: ^Node, rand: ^Random) {
	// Slivers caught in the metal guides, with the centre completely gone.
	for side in ([?]f64{-1, 1}) {
		x := .554 * side
		for i in 0 ..< 7 {
			if random(rand) < .32 {
				continue
			}
			y := .887 + f64(i) * .118
			broken_piece(g, SHARD, {{x, y}, {x, y + .117}, {x - side * .017, y + .104}, {x - side * (.026 + random(rand) * .083), y + .026 + random(rand) * .081}, {x - side * .017, y + .023}}, .429, .004)
		}
	}
	for i in 0 ..< 28 {
		w := .009 + math.pow(random(rand), 2) * .061
		m := broken_piece(g, IRON if i % 3 == 0 else SHARD, {{0, 0}, {w, w * .21}, {w * .76, w * .47}, {-w * .4, w * .83}}, 0, .003)
		m.position = {(random(rand) - .5) * 1.28, .004 + random(rand) * .004, .491 + math.pow(random(rand), 3) * .43}
		m.angles = {-math.PI / 2, .03 * random(rand), random(rand) * 6}
	}
}

stock :: proc(g: ^Node, original: []^Node, ruined: bool, rand: ^Random) {
	current: [dynamic]^Node
	for part in original {
		if part.position.y > .895 && part.position.y < 1.75 && part.position.z > .305 {
			append(&current, part)
		}
		if is_glass(part.finish) {
			part.hidden = true
		}
	}
	for j in 0 ..< 3 {
		y := .953 + .268 * f64(j)
		shelf := group(g, -.548, y, .349)
		tilt := -.19 if ruined && j == 1 else -.028 * random(rand)
		missing: [12]bool
		for &it in missing {
			it = random(rand) < (.82 if ruined else .52)
		}
		for part in current {
			p := part.position
			if p.y < y - .066 || p.y > y + .202 || abs(p.x) > .548 || part.hidden {
				continue
			}
			if abs(p.z - .367) < .001 {
				index := int(nearest((p.x / 1.1) * 12 + 5.5))
				if missing[index] || tilt < -.1 {
					part.hidden = true
				}
			} else if p.z > .45 && random(rand) < .62 {
				part.hidden = true
			} else if is_shape(part, .Plane) {
				if ruined && j != 2 {
					part.hidden = true
				} else if j == 1 {
					torn(part, 1, .1, rand, .005)
				}
			}
			part.position -= shelf.position
			add(shelf, part)
		}
		shelf.angles = {tilt * 1.46, 0, tilt}
		for _ in 0 ..< 5 {
			w := .017 + random(rand) * .032
			box(shelf, IRON, random(rand) * 1.03 + .026, .011, .037, w, .008, .06, 0, random(rand) * .41)
		}
	}
	box(g, DARK, 0, 1.322, .276, 1.112, .856, .009)
	for i in -5 ..= 5 {
		x := f64(i) * .102
		box(g, IRON, x, 1.307, .288, .009, .788, .018)
		for y in ([?]f64{1.07, 1.36, 1.612}) {
			box(g, BLACK, x + .021, y, .282, .014, .057, .004)
		}
	}
	for i in 0 ..< (6 if ruined else 2) {
		x := random(rand) * .931 - .47
		end := 1.63 - random(rand) * .59
		wire(g, leads[i % 5], .004 + random(rand) * .004, {x, 1.738, .386}, {x + .013, 1.662, .379}, {x + .042, end + .01, .449}, {x + .008, end - .065, .469}, {x - .029, end - .043, .489})
		rod(g, COPPER, x - .029, end - .043, .489, x - .041, end - .04, .493, .003)
	}
	broken_glazing(g, rand)
}

compressor :: proc(g: ^Node, rand: ^Random) {
	box(g, BLACK, 0, .496, .278, 1.192, .807, .011)
	for s in ([?]f64{-1, 1}) {
		box(g, IRON, .596 * s, .478, .349, .028, .805, .185)
		box(g, RUST, .579 * s, .478, .437, .048, .819, .021)
		for i in 0 ..< 6 {
			box(g, BLACK, .58 * s, .146 + f64(i) * .126, .448, .018, .048, .006)
		}
	}
	box(g, IRON, 0, .105, .351, 1.18, .037, .152)
	box(g, IRON, 0, .858, .408, 1.164, .042, .038)
	for i in 0 ..< 17 {
		x := -.504 + f64(i) * .026
		box(g, DARK, x, .536, .307, .017, .477, .04)
	}
	for i in 0 ..< 10 {
		y := .339 + f64(i) * .044
		rod(g, IRON, -.521, y, .342, -.075, y, .342, .012)
		s := .448 if i % 2 != 0 else 0
		if i != 9 {
			wire(g, COPPER, .009, {s - .521, y, .342}, {s - .541 + f64(i % 2) * .04, y + .023, .342}, {s - .521, y + .044, .342})
		}
	}
	fan := group(g, .257, .554, .309)
	rod(fan, DARK, 0, 0, -.015, 0, 0, .007, .214, 32)
	for i in 0 ..< 7 {
		if i == 5 {
			continue
		}
		blade := group(fan, 0, 0, .022)
		blade.angles.z = f64(i) * math.PI * 2 / 7
		box(blade, IRON, .098, .014, 0, .167, .055, .012, .41, 0, .17)
	}
	rod(fan, RUST, 0, 0, 0, 0, 0, .061, .051, 14)
	for i in 1 ..= 6 {
		rim := torus_geometry(f64(i) * .035, .0036, 5, 28, math.PI * 1.63 if i == 6 else math.PI * 2)
		put(fan, rim, IRON, {0, 0, .064 + f64(i) * .001})
	}
	for i in 0 ..< 5 {
		a := f64(i) * 2 * math.PI / 5
		rod(fan, IRON, 0, 0, .071, .21 * math.cos(a), .21 * math.sin(a), .071, .005)
	}
	box(g, DARK, .048, .216, .31, .846, .128, .048)
	for i in 0 ..< 5 {
		x := .453 - f64(i) * .037
		box(g, COPPER, x, .217, .347, .013, .041, .026)
		wire(g, leads[i], .007, {x, .22, .348}, {x, .186, .39}, {x - .044, .125, .414}, {x - .108, .137, .391}, {x - .112, .211 + random(rand) * .12, .369})
	}
	for i in 0 ..< 7 {
		x := .539 - f64(i) * .013
		wire(g, leads[i % 5], .005, {x, .84, .329}, {x - .033, .795, .389}, {x - .19, .789 - random(rand) * .07, .445}, {x - .41, .45 + random(rand) * .24, .499}, {x - .467, .434 + random(rand) * .19, .475})
	}
}

door :: proc(g: ^Node, body: Finish, rand: ^Random) {
	d := group(g, -.602, .087, .45, -.103)
	d.angles.z = -.064
	broken_piece(d, body, {{0, 0}, {1.181, 0}, {1.175, .064}, {.9, .079}, {.885, .055}, {.821, .116}, {.786, .082}, {.69, .093}, {.603, .1}, {.52, .119}, {.434, .226}, {.423, .163}, {.336, .275}, {.343, .231}, {.243, .352}, {.24, .498}, {.201, .524}, {.214, .598}, {.174, .611}, {.15, .78}, {0, .78}}, 0, .021)
	for y in ([?]f64{.14, .684}) {
		rod(d, RUST, 0, y - .052, .015, 0, y + .05, .015, .016)
		box(d, RUST, .038, y, .027, .071, .041, .01)
		rod(d, DARK, .055, y, .029, .055, y, .04, .008)
	}
	for i in 0 ..< 9 {
		x := .132 + f64(i) * .083
		box(d, BLACK, x, .046, .023, .062, .009, .003)
	}
	for _ in 0 ..< 10 {
		y := .2 + random(rand) * .37
		s := .005 + random(rand) * .017
		box(d, RUST, .053 + random(rand) * .112, y, .022, s, .011, .006, 0, 0, random(rand) * 1.6)
	}
	// Detached grille buckled against the remaining bottom hinge.
	grille := group(g, .231, .099, .543)
	grille.angles = {-.51, -.13, -.105}
	for i in -3 ..= 3 {
		box(grille, IRON, 0, f64(i) * .018, 0, .578, .006, .012, 0, random(rand) * .04)
	}
	for i in -2 ..= 2 {
		box(grille, RUST, f64(i) * .131, 0, .004, .013, .134, .018)
	}
}

// Dust and scuffs. They are no print that tears, and go with what they are on.
@(private="file", require_results)
is_film :: proc(part: ^Node) -> bool {
	material, ok := part.finish.(^Material)
	return ok && material.transparent && material.aging > 0
}

@(private="package")
derelict_vendor :: proc(g: ^Node, rand: ^Random) {
	wreck := g.position.z == 4.55
	original := snapshot(g)
	enamel: Finish = FADED
	// Keep the chassis and rear service panel. Work on components in cabinet
	// coordinates so fittings stay aligned on the machine facing the other way.
	for part in original {
		if part.geometry == nil {
			continue
		}
		x, y, z := expand_values(part.position)
		if wreck && is_film(part) {
			part.hidden = true
		}
		if part.geometry.shape == .Plane && abs(x) > .6 {
			if y < 1 || wreck {
				part.hidden = true
			} else {
				torn(part, .32, .85, rand, .004)
			}
		}
		if y == .481 {
			enamel = part.finish
		}
		if y > .112 && y < .89 && z > .3 {
			if wreck || (part.geometry.shape == .Plane && y > .665) {
				part.hidden = true
			}
			if !wreck && y == .421 {
				part.angles.x = .89
			}
			if !wreck && abs(y - .619) < .008 {
				part.hidden = true
			}
		}
		if y == 1.794 {
			if wreck {
				part.hidden = true
			} else {
				torn(part, .92, .39, rand, .005)
			}
		}
	}
	stock(g, original, wreck, rand)
	if wreck {
		compressor(g, rand)
		door(g, enamel, rand)
		box(g, IRON, 0, 1.793, .462, 1.165, .101, .012)
		box(g, BLACK, 0, 1.793, .471, .924, .059, .008)
		for i in 0 ..< 22 {
			box(g, RUST, f64(i) * .039 - .417, 1.793, .478, .006, .062, .007, 0, 0, random(rand) - .5)
		}
	} else {
		box(g, DARK, .266, .692, .534, .155, .209, .005)
		for i in 0 ..< 3 {
			wire(g, leads[i], .005, {.437, .626, .501}, {.438, .564, .551}, {.45 - f64(i) * .024, .425, .559}, {.442 - f64(i) * .029, .36 + random(rand) * .12, .512})
		}
		box(g, IRON, -.214, .709, .447, .645, .208, .011)
		for i in 0 ..< 7 {
			box(g, DARK, -.212, .631 + f64(i) * .024, .454, .505, .009, .007)
		}
	}
}

@(private="package")
derelict_bin :: proc(bin: ^Node, rand: ^Random) {
	near := bin.position.z > 0
	lip := group(bin, -.309, .127, .302, -.145 if near else -.074)
	for child in snapshot(bin) {
		if child.geometry == nil {
			continue
		}
		x, y, _ := expand_values(child.position)
		if is_film(child) {
			child.hidden = true
		} else if child.geometry.shape == .Plane {
			torn(child, .78 if near else .24, .12, rand, .009)
		} else if y == .376 || y == .598 {
			child.position -= lip.position
			add(lip, child)
		} else if y == .909 && x > 0 {
			child.hidden = true
		} else if y == .552 {
			child.hidden = true
		} else if y == .58 {
			child.scale.y = .43
			child.position.y = .852
		}
		if y == .651 {
			child.angles.z = .098
		}
		if abs(x) > .324 && y < .69 && near && x < 0 {
			child.hidden = true
		}
	}
	// The cabinet has lost its near skirt. Looking along the platform reveals
	// the rolled flange, an empty liner and cans at the very back of the bin.
	box(bin, DARK, 0, 1.042, 0, .64, .058, .553)
	box(bin, DARK, 0, .533, -.266, .64, 1.005, .028)
	box(bin, DARK, .307, .527, 0, .031, .994, .542)
	box(bin, IRON, -.307, .83, 0, .034, .39, .552)
	box(bin, RUST, -.311, .526, .25, .022, .986, .039)
	box(bin, IRON, -.31, .52, -.239, .026, .958, .068)
	box(bin, DARK, 0, .542, .014, .53, .197, .477)
	rod(bin, BLACK, .141, .908, .284, .141, .908, .289, .084, 24)
	wire(bin, RUST, .012, {.219, .956, .299}, {.125, .999, .319}, {.052, .904, .336}, {.102, .836, .345}, {.181, .842, .358})
	if !near {
		box(bin, IRON, -.307, .361, 0, .032, .557, .547)
	} else {
		side := group(bin, -.318, .077, -.217, -.15)
		broken_piece(side, IRON, {{0, 0}, {.436, 0}, {.436, .067}, {.32, .144}, {.296, .112}, {.166, .23}, {.128, .216}, {.04, .329}, {0, .293}}, 0, .008).angles.y = -math.PI / 2
	}
	for i in 0 ..< 10 {
		x := random(rand) * .335 - .216
		z := random(rand) * .265 - .149
		y := .132 + f64(i / 4) * .071
		shell := group(bin, x, y, z, random(rand) * 2)
		rod(shell, RUST if i % 2 != 0 else IRON, -.052, 0, 0, .047, 0, 0, .034, 10)
		rod(shell, FADED, -.057, 0, 0, -.052, 0, 0, .032, 10)
		rod(shell, BLACK, -.059, .014, 0, -.057, .014, 0, .009, 8)
	}
	lip.angles.z = -.1
	lip.angles.x = .06
}
