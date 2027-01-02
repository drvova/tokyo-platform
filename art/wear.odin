package art

import "core:math"

SCUFFS_SIZE :: 2048
EROSION_SIZE :: 1024

@(require_results)
scuffs :: proc() -> []byte {
	c := new_canvas(SCUFFS_SIZE, SCUFFS_SIZE)
	draw_photo(c, .Scuffs, 0, 0, SCUFFS_SIZE, SCUFFS_SIZE)
	return read_canvas(c)
}

// Long skid arcs, dragged luggage, old tape marks, oily footprints and dark aggregate, in
// gray on white. Only the red channel is sampled.
@(require_results)
bake_scuffs :: proc() -> Canvas {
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
	return c
}

// A seamless breakup field, in RGBA rows: how far each point has weathered, its cracks
// and noise. Branching cracks and the broad lower-frequency weather pattern use different
// scales so consecutive slabs age differently.
@(require_results)
erosion :: proc() -> []byte {
	SIZE :: EROSION_SIZE
	seed := Random(101027)
	rand := &seed
	texels := make([]byte, SIZE * SIZE * 4)
	for _ in 0 ..< 22 {
		x, y, angle := SIZE * random(rand), SIZE * random(rand), random(rand) * 6.28
		fracture(texels, rand, x, y, angle, 17 + 33 * random(rand), .97 + 3 * random(rand))
	}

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
		texel[2] = u8(random(rand) * 255)
		texel[3] = 255
	}
	return texels
}

@(private="file")
fracture :: proc(texels: []byte, rand: ^Random, x, y, angle, length, width: f64) {
	x, y, angle := x, y, angle
	for i := 0.0; i < length; i += 1 {
		angle += (random(rand) - .5) * 1.18
		next_x := x + math.cos(angle) * (3 + 15 * random(rand))
		next_y := y + math.sin(angle) * (3 + 15 * random(rand))
		crack_segment(texels, x, y, next_x, next_y, width * (1 - i / length) + .36)
		if width > 1.12 && random(rand) < .17 {
			turn: f64 = -1 if random(rand) < .5 else 1
			fracture(texels, rand, next_x, next_y, angle + turn, 12 + random(rand) * 8, width * .52)
		}
		x, y = next_x, next_y
	}
}

// The green channel controls both albedo and the slope of the paving. Canvas
// stroke coverage varies across browsers, so integrate the same butt-ended
// segment on a fixed subpixel grid before the GPU builds the mip chain.
@(private="file")
crack_segment :: proc(texels: []byte, x, y, end_x, end_y, width: f64) {
	SIZE :: EROSION_SIZE
	SAMPLES :: 4
	dx, dy := end_x - x, end_y - y
	length_sq := dx * dx + dy * dy
	if length_sq == 0 {
		return
	}
	radius := width * .5
	limit := radius * math.sqrt(length_sq)
	x0 := max(0, int(math.floor(min(x, end_x) - radius)))
	y0 := max(0, int(math.floor(min(y, end_y) - radius)))
	x1 := min(SIZE, int(math.ceil(max(x, end_x) + radius)))
	y1 := min(SIZE, int(math.ceil(max(y, end_y) + radius)))
	for row := y0; row < y1; row += 1 {
		for col := x0; col < x1; col += 1 {
			hits := 0
			for j in 0 ..< SAMPLES {
				v := f64(row) - y + (f64(j) + .5) / SAMPLES
				for i in 0 ..< SAMPLES {
					u := f64(col) - x + (f64(i) + .5) / SAMPLES
					along := u * dx + v * dy
					if along >= 0 && along <= length_sq && abs(u * dy - v * dx) <= limit {
						hits += 1
					}
				}
			}
			at := (row * SIZE + col) * 4 + 1
			left := 255 - int(texels[at])
			texels[at] += u8((left * hits + SAMPLES * SAMPLES / 2) / (SAMPLES * SAMPLES))
		}
	}
}
