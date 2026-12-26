#+private file
package model

import "core:math"
import "core:slice"

SLATE :: Paint{0x252a29, .57, .22, 0}
GASKET :: Paint{0x161917, .78, .04, 0}
CHIP :: Paint{0xc6b9a1, .58, .19, 0}
BLACK :: Paint{0x1f201e, .89, .09, 0}
RUST :: Paint{0x834125, .87, .24, 0}
IRON :: Paint{0x665345, .69, .49, 0}

dead_screen :: proc(panel: ^Node, front: ^Node, rand: ^Random) {
	// Leave the original dark backing behind the array of dead display modules.
	front.hidden = true
	view := group(panel, 0, 0, front.position.z, front.angles.y)
	for i in 0 ..< 8 {
		x := (f64(i) - 3.5) * .279
		for y in ([?]f64{-.143, .086}) {
			if random(rand) < .17 {
				for s in ([?]f64{-1, 1}) {
					box(view, IRON, x + s * .116, y, .006, .012, .182, .009)
					for j in 0 ..< 3 {
						box(view, RUST, x + s * .071, y - .062 + f64(j) * .053, .004, .017, .028, .008)
					}
				}
				wire(view, BLACK, .006, {x - .087, y + .086, .01}, {x - .08, y - .12, .062}, {x + .068, y - .154, .105}, {x + .09, y + .05, .009})
			} else {
				box(view, GASKET if random(rand) < .31 else SLATE, x, y, .006, .269, .216, .012)
				for j in -3 ..= 3 {
					box(view, BLACK, x, y + f64(j) * .029, .013, .261, .003, .003)
				}
			}
		}
		box(view, IRON, x, .265, .005, .273, .028, .011)
	}
}

fracture :: proc(panel: ^Node, face: ^Node, rand: ^Random, hero: bool) {
	width, height := expand_values(face.geometry.size)
	x := width * .5
	y := height * .5
	decal := group(panel, 0, 0, face.position.z, face.angles.y)
	// Three radiating cracks and chips follow an impact in one lower corner.
	side := 1.0 if face.position.z > 0 else -1
	cx := side * (x - .135)
	cy := -y + .092
	for entry in ([?][2]f64{{side * x, cy - .046}, {cx - side * .2, -y}, {cx - .26 * side, cy + .27}}) {
		tx, ty := expand_values(entry)
		u := cx
		v := cy
		for i in 1 ..= 7 {
			a := cx + (tx - cx) * f64(i) / 7 + (random(rand) - .5) * .017
			b := cy + (ty - cy) * f64(i) / 7 + (random(rand) - .5) * .017
			rod(decal, BLACK, u, v, .003, a, b, .003, .003, 4)
			if i % 3 == 0 {
				rod(decal, IRON, a, b, .003, a - .053 * side, b + .011, .003, .002, 4)
			}
			u = a
			v = b
		}
	}
	for i in 0 ..< 12 {
		w := .008 + .03 * random(rand)
		box(decal, IRON if i % 4 != 0 else CHIP, cx + (random(rand) - .5) * .085, cy + (random(rand) - .5) * .048, .003, w, .009, .008, 0, 0, random(rand) * 2)
	}
	// Most station names are still legible but several other inserts have broken away.
	if !hero && random(rand) < .4 {
		torn(face, 1, .34 + random(rand) * .34, rand, .004)
	}
}

suspended :: proc(sign: ^Node, rand: ^Random, opposite: bool) {
	parts := snapshot(sign)
	face: ^Node
	for part in parts {
		if is_shape(part, .Plane) {
			face = part
			break
		}
	}
	if face == nil {
		return
	}
	w := face.geometry.size.x + .063
	h := face.geometry.size.y + .062
	hero := !opposite && sign.position.z == 5.7
	led := abs(sign.position.x) == 1.66
	span := w * .35
	drop := .18 if hero else .016 + random(rand) * (.101 if opposite else .13)
	body := group(sign, 0, 0, 0)
	ceiling := 0.0
	for m in parts {
		if m.geometry == nil {
			continue
		}
		if m.position.y > h / 2 + .095 {
			if m.geometry.shape == .Box {
				if m.position.x > 0 {
					ceiling = m.position.y
				}
			} else if m.position.x > 0 {
				m.hidden = true
			}
			continue
		}
		add(body, m)
		if m.geometry.shape == .Plane {
			if led {
				dead_screen(body, m, rand)
			} else {
				fracture(body, m, rand, hero)
			}
		}
	}
	// Rotate the cabinet about the one sound collar, leaving both anchor plates
	// and the intact ceiling rod in their original positions.
	body.angles = {.042 if hero else random(rand) * .053, -.48 if hero else (random(rand) - .5) * .183, -drop}
	body.yaws_first = true
	pivot := [3]f64{-span, h / 2 + .036, 0}
	body.position = pivot - placement(body).axes * pivot
	at := placement(body)
	socket := at.axes * [3]f64{span, h / 2 + .051, 0} + at.origin
	stub := ceiling - .195
	rod(sign, RUST, span, ceiling, 0, span + .041, stub, .024, .02)
	rod(sign, IRON, span + .041, stub, .024, span + .051, stub - .073, .036, .012)
	wire(sign, BLACK, .014, {span - .032, ceiling, 0}, {span - .025, stub - .026, .076}, {socket.x + .019, socket.y + .289, socket.z * .91}, socket)
	end := socket + {-.036, -.076, .057}
	wire(sign, RUST, .007, {span, stub, .032}, {span - .12, stub - .24, .099}, {socket.x - .158, socket.y + .191, socket.z + .014}, end)
	box(body, RUST, span, h / 2 + .019, 0, .202, .033, .128, 0, 0, .062)
	if hero {
		wire(sign, BLACK, .005, {span + .048, stub, .029}, {span + .108, stub - .192, .022}, {span + .118, stub - .304, .006}, {span + .067, stub - .354, .02})
		for offset in ([?]f64{-.012, .01}) {
			rod(sign, IRON, span + .067, stub - .354, .02, span + .056 + offset, stub - .398, .04 + .5 * offset, .002)
		}
		// The retaining strip still grips the housing at one end.
		box(body, RUST, span - .023, -h / 2 - .033, .104, .645, .014, .02, 0, 0, -.107)
		for i in 0 ..< 3 {
			p := .531 + .138 * f64(i)
			rod(body, IRON, p, -h / 2 - .012, .08, p, -h / 2 - .033, .109, .009)
		}
	}
}

stopped_clock :: proc(g: ^Node, rand: ^Random) {
	mount: ^Node
	for part in g.children {
		if part.position.y > .36 {
			mount = part
			break
		}
	}
	if mount == nil || is_group(mount) {
		return
	}
	clock := group(g, 0, 0, 0)
	for m in snapshot(g) {
		if m == clock || m == mount {
			continue
		}
		add(clock, m)
		if m.geometry == nil {
			for hand in m.children {
				if hand.position.z != .008 {
					continue
				}
				if hand.scale.x < .005 {
					hand.hidden = true
				} else {
					// A loose hand resting against the bottom of the dial.
					angle := .11 if random(rand) < .5 else -.19
					length := hand.scale.y
					hand.position = {math.sin(angle) * length / 2, -math.cos(angle) * length / 2, .009}
					hand.aim = 0
					hand.angles = {0, 0, angle}
				}
			}
			view := group(m, 0, 0, .012)
			wire(view, BLACK, .003, {.007, .256, 0}, {.046, .199, .001}, {.051, .132, 0}, {.092, .103, 0}, {.083, .079, 0})
		}
	}
	clock.angles.z = .135 + random(rand) * .22
	clock.position.x = .25 * math.sin(clock.angles.z)
	clock.position.y = .25 * (1 - math.cos(clock.angles.z))
}

seating :: proc(g: ^Node, rand: ^Random) {
	for row in g.children {
		if row.geometry != nil {
			continue
		}
		pieces := make([dynamic]^Node, context.temp_allocator)
		for part in row.children {
			if !is_group(part) {
				append(&pieces, part)
			}
		}
		for seat in pieces {
			if !is_shape(seat, .Other) || seat.position.y != 0 {
				continue
			}
			x := seat.position.x
			bolts := make([dynamic]^Node, context.temp_allocator)
			for part in pieces {
				if part.position.y == .68 && abs(part.position.x - x) < .16 {
					append(&bolts, part)
				}
			}
			damage := random(rand)
			if damage < .34 {
				seat.hidden = true
				for bolt in bolts {
					bolt.hidden = true
				}
				// Twisted punched lugs and the pair of bolts previously below the seat.
				for s in ([?]f64{-1, 1}) {
					box(row, IRON, x + s * .133, .412, .243, .031, .017, .196, random(rand) * .33, 0, 0)
					rod(row, RUST, x + s * .079, .404, .22, x + s * .079, .441, .22, .012, 6)
				}
				if random(rand) < .52 {
					scrap := clone(seat)
					scrap.hidden = false
					scrap.angles = {.031, random(rand) * .5, 0}
					scrap.scale = {.79, .11, .56}
					scrap.position = {x, -.018, .086}
					add(row, scrap)
				}
			} else if damage < .81 {
				// The thin back has broken across the waist of the moulded seat.
				// Compress its upper lip onto an irregular split without touching any
				// geometry reused by the present-day bench.
				shell := new_clone(seat.geometry^)
				shell.positions = slice.clone(shell.positions)
				phase := random(rand) * 7
				for &p in shell.positions {
					u, v, w := f64(p.x), f64(p.y), f64(p.z)
					split := .508 + .037 * math.sin(51 * u + phase) + u * .181
					if v > split {
						p = narrow({u, split + .067 * (v - split), .084 + .024 * math.cos(15 * u + phase) + .08 * w})
					}
				}
				shell.normals = average_normals(shell.positions, shell.indices)
				seat.geometry = shell
				for bolt in bolts {
					bolt.hidden = true
				}
				seat.angles.y = (random(rand) - .5) * .193
			}
		}
		for piece in pieces {
			if piece.position.y == .618 && random(rand) < .55 {
				piece.hidden = true
				px := piece.position.x
				for arm in pieces {
					if arm.position.x != px || arm.position.y < .49 || arm.position.y > .56 {
						continue
					}
					arm.finish = RUST
					if random(rand) < .4 {
						arm.hidden = true
					}
				}
			}
		}
	}
}

adverts :: proc(g: ^Node, rand: ^Random, opposite: bool) {
	frame := group(g, 0, .684, 0)
	empty := random(rand) < (.43 if opposite else .18)
	for item in snapshot(g) {
		if item == frame {
			continue
		}
		if item.geometry != nil && (abs(item.position.x) > .915 || item.position.y < .64) {
			continue
		}
		item.position.y -= .684
		add(frame, item)
		if empty {
			item.hidden = true
			continue
		}
		if item.geometry != nil {
			continue
		}
		for part in snapshot(item) {
			if part.geometry == nil {
				continue
			}
			if part.geometry.shape == .Plane {
				extension := .32 if random(rand) < .21 else .035
				torn(part, .018 + random(rand) * extension, .037 + random(rand) * extension, rand, .033)
				cx := part.position.x
				for i in 0 ..< 6 {
					// Hardened adhesive survives under the torn vinyl.
					w := .01 + random(rand) * .047
					box(item, RUST if i % 2 != 0 else IRON, cx + (random(rand) - .5) * .73, .43 - random(rand) * .923, .023, w, .1 * random(rand) + .017, .003, 0, 0, random(rand) * .21)
				}
			} else if part.position.z == .012 {
				part.finish = IRON if random(rand) < .5 else Paint{0x89826b, .82, .21, 0}
			}
		}
	}
	if empty {
		box(g, IRON, 0, .717, 0, 1.893, .053, .094)
		x := -.923 if random(rand) < .5 else .923
		box(g, RUST, x * .51, 1.927, 0, .995, .054, .101, 0, 0, .458 * math.sign(x))
		wire(g, IRON, .009, {x, 1.91, .036}, {x * .88, 1.55, .063}, {x * .77, .991, .013}, {x * .87, .741, .02})
	} else {
		frame.angles = {(random(rand) - .5) * .172, 0, -.014 - random(rand) * .079}
		frame.position.y -= .014
	}
}

umbrella :: proc(g: ^Node, rand: ^Random) {
	// The cloth disappeared long ago. Ribs and the corroded stick lie beneath
	// the nearest post, inside the footprint of the existing obstacle.
	clear(&g.children)
	g.position = {.405 if g.position.z > 0 else -.184, .017, 7.5 if g.position.z > 0 else -2.337}
	g.angles = {0, .094 if g.position.z > 0 else math.PI * .5, 0}
	rod(g, IRON, 0, 0, 0, 0, 0, .771, .007)
	for i in 0 ..< 6 {
		x := (random(rand) - .5) * .224
		wire(g, RUST if i % 2 != 0 else IRON, .003, {0, 0, .081}, {x * .34, random(rand) * .039, .316}, {x * .84, random(rand) * .011, .52}, {x, 0, .624 + random(rand) * .076})
	}
	wire(g, RUST, .012, {0, 0, .745}, {0, .002, .819}, {.036, 0, .849}, {.067, 0, .83}, {.071, 0, .795})
}

island :: proc(g: ^Node, opposite: bool) {
	rand := Random(5793 if opposite else 5109)
	for part in snapshot(g) {
		x, y, z := expand_values(part.position)
		if part.geometry == nil {
			if y > 2.3 {
				if y == 2.78 {
					stopped_clock(part, &rand)
				} else {
					suspended(part, &rand, opposite)
				}
			} else if abs(x) == .28 {
				derelict_vendor(part, &rand)
			} else if abs(x) == .258 {
				derelict_bin(part, &rand)
			} else if y == .016 {
				umbrella(part, &rand)
			} else if x == 0 && y == 0 && part.angles.y == math.PI / 2 {
				has_prints := false
				for child in part.children {
					has_prints ||= is_group(child) && child.position.y == 1.436
				}
				if has_prints {
					adverts(part, &rand, opposite)
				} else {
					seating(part, &rand)
				}
			}
		} else if !opposite && part.geometry != nil {
			if z == -3.97 || y == .029 {
				part.hidden = true
			}
			if z == 5.166 {
				torn(part, .083, .51, &rand, .012)
			}
		}
	}
}

@(private="package")
after_station :: proc(root, equipment: ^Node) {
	island(equipment, false)
	for part in root.children {
		if part.geometry == nil && part.position.x == -12.075 {
			island(part, true)
		}
		if part.geometry == nil {
			continue
		}
		// Both pieces of each platform ticket are gone.
		if part.position.y == .002 && part.scale.x == .086 && part.scale.z == .001 {
			part.hidden = true
		}
		if part.position.y == .003 && part.scale.x == .0016 {
			part.hidden = true
		}
	}
}
