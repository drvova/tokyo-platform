#+private file
package model

import "core:math"

missing :: proc(x, z: f64) -> bool {
	for gap in roof_gaps {
		if gap.side * x > 0 && z > gap.from && z < gap.to {
			return true
		}
	}
	return false
}

// Keep the portal frames. Sheets disappear in contiguous bays while the
// surviving edge sheets tear away in strips and the fixtures below them sag.
@(private="package")
damage_roof :: proc(root: ^Node) {
	rng := Random(823)
	IRON :: Paint{0x594433, .81, .41, 0}
	CABLE :: Paint{0x272420, .82, .07, 0}
	RUST :: Paint{0x914626, .8, .32, 0}
	for mesh in snapshot(root) {
		if mesh.geometry == nil {
			continue
		}
		x, y, z := expand_values(mesh.position)
		if y < 3.12 || y > 4.36 || abs(x) > 4.24 {
			continue
		}
		s := mesh.scale
		if y > 4.1 && s.x > 4.19 && s.y < .06 {
			if missing(x, z) || random(&rng) < .19 {
				mesh.hidden = true
			} else if random(&rng) < .31 {
				mesh.angles.x = (random(&rng) - .5) * .36
				mesh.position.y += .045
			}
		}
		side := math.sign(x)
		// The exposed purlin survives even where the gutter tore away.
		broken := abs(x) > 4.1 || abs(abs(x) - 2.24) < .001
		if broken && s.z > 90 && mesh.geometry.shape == .Box {
			mesh.hidden = true
			for k := -49.0; k < 50; k += 2 {
				if missing(x, k) {
					continue
				}
				box(root, mesh.finish, x, y, k, s.x, s.y, 1.998)
			}
		}
		if mesh.geometry == carving(.Gutter) && missing(x, z) {
			mesh.hidden = true
		}
		// Fixture rods, sockets and tubes are individual pieces in the source.
		if abs(x) > 2.77 && abs(x) < 3.15 && y < 3.76 && s.z < 5 && s.y < 3 {
			span := math.floor(z / 4) * 4 + 2
			if missing(x, span) || math.sin(span * 19 + side * 63) > .35 {
				mesh.hidden = true
			}
		}
		if y > 3.94 && s.x > 4 && s.z < .06 && missing(x, z) && random(&rng) < .89 {
			mesh.hidden = true
		}
	}
	for gap in roof_gaps {
		side, from, to := gap.side, gap.from, gap.to
		start := side * 3.27
		span := to - from
		for j in 0 ..< 5 {
			z := from + .15 + random(&rng) * .8
			x := side * (.7 + f64(j) * .72)
			drop := .24 + random(&rng) * .89
			angle := .36 + random(&rng) * .89
			h := drop / math.sin(angle)
			edge := z + h * math.cos(angle)
			box(root, RUST if j == 3 else IRON, x, 4.01 - drop / 2, (z + edge) / 2, .45 + random(&rng) * .23, .031, h, angle, 0, side * .053)
			for i in -2 ..= 2 {
				rod(root, IRON, x + f64(i) * .102, 4.032, z, x + f64(i) * .102, 4.032 - drop, edge, .016, 5)
			}
		}
		// A tilted twin tube hangs by different lengths of conduit.
		mid := from + span * .56
		angle := side * (.16 + random(&rng) * .3)
		fixture := group(root, side * 2.96, 3.03, mid, side * .22)
		fixture.angles.x = angle
		box(fixture, IRON, 0, 0, 0, .19, .085, 2.51)
		rod(fixture, Paint{0xaeab95, .72, .1, 0}, -.055, -.065, -1.206, -.055, -.065, 1.206, .022)
		for s in ([?]f64{-1, 1}) {
			p := world_position(group(fixture, 0, .025, s * 1.12))
			rod(root, CABLE, p.x, p.y, p.z, start, 4.067, p.z + .18, .014)
			box(fixture, RUST, 0, -.051, 1.218 * s, .19, .089, .046)
		}
		for k in 0 ..< 4 {
			length := 1.53 + random(&rng) * (span * .63)
			z := from + .35 + random(&rng) * (span - length - .4)
			x := (4.078 if k < 2 else 1.3) * side
			sag := .46 + random(&rng) * (2.09 if k < 2 else .72)
			points: [8][3]f64
			for &point, i in points {
				t := f64(i) / 7
				point = {
					x + .35 * math.sin(t * 3.1 + f64(k)) * 4 * t * (1 - t),
					(4.06 if k < 2 else 3.31) - sag * t * (1 - t) * 4,
					z + length * t,
				}
			}
			tube(root, CABLE, points[:], 14, .009 + .009 * random(&rng), 5)
		}
	}
}
