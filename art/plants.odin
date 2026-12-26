package art

import "core:math"

// A leaf vein or stem.
@(private="file")
vein :: proc(c: Canvas, x0, y0, x1, y1, width: f64, color: Color) {
	line_width(c, width)
	stroke_color(c, color)
	begin_path(c)
	move_to(c, x0, y0)
	curve_to(c, .62 * x0 + .38 * x1, .38 * y0 + .62 * y1, x1, y1)
	stroke(c)
}

@(private="file")
broad_leaf :: proc(c: Canvas, rand: ^Random, is_ivy: bool) {
	SIDES :: [2]f64{-1, 1}
	fill_color(c, 0xebedc8ff)
	begin_path(c)
	for s in SIDES {
		move_to(c, 256, 457)
		if is_ivy {
			bezier_to(c, 256 + s * 57, 493, 256 + s * 137, 439, 256 + s * 232, 430)
			curve_to(c, 256 + s * 205, 356, 256 + s * 155, 289)
			curve_to(c, 256 + s * 150, 254, 256 + s * 221, 241)
			curve_to(c, 256 + s * 150, 193, 256 + s * 95, 191)
			curve_to(c, 256 + s * 53, 180, 256, 9)
		} else {
			bezier_to(c, 256 + s * 295, 392, 256 + s * 241, 176, 256, 9)
		}
		close_path(c)
	}
	fill(c)
	save(c)
	clip(c)
	for s in ([2]f64{1, -1}) {
		fill_linear(c, 256, 0, 256 + s * 226, 0, {
			{0, 0x232d2188},
			{.31, 0x66755561 if s == 1 else 0x52603c27},
			{1, 0x78835112},
		})
		fill_rect(c, 256, 0, s * 247, 512)
		for j in 0 ..< 19 {
			y := f64(454 - j * 22)
			x := 256 + s * (50 + math.sin(f64(j) * .19) * 192)
			vein(c, 256, y, x, y - 114, 1.77, 0xf6edbb6e)
			for k in 1 ..< 7 {
				at_x, at_y := 256 + (x - 256) * f64(k) / 7, y - 114 * f64(k) / 7
				vein(c, at_x, at_y, at_x + s * 41, at_y - 14, .88, 0xf4e9a957)
			}
		}
		if is_ivy {
			for tip in ([?][2]f64{{219, 429}, {218, 239}, {145, 282}}) {
				vein(c, 256, 453, 256 + s * tip.x, tip.y, 5, 0xfafadfbb)
			}
		}
	}
	for _ in 0 ..< 22000 {
		color: Color = 0x1d311025 if random(rand) < .56 else 0xfdfcb930
		x, y := random(rand) * 512, random(rand) * 512
		rect(c, color, x, y, 1 + math.pow(random(rand), 5) * 8, 2 + math.pow(random(rand), 5) * 6)
	}
	restore(c)
	vein(c, 256, 510, 256, 20, 5, 0xfffeccff)
	vein(c, 259, 450, 259, 21, 2, 0x4a582964)
}

// Four species at the same texel density. Veins and variations are baked
// once; the actual leaves are bent along the midrib in model/overgrowth.odin.
@(private)
foliage :: proc(c: Canvas, _: ^Random) {
	seed := Random(2618)
	rand := &seed
	broad_leaf(c, rand, true)
	save(c)
	translate(c, 512, 0)
	broad_leaf(c, rand, false)
	restore(c)

	save(c)
	translate(c, 0, 512)
	// Fern frond with alternating tapering pinnae.
	for i in 0 ..< 27 {
		j := f64(i)
		y := 443 - j * 15.6
		width := (.46 + .54 * math.sin((j + 1) / 28 * math.PI)) * (1 - j / 33) * 234
		for s in ([2]f64{-1, 1}) {
			save(c)
			translate(c, 256, y + random(rand) * 6)
			scale(c, s, 1)
			rotate(c, -.32 - j * .02)
			span := width * (.84 + random(rand) * .22)
			for k in 0 ..< 19 {
				x := span * f64(k) / 20
				size := (1 - f64(k) / 23) * (.7 + random(rand) * .5)
				vein(c, x, 0, x + span * .09, -13 * size, 7 * size, 0xc9d5a3ff)
				vein(c, x, 0, x + span * .09, 12 * size, 6 * size, 0xacb483ff)
			}
			vein(c, 0, 0, span, 0, 2, 0xe6e8aeff)
			restore(c)
		}
	}
	vein(c, 256, 510, 256, 8, 5, 0xb4ab6dff)
	restore(c)

	// Grass.
	translate(c, 512, 512)
	for _ in 0 ..< 66 {
		x, tip := 130 + random(rand) * 252, 17 + math.pow(random(rand), 1.23) * 300
		lean := (x - 256) * .64 + random(rand) * 154 - 77
		width := 2 + random(rand) * 6
		fill_linear(c, 0, tip, 0, 510, {
			{0, 0xfffac0ff if random(rand) < .22 else 0xe8f2cfff},
			{.51, 0xbec691ff},
			{1, 0x393924ff},
		})
		begin_path(c)
		move_to(c, x, 510)
		curve_to(c, x + lean * .18, tip + 44, x + lean, tip)
		curve_to(c, x + lean * .18 + width, tip + 48, x + width, 510)
		fill(c)
	}
}

@(private)
bark :: proc(c: Canvas, _: ^Random) {
	seed := Random(4432)
	rand := &seed
	rect(c, 0x534538ff, 0, 0, 512, 512)
	// Two scales of elongated fissures. Periodic drift avoids a ring at the seam.
	for _ in 0 ..< 440 {
		x := random(rand) * 512
		shift := random(rand) * math.TAU
		width := 1 + 22 * math.pow(random(rand), 3)
		length := 12 + random(rand) * 145
		y := random(rand) * 512
		tone: Color = 0x231d13ff if random(rand) < .48 else 0x9e9071ff
		opacity(c, .14 + random(rand) * .39)
		for j := 0.0; j < length; j += 2 {
			at_y := math.mod(y + j, 512)
			at_x := x + math.sin(at_y * math.TAU / 128 + shift) * 4 + 7 * math.sin(at_y * math.TAU / 512)
			half := width * math.sin(j * math.PI / length) * .5 + random(rand) * 2
			rect(c, tone, at_x - half, at_y, 2 * half, 3)
			rect(c, 0x271e13ff, at_x - half, at_y, 1.1, 2.2)
		}
	}
	// Lichen.
	for _ in 0 ..< 570 {
		x, y := random(rand) * 512, random(rand) * 512
		opacity(c, random(rand) * .43 + .1)
		fill_color(c, 0x838554ff if random(rand) < .66 else 0xbbbd9bff)
		for _ in 0 ..< 16 {
			fill_rect(c, x + random(rand) * 10, y + random(rand) * 13, 1 + random(rand) * 3, 2)
		}
	}
}

@(private="file")
Spray :: struct {
	canvas: Canvas,
	rand:   ^Random,
	hue:    f64,
}

@(private="file")
spray_leaf :: proc(s: Spray, x, y, angle, height: f64) {
	c, rand := s.canvas, s.rand
	width := height * (.135 + .24 * random(rand))
	tilt := random(rand) * .67 - .33
	lightness := 22 + 21 * random(rand) + 7 * (1 - y / 768)
	hue := s.hue + random(rand) * 19 - 8
	save(c)
	translate(c, x, y)
	rotate(c, angle)
	stroke_color(c, 0x524a21ff)
	line_width(c, 1.5)
	begin_path(c)
	move_to(c, 0, 0)
	line_to(c, width * tilt, -.24 * height)
	stroke(c)
	translate(c, width * tilt, -.21 * height)
	for side in ([2]f64{-1, 1}) {
		fill_color(c, hsl(hue + side * 3, 42 + random(rand) * 23, lightness + side * 4))
		begin_path(c)
		move_to(c, -side * .65, 0)
		bezier_to(c, side * width, -.13 * height, side * width + tilt * width, -.55 * height, tilt * width, -height)
		curve_to(c, width * tilt * .18 - side, -.6 * height, -side * .65, 0)
		fill(c)
	}
	restore(c)
}

@(private="file")
twig :: proc(s: Spray, x, y, angle, length: f64, rank: int) {
	c, rand := s.canvas, s.rand
	stroke_color(c, 0x443620ff if rank > 1 else 0x66552bff)
	line_width(c, 1.2 + f64(rank * rank) * .64)
	dx, dy := math.sin(angle) * length, -math.cos(angle) * length
	bent := (random(rand) - .5) * .17
	begin_path(c)
	move_to(c, x, y)
	curve_to(c, x + .5 * dx + bent * dy, y + .5 * dy - bent * dx, x + dx, y + dy)
	stroke(c)
	if rank == 0 {
		for i in 0 ..< 7 {
			t := .14 + .134 * f64(i)
			bend := 2 * (1 - t) * t * bent
			at_x, at_y := x + dx * t + bend * dy, y + dy * t - bend * dx
			side: f64 = 1 if i % 2 == 0 else -1
			spread := side * (.48 + random(rand) * .98)
			spray_leaf(s, at_x, at_y, angle + spread, 19 + random(rand) * 23)
		}
		spray_leaf(s, x + dx, y + dy, angle, 25 + random(rand) * 23)
		return
	}
	count := 5 if rank == 1 else 3
	for i in 0 ..< count {
		t := (f64(i) + 1.7) / (f64(count) + .7)
		spread: f64
		if i == count - 1 {
			spread = random(rand) * .47 - .235
		} else {
			side: f64 = 1 if i % 2 == 0 else -1
			spread = side * (.46 + random(rand) * .68)
		}
		bend := 2 * (1 - t) * t * bent
		at_x, at_y := x + dx * t + bend * dy, y + dy * t - bend * dx
		twig(s, at_x, at_y, angle * .87 + spread, length * (.55 + random(rand) * .21), rank - 1)
	}
}

// Sprays with visible petioles, bifurcating twigs and two-tone blades. The origin of
// each is on the lower edge, where the 3D twig terminates.
@(private)
leaf_sprays :: proc(c: Canvas, _: ^Random) {
	rand := Random(21621)
	for hue, i in ([4]f64{85, 77, 97, 81}) {
		save(c)
		translate(c, f64(i % 2 * 768), f64(i / 2 * 768))
		clip_rect(c, 5, 5, 758, 758)
		round_caps(c)
		spray := Spray{c, &rand, hue}
		for side in ([3]f64{-1, 1, 0}) {
			angle := side * (.61 + random(&rand) * .26) + (f64(i) - 1.5) * .084
			twig(spray, 384, 760, angle, 239 if side == 0 else 192, 3)
		}
		restore(c)
	}
}

// Branchlets drawn at several depths in each crown. Each twig forks into
// smaller clusters so the outlines remain irregular against a bright sky.
@(private)
tree_crown :: proc(c: Canvas, rand: ^Random) {
	fork :: proc(c: Canvas, rand: ^Random, x, y, length, angle: f64, level: int) {
		COLORS := [6]Color{0x72833aff, 0x51672dff, 0x44572aff, 0x687e38ff, 0x8e9241ff, 0x39472bff}
		end_x, end_y := x + math.sin(angle) * length, y - math.cos(angle) * length
		begin_path(c)
		stroke_color(c, 0x423927ff)
		line_width(c, f64(level) * 1.3)
		move_to(c, x, y)
		line_to(c, end_x, end_y)
		stroke(c)
		if level > 1 {
			for side in ([3]f64{-1, 0, 1}) {
				fork(c, rand, end_x, end_y, length * .64, angle + (side + random(rand) - .5) * .7, level - 1)
			}
			return
		}
		for _ in 0 ..< 83 {
			radius := math.sqrt(random(rand)) * 62
			sin, cos := math.sincos(random(rand) * math.TAU)
			fill_color(c, COLORS[int(random(rand) * len(COLORS))])
			width, height := 1 + random(rand) * 4, 4 + random(rand) * 8
			begin_path(c)
			ellipse(c, end_x + radius * sin, end_y + radius * cos, width, height, random(rand) * math.PI)
			fill(c)
		}
	}
	for side in ([3]f64{-1, 0, 1}) {
		fork(c, rand, 256, 443, 118, side * .55, 4)
	}
}

// Hue in degrees, the others from 0 to 100.
@(private="file", require_results)
hsl :: proc(hue, saturation, lightness: f64) -> Color {
	channel :: proc(offset, hue, saturation, lightness: f64) -> f64 {
		k := math.mod(offset + hue / 30, 12)
		reach := saturation * min(lightness, 1 - lightness)
		return 255 * (lightness - reach * max(-1, min(k - 3, 9 - k, 1)))
	}
	s, l := saturation / 100, lightness / 100
	return rgb(channel(0, hue, s, l), channel(8, hue, s, l), channel(4, hue, s, l))
}
