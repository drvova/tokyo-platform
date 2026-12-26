#+private file
package model

import "core:math"

// Flexible leaves of pondweed, with their roots tucked below the uneven ballast. The
// texture coordinates are the edge, -1 or 1, and the way along the leaf.
clump :: proc(m: ^Mold, rand: ^Random, x, z, height: f64) {
	GREENS := [6]Color{0x718f24, 0xb7c951, 0x6f9221, 0x99b630, 0x458b34, 0x98bc42}
	color := linear(GREENS[pick(rand, len(GREENS))])
	count := 7 + pick(rand, 7)
	drift := math.sin(z * 1.72) + .52 * math.cos(x * 2.1)
	flow := range(rand, .14, .58)
	width := range(rand, .014, .046)
	for j in 0 ..< count {
		a := f64(j) * 2.4 + z
		dx, dz := math.cos(a), math.sin(a)
		h := height * range(rand, .65, 1.17)
		w := width * range(rand, .57, 1.37)
		radius := range(rand, .006, .053)
		curl := range(rand, .22, .87)
		twist := range(rand, -2.74, 2.74)
		brightness := range(rand, .7, 1.3)
		sections := 6 if h > .27 else 4
		for k in 0 ..= sections {
			t := f64(k) / f64(sections)
			span := radius + curl * h * t * (1 - .48 * t)
			b := a + twist * t
			at := [3]f64{
				x + dx * span + .12 * drift * h * t * t,
				-1.391 + h * t * (1 - .68 * curl * t * t),
				z + dz * span - flow * h * t * t,
			}
			size := w * (.4 + .64 * math.sin(math.PI * t)) * (1 - math.pow(t, 5))
			start := len(m.positions)
			for edge in ([?]f64{-1, 1}) {
				vertex(m, at + {-math.sin(b) * size * edge, 0, math.cos(b) * size * edge})
				append(&m.colors, narrow(color * (brightness * (.18 + 1.21 * t) * (.91 + .16 * edge))))
				append(&m.uvs, [2]f32{f32(edge), f32(t)})
			}
			if k > 0 {
				triangle(m, start - 2, start, start - 1)
				triangle(m, start - 1, start, start + 1)
			}
		}
	}
}

@(private="package")
plant_river_grass :: proc(root: ^Node) {
	rand := new_clone(Random(401238), context.temp_allocator)
	m := new_mold()
	for side in ([?]f64{-1, 1}) {
		for _ in 0 ..< 196 {
			z := range(rand, -57, 57)
			if side < 0 && z < -2.5 {
				continue
			}
			is_outer := random(rand) < .49
			x := range(rand, 6.96, 7.89) if is_outer else range(rand, 4.44, 5.06)
			h := range(rand, .22, .71)
			for _ in 0 ..< 8 {
				u := side * (x + range(rand, -.15, .15))
				v := z + range(rand, -.42, .42)
				clump(&m, rand, u, v, h * range(rand, .56, 1))
			}
		}
		for j in -86 ..< 87 {
			if side < 0 && j < -4 {
				continue
			}
			// The centers of the sleepers lie half a pitch away from each joint.
			if random(rand) < .49 {
				continue
			}
			x := 5.99 + range(rand, -.35, .35)
			z := f64(j) * .625
			h := range(rand, .13, .38)
			for _ in 0 ..< 4 {
				u := side * (x + range(rand, -.105, .105))
				v := z + range(rand, -.087, .087)
				clump(&m, rand, u, v, h * range(rand, .58, 1))
			}
		}
	}
	weed := new_material({roughness = .8, look = .River_Grass, organic = true, two_sided = true, colored_vertices = true})
	put(root, cast_mold(m), weed, 0)
}
