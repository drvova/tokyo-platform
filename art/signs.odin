package art

import "core:math"

// In the order of `signals` in model/rails.odin.
@(private)
SIGNAL_NUMBERS :: [?]string{"4", "3", "12", "10", "9", "7"}

@(private)
boarding_arrow :: proc(c: Canvas, rand: ^Random) {
	fill_color(c, 0xfff5daff)
	begin_path(c)
	move_to(c, 64, 6)
	line_to(c, 125, 67)
	line_to(c, 91, 67)
	line_to(c, 91, 120)
	line_to(c, 37, 120)
	line_to(c, 37, 67)
	line_to(c, 3, 67)
	fill(c)
	erase(c)
	for _ in 0 ..< 2400 {
		fill_rect(c, random(rand) * 128, random(rand) * 128, random(rand) * 3, random(rand) * 2)
	}
}

@(private)
boarding_mark :: proc(c: Canvas, rand: ^Random) {
	rect(c, 0xddd8beff, 0, 0, 768, 224)
	rect(c, 0xc05018ff, 7, 7, 754, 210)
	align(c, .Center, .Alphabetic)
	printed(c, "乗 車 口", 384, 111, 87, 0xf1e7d5ff, 900)
	printed(c, "Boarding Point", 384, 183, 54, 0xf1e7d5ff, family = "Arial")
	erase(c)
	for _ in 0 ..< 12500 {
		fill_rect(c, random(rand) * 768, random(rand) * 224, math.pow(random(rand), 4) * 5, random(rand) * 3)
	}
	for _ in 0 ..< 140 {
		fill_rect(c, random(rand) * 768, random(rand) * 224, random(rand) * 47, random(rand) * 2)
	}
}

@(private)
stairwell_tiles :: proc(c: Canvas, _: ^Random) {
	rect(c, 0x827c71ff, 0, 0, 512, 1024)
	for y in 0 ..< 16 {
		for x in 0 ..< 4 {
			color: Color = 0xae5421ff if y == 6 || y == 7 else 0xd3cfc1ff
			rect(c, color, f64(x * 128 + 1), f64(y * 64 + 1), 126, 62)
		}
	}
}

// Which way the glaze of `stairwell_tiles` faces, in red and green. It is rounded towards
// the joints.
@(private)
tile_relief :: proc(c: Canvas, _: ^Random) {
	FLAT :: 0x8080ffff
	EDGE :: 4
	rect(c, FLAT, 0, 0, 512, 1024)
	for y in 0 ..< 16 {
		for x in 0 ..< 4 {
			left, top := f64(x * 128 + 1), f64(y * 64 + 1)
			rect(c, 0x80dadaff, left, top, 126, EDGE)
			rect(c, 0x8026daff, left, top + 62 - EDGE, 126, EDGE)
			rect(c, 0x2680daff, left, top + EDGE, EDGE, 62 - 2 * EDGE)
			rect(c, 0xda80daff, left + 126 - EDGE, top + EDGE, EDGE, 62 - 2 * EDGE)
		}
	}
}

// Roughness in green: glazed tiles, no two quite alike, between dull joints.
@(private)
tile_gloss :: proc(c: Canvas, _: ^Random) {
	rand := Random(6120)
	rect(c, 0x00f000ff, 0, 0, 256, 512)
	for y in 0 ..< 16 {
		for x in 0 ..< 4 {
			gloss := Color(0x38 + random(&rand) * 0x30)
			rect(c, gloss << 16 | 0xff, f64(x * 64) + .5, f64(y * 32) + .5, 63, 31)
		}
	}
}

@(private)
ticket_machine :: proc(c: Canvas, _: ^Random) {
	WHITE :: 0xffffffff
	rect(c, 0x0d3f63ff, 0, 0, 640, 480)
	rect(c, 0x17a05dff, 0, 0, 640, 84)
	centered(c, "きっぷ  Tickets", 320, 44, 46, WHITE)
	for fare, i in ([?]string{"150", "180", "210", "230", "320", "410", "490", "580"}) {
		x, y := 22 + f64(i % 4) * 152, 108 + f64(i / 4) * 124
		rect(c, 0xf3f7f2ff, x, y, 140, 108, 10)
		centered(c, fare, x + 70, y + 46, 50)
		centered(c, "円", x + 70, y + 86, 24)
	}
	rect(c, 0xffb52eff, 22, 368, 292, 90, 10)
	centered(c, "チャージ", 168, 414, 42)
	rect(c, 0x3d8fc4ff, 326, 368, 292, 90, 10)
	centered(c, "English", 472, 414, 42, WHITE)
}

@(private)
exit :: proc(c: Canvas, _: ^Random) {
	BLACK :: 0x181815ff
	rect(c, 0xfbbd00ff, 0, 0, 1024, 256)
	printed(c, "↓  出口", 35, 155, 145, BLACK)
	printed(c, "Exit", 280, 215, 45, BLACK, family = "Arial")
	printed(c, "北口 ・ 南口", 545, 122, 62, BLACK)
	printed(c, "North & South Gates", 559, 190, 36, BLACK, family = "Arial")
}

@(private)
platform_end :: proc(c: Canvas, _: ^Random) {
	rect(c, 0xe8e6d9ff, 0, 0, 512, 256)
	rect(c, 0xb42e17ff, 6, 6, 500, 156)
	printed(c, "立入禁止", 52, 124, 100, 0xffffffff)
	printed(c, "NO ENTRY", 123, 225, 49, 0x252525ff, family = "Arial")
}

@(private)
return_ticket :: proc(c: Canvas, _: ^Random) {
	rect(c, 0xe7e7d7ff, 0, 0, 640, 320)
	stroke_color(c, 0x73969c4d)
	for i in -10 ..= 20 {
		for j in 0 ..< 25 {
			begin_path(c)
			ellipse(c, f64(i) * 46 + math.sin(f64(j) * .23) * 45, f64(j) * 14, 26, 14, .68)
			stroke(c)
		}
	}
	rect(c, 0xbb5839ff, 0, 0, 640, 27)
	BLACK :: 0x23222bff
	printed(c, "乗 車 券", 30, 80, 41, BLACK)
	printed(c, "高円寺　→　高円寺", 30, 164, 55, BLACK)
	printed(c, "当日限り有効　　下車前途無効", 30, 226, 28, BLACK, 400, "monospace")
	printed(c, "17:24:46     0427－00　 高円寺駅発行", 30, 286, 28, BLACK, 400, "monospace")
	STAMP :: 0xb63e27ff
	begin_path(c)
	arc(c, 544, 79, 32, 0, math.TAU)
	line_width(c, 5)
	stroke_color(c, STAMP)
	stroke(c)
	printed(c, "済", 530, 88, 28, STAMP, 400, "monospace")
}

@(private)
dropped_ticket :: proc(c: Canvas, _: ^Random) {
	rect(c, 0xe2c3a7ff, 0, 0, 320, 170)
	printed(c, "高円寺 → 180円", 26, 71, 34, 0x484039ff, family = "sans-serif")
	printed(c, "当日限り有効   下車前途無効", 17, 119, 20, 0x484039ff, 400, "sans-serif")
}

@(private)
column_band :: proc(c: Canvas, _: ^Random) {
	rect(c, 0xe0e3dcff, 0, 0, 512, 256)
	shear(c, -.84)
	for x := 0.0; x < 740; x += 155 {
		rect(c, 0xb9382aff, x, 0, 73, 256)
	}
}

@(private)
column_number :: proc(c: Canvas, _: ^Random) {
	rect(c, 0x36444aff, 0, 0, 128, 168)
	printed(c, "杉  並", 20, 43, 31, 0xffffffff, family = "sans-serif")
	printed(c, "07", 23, 130, 72, 0xffffffff, family = "sans-serif")
}

@(private)
koenji_local :: proc(c: Canvas, _: ^Random) {
	rect(c, 0xeff4edff, 0, 0, 768, 260)
	printed(c, "高 円 寺", 208, 94, 92, 0x242729ff, family = "sans-serif")
	rect(c, 0x3c9339ff, 0, 115, 768, 46)
	rect(c, 0xffcc24ff, 349, 115, 72, 46)
	printed(c, "Kōenji", 286, 226, 60, 0x292b28ff, family = "Arial")
}

@(private)
local_line :: proc(c: Canvas, _: ^Random) {
	rect(c, 0xeee8dcff, 0, 0, 1088, 350)
	rect(c, 0x323939ff, 0, 0, 268, 350)
	rect(c, 0xf9ca13ff, 268, 0, 55, 350)
	printed(c, "2", 46, 291, 324, 0xffffffff, family = "Arial")
	printed(c, "中央・総武線", 374, 139, 98, 0x262823ff)
	printed(c, "中野・新宿・千葉方面", 371, 268, 65, 0x262823ff)
}

// The number of a station on the Chūō Line, in its frame.
@(private="file")
station_number :: proc(c: Canvas, number: string, x, y, size: f64) {
	half := size / 2
	rect(c, ORANGE, x - half, y - half, size, size, .15 * size)
	rect(c, WHITE, x - .78 * half, y - .78 * half, size * .78, size * .78, .06 * size)
	centered(c, "JC", x, y - .175 * size, size * .26)
	centered(c, number, x, y + .155 * size, size * .405)
}

@(private)
station_name :: proc(c: Canvas, west: bool) {
	rect(c, 0xf0f4efff, 0, 0, 1840, 572)
	station_number(c, "07", 466, 149, 173)
	centered(c, "高 円 寺", 913, 129, 174)
	centered(c, "こうえんじ", 915, 252, 61)
	centered(c, "高圆寺", 1326, 119, 44, weight = 400)
	centered(c, "고엔지", 1325, 179, 40, weight = 400, family = `"Malgun Gothic", sans-serif`)
	save(c)
	if !west {
		translate(c, 1840, 0)
		scale(c, -1, 1)
	}
	fill_color(c, 0x208238ff)
	begin_path(c)
	move_to(c, 0, 310)
	line_to(c, 1717, 310)
	line_to(c, 1835, 354)
	line_to(c, 1717, 398)
	line_to(c, 0, 398)
	fill(c)
	restore(c)
	rect(c, ORANGE, 874, 310, 92, 88)
	centered(c, "Kōenji", 920, 476, 102)
	for right in ([?]bool{false, true}) {
		is_next := west == right
		x: f64 = 1477 if right else 363
		station_number(c, "08" if is_next else "06", 1712 if right else 128, 477, 113)
		centered(c, "あさがや" if is_next else "なかの", x, 447, 63)
		centered(c, "Asagaya" if is_next else "Nakano", x, 521, 52)
	}
	fill_linear(c, 0, 0, 0, 572, {{0, 0x4c534f58}, {.08, 0xffffff00}, {.85, 0xffffff00}, {1, 0x63604d42}})
	fill_rect(c, 0, 0, 1840, 572)
}

@(private)
destination :: proc(c: Canvas, out: bool) {
	rect(c, WHITE, 0, 0, 1536, 430)
	rect(c, INK, 0, 0, 354, 430)
	rect(c, ORANGE, 354, 0, 57, 430)
	centered(c, "4" if out else "3", 176, 238, 396, WHITE)
	centered(c, "中央線（快速）", 795, 97, 85)
	centered(c, "Chūō Line (Rapid)", 796, 177, 46)
	station_number(c, "07", 1376, 110, 152)
	rect(c, 0xacb0b2ff, 452, 216, 1036, 3)
	centered(c, "立川・八王子・高尾 方面" if out else "中野・新宿・東京 方面", 964, 293, 82)
	centered(c, "for Tachikawa, Hachiōji & Takao" if out else "for Nakano, Shinjuku & Tōkyō", 968, 383, 49)
}

@(private)
departures :: proc(c: Canvas, out: bool) {
	rect(c, 0x12171aff, 0, 0, 1536, 428)
	rect(c, ORANGE, 4, 4, 1528, 10)
	centered(c, "４   中央線   立川・高尾方面" if out else "３   中央線   新宿・東京方面", 412, 61, 47, WHITE)
	centered(c, "次の電車  NEXT TRAINS", 1211, 63, 38, WHITE)
	times := [2]string{"17:26", "17:32"} if out else {"17:25", "17:30"}
	stations := [2]string{"高　尾", "青　梅"} if out else {"東　京", "東　京"}
	for i in 0 ..< 2 {
		y := 178 + 152 * f64(i)
		AMBER :: 0xff8c24ff
		rect(c, 0x050807ff, 12, y - 64, 1512, 141)
		rect(c, 0xff661eff, 36, y - 50, 254, 111)
		centered(c, "快 速", 163, y + 7, 88)
		centered(c, times[i], 485, y + 12, 115, AMBER)
		centered(c, stations[i], 925, y + 8, 108, AMBER)
		centered(c, "12 両", 1343, y + 9, 89, 0x87ff80ff)
	}
	for x := 0.0; x < 1536; x += 6 {
		rect(c, 0x00000077, x, 103, 1.8, 325)
	}
	for y := 104.0; y < 428; y += 6 {
		rect(c, 0x00000088, 0, y, 1536, 2)
	}
}

@(private)
way_out :: proc(c: Canvas, _: ^Random) {
	YELLOW :: 0xffda13ff
	rect(c, YELLOW, 0, 0, 1280, 357)
	rect(c, INK, 37, 37, 275, 275, 24)
	centered(c, "↓", 174, 152, 249, YELLOW)
	centered(c, "出口", 563, 116, 134)
	centered(c, "Exit", 562, 253, 83)
	rect(c, INK, 786, 38, 5, 277)
	centered(c, "北口 ・ 南口", 1028, 124, 61)
	centered(c, "North / South", 1028, 226, 52)
	centered(c, "改札・のりかえ", 1028, 291, 38)
}

@(private)
ticket_gates :: proc(c: Canvas, _: ^Random) {
	YELLOW :: 0xffda13ff
	rect(c, YELLOW, 0, 0, 1280, 256)
	centered(c, "改札口", 330, 98, 126)
	centered(c, "Ticket Gates", 330, 205, 54)
	rect(c, INK, 640, 30, 5, 196)
	centered(c, "←  北口      南口  →", 960, 98, 74)
	centered(c, "North Exit        South Exit", 960, 198, 44)
}

@(private)
to_platforms :: proc(c: Canvas, _: ^Random) {
	rect(c, 0xf4f3ecff, 0, 0, 1536, 320)
	rect(c, 0xf15a22ff, 0, 284, 1536, 36)
	centered(c, "↑", 110, 142, 190)
	for number, i in ([?]string{"3", "4"}) {
		x := 210 + f64(i) * 205
		rect(c, INK, x, 50, 180, 184, 18)
		centered(c, number, x + 90, 146, 150, 0xffffffff)
	}
	centered(c, "中央線（快速）", 1060, 98, 96)
	centered(c, "Chūō Line (Rapid)", 1060, 208, 58)
}

@(private)
column_name :: proc(c: Canvas, _: ^Random) {
	rect(c, WHITE, 0, 0, 192, 1024)
	rect(c, ORANGE, 0, 0, 192, 84)
	station_number(c, "07", 96, 189, 153)
	for character, i in characters("こうえんじ") {
		centered(c, character, 96, 358 + 118 * f64(i), 112)
	}
	rect(c, 0x43972cff, 0, 901, 192, 123)
	centered(c, "高円寺", 96, 941, 47, WHITE)
	centered(c, "Kōenji", 96, 992, 35, WHITE)
}

@(private)
emergency_stop :: proc(c: Canvas, _: ^Random) {
	rect(c, WHITE, 0, 0, 400, 257)
	rect(c, 0xd4060bff, 8, 8, 384, 156)
	centered(c, "ＳＴＯＰ", 200, 86, 85, WHITE)
	centered(c, "非常停止ボタン", 200, 197, 45)
	centered(c, "EMERGENCY STOP BUTTON", 200, 237, 23)
}

@(private)
clock_dial :: proc(c: Canvas, _: ^Random) {
	disk(c, 0xade8b3ff, 256, 256, 255)
	translate(c, 256, 256)
	for i in 0 ..< 60 {
		if i % 5 == 0 {
			rect(c, INK, -3, -250, 11, 35)
		} else {
			rect(c, INK, -3, -250, 5, 10)
		}
		rotate(c, math.PI / 30)
	}
	for hour in 1 ..= 12 {
		sin, cos := math.sincos(f64(hour) * math.PI / 6)
		centered(c, digits(hour), 175 * sin, -175 * cos, 54)
	}
	centered(c, "TOKYO", 0, -100, 20)
}

@(private)
signal_numbers :: proc(c: Canvas, _: ^Random) {
	rect(c, 0x21231fff, 0, 0, 192 * len(SIGNAL_NUMBERS), 156)
	align(c, .Center, .Alphabetic)
	for number, i in SIGNAL_NUMBERS {
		printed(c, number, 96 + 192 * f64(i), 120, 112, 0xe5e3d3ff, family = "Arial")
	}
}
