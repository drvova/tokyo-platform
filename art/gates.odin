package art

import "core:math"
import "core:strings"

@(private="file")
FAMILY :: `Arial, "Yu Gothic", Meiryo, sans-serif`

@(private="file")
gate_text :: proc(c: Canvas, words: string, size, x, y: f64, color: Color = 0x202528ff) {
	centered(c, words, x, y, size, color, family = FAMILY)
}

// Rain runs down the door seals. Abrasion and oil accumulate near the floor.
@(private="file")
weather :: proc(c: Canvas, width, height: f64, seed: Random) {
	seed := seed
	rand := &seed
	fill_linear(c, 0, 0, 0, height, {
		{0, fade(0x30221000, .38)},
		{.04, fade(0x46391300, .04)},
		{.64, 0x46391300},
		{.94, fade(0x32241300, .12)},
		{1, fade(0x241b1500, .45)},
	})
	fill_rect(c, 0, 0, width, height)
	for _ in 0 ..< 280 {
		x, thickness := random(rand) * width, .5 + math.pow(random(rand), 3) * 12
		length := height * (.06 + math.pow(random(rand), 2))
		fill_linear(c, 0, 0, 0, length, {
			{0, fade(0x4c2e1500, .02 + math.pow(random(rand), 2) * .17)},
			{1, 0x78411c00},
		})
		fill_rect(c, x, 0, thickness, height)
	}
	for i in 0 ..< 8000 {
		color: Color = 0xdad5bd24 if i % 4 == 0 else 0x26170e22
		x, y := random(rand) * width, height * (1 - math.pow(random(rand), 2))
		rect(c, color, x, y, random(rand) * 1.8, random(rand) * 2)
	}
	for i in 0 ..< 80 {
		x, y := random(rand) * width, height * (1 - math.pow(random(rand), 3))
		stroke_color(c, 0xfaf4da65 if i % 3 == 0 else 0x150e0c29)
		line_width(c, random(rand) * 2)
		begin_path(c)
		move_to(c, x, y)
		line_to(c, x + (random(rand) - .5) * 150, y + (random(rand) - .5) * 30)
		stroke(c)
	}
}

@(private)
gate_panel :: proc(c: Canvas, seed: int) {
	rect(c, 0xdbdcd5ff, 0, 0, 320, 640)
	rect(c, 0xec600dff, 0, 62, 320, 52)
	rect(c, 0xd34009ff, 0, 119, 320, 9)
	rect(c, 0x232426ff, 19, 510, 65, 31)
	gate_text(c, "製造番号", 8, 52, 518, 0xbdbdb1ff)
	number := strings.concatenate({"FD-21-", digits(7000 + seed)}, context.temp_allocator)
	gate_text(c, number, 8, 52, 530, 0xbdbdb1ff)
	for i in 0 ..< 10 {
		y := f64(481 + i * 9)
		rect(c, 0xa3a29aff, 168, y, 120, 5)
		rect(c, 0x35342eff, 170, y + 1, 116, 2)
	}
	weather(c, 320, 640, Random(seed))
}

@(private)
gate_glass :: proc(c: Canvas, _: ^Random) {
	rect(c, fade(0x619f9800, .105), 0, 0, 768, 576)
	for y in ([?]f64{102, 115, 128}) {
		for x := 0.0; x < 768; x += 16 {
			disk(c, 0xb7c7c6ce, x + 8, y, 3 if y == 115 else 1.5)
		}
	}
	gate_text(c, "TEMPERED   JIS   R3206    ●    12", 8, 104, 556, 0x9daba9cf)
	weather(c, 768, 576, 56)
}

// The cars and doors behind each gate.
@(private)
gate_numbers :: proc(c: Canvas, _: ^Random) {
	for i in 0 ..< 21 {
		save(c)
		translate(c, f64(i % 3 * 512), f64(i / 3 * 192))
		rect(c, 0x332e29ff, 0, 0, 512, 192)
		rect(c, 0xf6f5edff, 4, 4, 504, 184)
		rect(c, 0xe6580aff, 4, 4, 504, 12)
		gate_text(c, digits(3 + i / 4), 132, 78, 92)
		gate_text(c, "号車", 46, 191, 103)
		gate_text(c, digits(i % 4 + 1), 124, 329, 96)
		gate_text(c, "番ドア", 39, 432, 106)
		gate_text(c, "Car No.", 24, 184, 153)
		gate_text(c, "Door", 24, 420, 153)
		rect(c, 0x585955ff, 255, 29, 2, 142)
		restore(c)
	}
}

@(private)
gate_notice :: proc(c: Canvas, _: ^Random) {
	rect(c, 0xeee9dbff, 0, 0, 768, 200)
	rect(c, 0xfac500ff, 3, 3, 762, 72)
	fill_color(c, 0x1f2426ff)
	begin_path(c)
	move_to(c, 94, 14)
	line_to(c, 177, 159)
	line_to(c, 11, 159)
	fill(c)
	gate_text(c, "!", 100, 94, 112, 0xffce24ff)
	gate_text(c, "ホームドアにご注意ください", 41, 470, 41)
	gate_text(c, "ドアから離れてお待ちください", 34, 469, 113)
	gate_text(c, "Please stand clear of the platform doors.", 24, 466, 166)
	weather(c, 768, 200, 82)
}

@(private)
gate_hands_off :: proc(c: Canvas, _: ^Random) {
	IVORY :: 0xfffcf5ff
	BLACK :: 0x1c1c1aff
	rect(c, 0xc22518ff, 0, 0, 384, 432)
	rect(c, 0xfffefaff, 7, 7, 370, 321)
	rect(c, BLACK, 82, 104, 33, 149)
	rect(c, BLACK, 116, 143, 42, 77)
	rect(c, BLACK, 153, 147, 116, 24)
	for i in 0 ..< 4 {
		rect(c, BLACK, f64(118 + i * 20), 170, 15, f64(49 - i * 3))
	}
	stroke_color(c, 0xd12317ff)
	line_width(c, 24)
	begin_path(c)
	arc(c, 192, 168, 132, 0, math.TAU)
	move_to(c, 92, 75)
	line_to(c, 280, 264)
	stroke(c)
	gate_text(c, "さわらないで", 49, 192, 367, IVORY)
	gate_text(c, "Keep hands clear", 24, 192, 409, IVORY)
}

@(private)
gate_release :: proc(c: Canvas, _: ^Random) {
	rect(c, 0xb61a12ff, 0, 0, 320, 304)
	gate_text(c, "非 常 開 放", 40, 160, 43, 0xfffaecff)
	gate_text(c, "EMERGENCY", 24, 160, 272, 0xfffaecff)
}

// Brushed, with a screw in each corner.
@(private)
gate_steel :: proc(c: Canvas, _: ^Random) {
	seed := Random(48792)
	rand := &seed
	rect(c, 0xc5c8c4ff, 0, 0, 768, 384)
	for i in 0 ..< 5400 {
		color: Color = 0x3830292a if i % 3 == 0 else 0xeae5d831
		rect(c, color, random(rand) * 900 - 132, random(rand) * 384, 15 + random(rand) * 117, .65)
	}
	weather(c, 768, 384, 17)
	for x in ([?]f64{33, 735}) {
		for y in ([?]f64{35, 349}) {
			disk(c, 0x3d3c37ff, x, y, 10)
			disk(c, 0xbab9b2ff, x, y, 8.4)
			rect(c, 0x342e27ff, x - 6, y - 1.5, 12, 3)
			rect(c, 0x342e27ff, x - 1.5, y - 6, 3, 12)
		}
	}
}
