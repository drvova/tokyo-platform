package art

import "core:math"

SCUFFS_SIZE :: 2048
EROSION_SIZE :: 1024

// Long skid arcs, dragged luggage, old tape marks, oily footprints and dark aggregate, in
// gray on white. Returns RGBA rows, from the top.
@(require_results)
scuffs :: proc() -> []byte {
	SIZE :: SCUFFS_SIZE
	seed := Random(912)
	rand := &seed
	c := new_canvas(SIZE, SIZE)
	rect(c, 0xffffffff, 0, 0, SIZE, SIZE)
	for _ in 0 ..< 760 {
		x, y := random(rand) * SIZE, random(rand) * SIZE
		angle, radius := random(rand) * 6.28, random(rand) * 350 + 18
		begin_path(c)
		arc(c, x, y, radius, angle, angle + random(rand) * .47)
		stroke_color(c, fade(0x140f0500, .04 + random(rand) * .17))
		line_width(c, .4 + random(rand) * 3)
		stroke(c)
	}
	for _ in 0 ..< 100 {
		save(c)
		translate(c, random(rand) * SIZE, random(rand) * SIZE)
		rotate(c, random(rand) * .8 - .4)
		fill_color(c, fade(0x28190a00, .015 + random(rand) * .05))
		for i in 0 ..< 11 {
			width := (13 if i > 6 else 17) * (.8 + random(rand) * .2)
			fill_rect(c, -7, f64(i) * 4, width, random(rand) * 3)
		}
		restore(c)
	}
	for _ in 0 ..< 3700 {
		fill_color(c, fade(0x140f0000, random(rand) * .6))
		x, y := SIZE * random(rand), SIZE * random(rand)
		fill_rect(c, x, y, .5 + math.pow(random(rand), 4) * 4, .8 + math.pow(random(rand), 3) * 4)
	}
	return take_pixels(c, SIZE * SIZE)
}

// A seamless breakup field, in RGBA rows: how far each point has weathered, its cracks
// and noise. Branching cracks and the broad lower-frequency weather pattern use different
// scales so consecutive slabs age differently.
@(require_results)
erosion :: proc() -> []byte {
	SIZE :: EROSION_SIZE
	seed := Random(101027)
	rand := &seed
	c := new_canvas(SIZE, SIZE)
	for _ in 0 ..< 22 {
		x, y, angle := SIZE * random(rand), SIZE * random(rand), random(rand) * 6.28
		fracture(c, rand, x, y, angle, 17 + 33 * random(rand), .97 + 3 * random(rand))
	}
	texels := take_pixels(c, SIZE * SIZE)

	weathering := make([]f32, SIZE * SIZE)
	defer delete(weathering)
	weight := 158.0
	for octave in uint(0) ..< 8 {
		cells := 4 << octave
		step := f64(SIZE / cells)
		field := make([]f64, cells * cells)
		defer delete(field)
		for &value in field {
			value = random(rand) - .5
		}
		for y in 0 ..< SIZE {
			top := y * cells / SIZE
			bottom := (top + 1) % cells
			v := math.smoothstep(0., 1., f64(y) / step - f64(top))
			for x in 0 ..< SIZE {
				left := x * cells / SIZE
				right := (left + 1) % cells
				u := math.smoothstep(0., 1., f64(x) / step - f64(left))
				weathering[y * SIZE + x] += f32(weight * math.lerp(
					math.lerp(field[top * cells + left], field[top * cells + right], u),
					math.lerp(field[bottom * cells + left], field[bottom * cells + right], u),
					v,
				))
			}
		}
		weight *= .694
	}
	for value, i in weathering {
		texel := texels[i * 4:][:4]
		texel[0] = u8(clamp(128 + f64(value), 0, 255))
		texel[1] = texel[3]
		texel[2] = u8(random(rand) * 255)
		texel[3] = 255
	}
	return texels
}

@(private="file")
fracture :: proc(c: Canvas, rand: ^Random, x, y, angle, length, width: f64) {
	x, y, angle := x, y, angle
	for i := 0.0; i < length; i += 1 {
		angle += (random(rand) - .5) * 1.18
		next_x := x + math.cos(angle) * (3 + 15 * random(rand))
		next_y := y + math.sin(angle) * (3 + 15 * random(rand))
		line_width(c, width * (1 - i / length) + .36)
		begin_path(c)
		move_to(c, x, y)
		line_to(c, next_x, next_y)
		stroke(c)
		if width > 1.12 && random(rand) < .17 {
			turn: f64 = -1 if random(rand) < .5 else 1
			fracture(c, rand, next_x, next_y, angle + turn, 12 + random(rand) * 8, width * .52)
		}
		x, y = next_x, next_y
	}
}

@(private="file", require_results)
take_pixels :: proc(c: Canvas, count: int) -> []byte {
	pixels := make([]byte, count * 4)
	read_canvas(c, raw_data(pixels))
	return pixels
}
