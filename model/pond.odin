#+private file
package model

import "core:math"
import "core:math/linalg"

Leaf :: struct {
	at: [2]f64,
	r:  f64,
}

Pond :: struct {
	mold:   Mold, // The second texture coordinate is how much the wind moves a vertex, the first its thickness.
	rand:   Random,
	leaves: map[int][dynamic]Leaf, // By half meters along the track.
}

petal :: proc(p: ^Pond, at: [3]f64, color: Color, shade := 1.0, sway := 0.0, thickness := .95) -> int {
	vertex(&p.mold, at)
	append(&p.mold.colors, narrow(linear(color) * shade))
	append(&p.mold.uvs, [2]f32{f32(thickness), f32(sway)})
	return len(p.mold.positions) - 1
}

// A floating leaf with a notch and a raised edge, so that it shows at grazing angles and
// in the mirrored view. Returns how large it is after its neighbors, zero for none.
pad :: proc(p: ^Pond, x, z, radius: f64) -> f64 {
	rand := &p.rand
	r := radius
	// Keep the cut portions of adjacent leaves from slicing through one another.
	strip := int(math.floor(z * 2))
	for i in strip - 1 ..= strip + 1 {
		for other in p.leaves[i] {
			r = min(r, (linalg.distance(other.at, [2]f64{x, z}) - other.r) * .97)
		}
	}
	if r < .033 {
		return 0
	}
	if strip not_in p.leaves {
		p.leaves[strip] = nil
	}
	append(&p.leaves[strip], Leaf{{x, z}, r})

	GREENS := [6]Color{0x609028, 0x79aa36, 0x387f36, 0x669232, 0x347b39, 0x9fac2c}
	origin := 6.28 * random(rand)
	y := TRACK_WATER + range(rand, .004, .014)
	green := GREENS[pick(rand, len(GREENS))]
	core := petal(p, {x, y, z}, 0xadc454, .86, 0, 1.65)
	n := 42 if r > .074 else 15
	split := range(rand, .015, .07)
	oval := range(rand, .81, .99)
	for i in 0 ..= n {
		a := origin + (split + f64(i) / f64(n) * (2 - 2 * split)) * math.PI
		is_torn := random(rand) < .026
		w := r * (.85 if is_torn else range(rand, .966, 1.022))
		edge := y + r * (.047 + .025 * math.sin(5 * a) + .047 * math.cos(3 * a))
		u, v := math.cos(a) * w, math.sin(a) * w * oval
		is_rib := i % 3 == 0
		j := petal(p, {x + .62 * u, y + r * (-.021 if is_rib else .004), z + .62 * v}, green, 1.06 if is_rib else .64)
		petal(p, {x + u, edge, z + v}, 0x986b23 if is_torn else green, range(rand, .83, 1.4), 0, .56)
		if i > 0 {
			triangle(&p.mold, core, j, j - 2)
			triangle(&p.mold, j - 2, j, j - 1)
			triangle(&p.mold, j - 1, j, j + 1)
		}
	}
	return r
}

// Broad cupped petals. The same profile makes the smaller buttercups on the bank, with a
// shorter, flatter inner rim.
bloom :: proc(p: ^Pond, x, y, z, r: f64, is_lily: bool, petals: int) {
	is_white := random(&p.rand) > .47
	tint: Color = 0xfffdf4 if is_white else 0xffbc16
	if is_lily {
		tint = 0xfffbec if is_white else 0xff9abf
	}
	wave := 0.0 if is_lily else .26
	for i in 0 ..< petals {
		a, inner := f64(i) * 2.4, f64(i) / f64(petals)
		dx, dz := math.cos(a) * r, math.sin(a) * r
		w := .21 if is_lily else .41
		b := 1 - .49 * inner if is_lily else 1
		height := r * (.32 + .67 * inner if is_lily else .32 + .14 * math.cos(a))
		c := petal(p, {x, y, z}, 0xffb910, .82, wave)
		for s in ([?]f64{-1, 1}) {
			petal(p, {x + dx * b * .53 + dz * w * s, y + height * .36, z + dz * b * .53 - dx * w * s}, tint, .85, wave)
		}
		petal(p, {x + dx * b * .67, y + height * .26, z + dz * b * .67}, tint, .62, wave)
		petal(p, {x + dx * b, y + height, z + dz * b}, tint, 1.48, wave, .36)
		triangle(&p.mold, c, c + 1, c + 3)
		triangle(&p.mold, c, c + 3, c + 2)
		triangle(&p.mold, c + 1, c + 4, c + 3)
		triangle(&p.mold, c + 3, c + 4, c + 2)
	}
	center := petal(p, {x, y + r * (.66 if is_lily else .29), z}, 0xffdf21, 1.46, wave)
	for i in 0 ..= 7 {
		a := f64(i) * 2 * math.PI / 7
		j := petal(p, {x + .31 * r * math.cos(a), y + .13 * r, z + .31 * r * math.sin(a)}, 0xf19709, .95, wave)
		if i > 0 {
			triangle(&p.mold, center, j, j - 1)
		}
	}
}

colony :: proc(p: ^Pond, x, z: f64, count: int, is_wide: bool) {
	rand := &p.rand
	first := pad(p, x, z, .101)
	if first > .065 {
		bloom(p, x, TRACK_WATER + .019, z, first * range(rand, .67, 1.02), true, 19)
	}
	phase := random(rand) * 6.28
	for k in 1 ..= count {
		t := math.sqrt(f64(k))
		a := phase + f64(k) * 2.399 + range(rand, -.3, .3)
		u := x + .153 * math.cos(a) * t * (1 if is_wide else .61)
		v := z + .219 * math.sin(a) * t
		r := range(rand, .052, .159) * (1 - f64(k) / f64(count) * .57)
		if abs(u) > 8.16 || abs(u) < 4.29 + r {
			continue
		}
		size := pad(p, u, v, r)
		if size > .052 && k > 4 && random(rand) > .927 {
			bloom(p, u, TRACK_WATER + .016, v, size * .65, true, 14)
		}
	}
}

// Water lilies on the tracks, and small summer flowers along the wet limit of the grass.
@(private="package")
plant_pond :: proc(root: ^Node) {
	pond := Pond{mold = new_mold(), rand = 91147}
	p := &pond
	rand := &p.rand
	for side in ([?]f64{-1, 1}) {
		for z := -53.0; z < 53; z += range(rand, 1.8, 4.5) {
			if side < 0 && z < -1.5 {
				continue
			}
			colony(p, side * range(rand, 7.08, 7.74), z, 21, true)
			if random(rand) < .53 {
				colony(p, side * range(rand, 4.49, 4.95), z + 1.36, 13, false)
			}
		}
	}
	for at in ([?][2]f64{{-5.16, .2}, {-6.96, 1.06}, {4.75, 6.85}, {6.94, 3.33}, {7.27, 9.75}}) {
		colony(p, at.x, at.y, 18, false)
	}
	for _ in 0 ..< 1430 {
		x := range(rand, -4.17, 4.17)
		z := range(rand, -53, 53)
		margin := puddle_margin(x, z)
		if margin > .014 || margin < -.41 {
			continue
		}
		scale := range(rand, .47, 1.32)
		for _ in 0 ..< 7 {
			u := x + range(rand, -.16, .16)
			v := z + range(rand, -.23, .23)
			h := range(rand, .084, .267) * scale
			w := u + range(rand, -.045, .045)
			stem := petal(p, {u, 0, v}, 0x377721)
			petal(p, {u + .006, 0, v + .003}, 0x599110)
			petal(p, {w, h, v}, 0x89bb21, .8, .26)
			petal(p, {w + .0025, h, v + .002}, 0x659726, .8, .26)
			triangle(&p.mold, stem, stem + 1, stem + 2)
			triangle(&p.mold, stem + 1, stem + 2, stem + 3)
			bloom(p, w, h, v, range(rand, .011, .029) * scale, false, 6)
		}
	}
	plants := new_material({
		roughness        = .56,
		look             = .Pond,
		organic          = true,
		sways            = true,
		two_sided        = true,
		colored_vertices = true,
	})
	put(root, cast_mold(p.mold), plants, 0)
}
