#+private file
package model

import "core:math"
import "core:slice"

CABLE :: Paint{0x352820, .84, .21, 0}
OXIDE :: Paint{0x884926, .84, .21, 0}
DEAD :: Paint{0x263031, .63, .36, 0}

// The unbatched gate modules have a local +Z axis facing the platform.
// Pivot a whole subassembly so its screws, printed faces and seals stay put.
gates :: proc(g: ^Node, dice: ^Random) {
	beside_car := g.position.x < 0 && g.position.z <= 0
	end := abs(g.position.z) >= 50
	failure := random(dice)
	collapse := !end && failure < .22
	lean := (.24 if beside_car else 1.14 + random(dice) * .38) if collapse else math.pow(random(dice), 2) * .14
	original := snapshot(g)
	for d in ([?]f64{-1, 1}) {
		free := random(dice)
		missing := free < .61 if collapse else free < .27
		leaf := group(g, d * 1.087, .124, 0)
		post := group(g, d * 1.385, .041, 0)
		loose := !collapse && free < .64
		stripped := missing && random(dice) < .36
		shattered := missing || loose || random(dice) < .74
		for o in original {
			x := d * o.position.x
			if o.parent != g || x <= 0 || x > 1.69 || is_group(o) {
				continue
			}
			door := x < 1.091
			if glow_of(o.finish) > 0 {
				o.finish = DEAD
			}
			if door && shattered && (is_glass(o.finish) || o.geometry.shape == .Plane) {
				o.hidden = true
			}
			if !door && stripped && o.position.y > .092 {
				o.hidden = true
			}
			sub := leaf if door else post
			o.position -= sub.position
			add(sub, o)
		}
		post.angles.x = -lean
		// Support a toppled cabinet on its outer bottom edge.
		rise := .142 * math.sin(lean)
		post.position.y += rise
		leaf.hidden = missing
		if missing {
			box(g, OXIDE, d * 1.062, .159, 0, .155, .087, .063)
			for _ in 0 ..< 3 {
				x := d * (1.09 - .63 * random(dice))
				rod(g, OXIDE, d * 1.1, .171, 0, x, .046 + .173 * random(dice), -.157 * random(dice), .013, 5)
			}
		} else {
			fall := random(dice) * (.22 if beside_car else 1.32) if loose else 0
			leaf.position.y += rise - .083 * (1 - math.cos(lean))
			leaf.position.z -= math.sin(lean) * .083
			leaf.angles = {-lean - fall, -d * (.12 * random(dice) if loose else 0), d * (.007 + (.093 if loose else .008) * random(dice))}
			leaf.yaws_first = true
		}
		if stripped {
			for _ in 0 ..< 5 {
				x := d * (1.158 + random(dice) * .45)
				rod(g, OXIDE, x, .066, .054, x + .081 * random(dice), .14 + .25 * random(dice), -.095, .017, 6)
			}
		} else if missing || loose {
			a := [3]f64{d * 1.12, .041 + rise + .478 * math.cos(lean), -.478 * math.sin(lean)}
			b := [3]f64{d * (1.1 - .23 * random(dice)), .16, -.113}
			c := [3]f64{d * (1 - .74 * random(dice)), .035, -.23}
			rod(g, CABLE, a.x, a.y, a.z, b.x, b.y, b.z, .012)
			rod(g, CABLE, b.x, b.y, b.z, c.x, c.y, c.z, .012)
		}
	}

	if end {
		return
	}
	truss := group(g, 2.5, .085, 0)
	for o in original {
		if o.position.x <= 1.69 || o.parent != g {
			continue
		}
		o.position -= truss.position
		add(truss, o)
		if o.scale.y == .69 && o.scale.x < .05 && random(dice) < .32 {
			o.hidden = random(dice) <= .52
			o.angles.z = (random(dice) - .5) * .58
		}
	}
	truss.angles.x = -min(1.5, lean + math.pow(random(dice), 3) * (.094 if beside_car else .56))
	if collapse {
		truss.position.y += .06
	}
	if failure > .91 {
		truss.hidden = true
	}
}

// The wires over one track from the portal at `start` to the next, 30 m on.
Span :: struct {
	side, start: f64,
}

is_above_wreck :: proc(at: Span) -> bool {
	return at.side < 0 && at.start < 0
}

// Replace selected spans, leaving the attachment points at each portal intact.
// On the occupied side, the messenger dips only as far as the wreck's roof.
dropped_span :: proc(root: ^Node, at: Span) {
	wreck_below := is_above_wreck(at)
	point :: proc(at: Span, t: f64, upper: bool) -> [3]f64 {
		wreck_below := is_above_wreck(at)
		offset := .152 if math.mod(at.start, 60) != 0 else -.152
		bow := 4 * t * (1 - t)
		drift := math.sin(at.start * .41 + at.side) * .51
		y := 5.04 - (1.42 if wreck_below else 2.24) * bow if upper else 4 - (1.21 if wreck_below else 2.06) * bow
		return {5.99 * at.side + offset * (1 - 2 * t) + drift * bow, y, at.start + t * 30}
	}
	wire :: proc(root: ^Node, a: [3]f64, b: [3]f64, r: f64) {
		rod(root, CABLE, a.x, a.y, a.z, b.x, b.y, b.z, r, 6)
	}
	for i in 0 ..< 24 {
		t := f64(i) / 24
		u := t + 1.0 / 24
		wire(root, point(at, t, true), point(at, u, true), .022)
		if i % 4 == 0 && i > 0 {
			bottom := point(at, t, false)
			if i == 12 && !wreck_below {
				bottom.y += .46
			}
			wire(root, point(at, t, true), bottom, .011)
			box(root, OXIDE, bottom.x, bottom.y, bottom.z, .055, .066, .095)
		}
		if wreck_below || i < 8 || i >= 16 {
			wire(root, point(at, t, false), point(at, u, false), .017)
		}
	}
	if wreck_below {
		return
	}
	// Free ends twist as they drop. A second, thinner strand has unwound.
	for direction in ([?]f64{-1, 1}) {
		joint := point(at, .5 - direction / 6, false)
		for strand in 0 ..< 2 {
			prev := joint
			h := 3.26 if direction == 1 else 2.29
			for i in 1 ..= 14 {
				t := f64(i) / 14
				next := [3]f64{joint.x + math.sin(t * (8 if strand != 0 else 4)) * t * .214, joint.y - h * math.pow(t, 1.49) + f64(strand) * t * .39, joint.z + direction * (1 - math.exp(-4 * t)) * (1.42 - f64(strand) * .31)}
				wire(root, prev, next, .009 if strand != 0 else .017)
				prev = next
			}
		}
	}
}

@(private="package")
after_rails :: proc(root: ^Node) {
	dice := Random(49166)
	removed := make([dynamic]Span, context.temp_allocator)
	for o in snapshot(root) {
		x, y, z := expand_values(o.position)
		if o.geometry == nil && abs(x) == 3.9 && y == 0 && math.mod(z, 5) == 0 && abs(o.angles.y) == math.PI / 2 {
			gates(o, &dice)
			// Entire runs have washed away. Bolt plates still mark the edge
			// of the island, leaving a long view down the submerged rails.
			washed_out := []f64{-40, -35, -20, 0, 5, 10, 25, 30, 35} if x > 0 else {-35, -15, 0, 5, 10, 25, 30, 45}
			if slice.contains(washed_out, z) {
				o.hidden = true
				for d in ([?]f64{-1, 1}) {
					box(root, OXIDE, x, .027, z + d * 1.39, .224, .053, .281)
					rod(root, DEAD, x, .05, z + d * 1.39, x, .102, z + d * 1.39, .021)
				}
			}
		}
		if !is_shape(o, .Cylinder) {
			continue
		}
		// The contact, messenger, and dropper wires are the three thin conductors
		// in this vertical strip. Exclude the mast fittings and urban power lines.
		if abs(abs(x) - 5.99) > .16 || y < 4 || y > 5.04 {
			continue
		}
		if o.scale.x != .008 && o.scale.x != .012 && o.scale.x != .018 {
			continue
		}
		at := Span{math.sign(x), 30 * math.floor(z / 30)}
		if at.start < -60 || at.start > 30 || (at.side < 0 && at.start == 30) {
			continue
		}
		o.hidden = true
		if !slice.contains(removed[:], at) {
			append(&removed, at)
		}
	}
	for at in removed {
		dropped_span(root, at)
	}
	build_wreck(root)
}
