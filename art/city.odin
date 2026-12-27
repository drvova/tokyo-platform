package art

import "core:math"
import "core:strings"

// The front of each bay occupies one atlas tile. Glass, mullions and the
// surrounding tiled wall share UVs between the albedo, ORM and light maps.
@(private="file", rodata)
walls := [8]Color{
	0xc6b9a8ff, 0xb0afa7ff, 0x927965ff, 0xd6d1c7ff,
	0x814f42ff, 0xbdbdb2ff, 0x8c9592ff, 0xd2bf9fff,
}

@(private)
Layer :: enum {
	Color,
	Surface, // Height in red, roughness in green, metalness in blue.
	Light,
}

// Every layer goes through the same bays, so that their random numbers agree, and draws
// only what is its own.
@(private="file")
Bay :: struct {
	canvas: Canvas,
	layer:  Layer,
	rand:   ^Random,
}

@(private="file")
bay_rect :: proc(b: Bay, layer: Layer, color: Color, x, y, width, height: f64) {
	if b.layer == layer {
		rect(b.canvas, color, x, y, width, height)
	}
}

// From `top` down to `bottom`.
@(private="file")
bay_shade :: proc(b: Bay, top, bottom: f64, stops: []Stop, x, y, width, height: f64) {
	if b.layer == .Color {
		fill_linear(b.canvas, 0, top, 0, bottom, stops)
		fill_rect(b.canvas, x, y, width, height)
	}
}

@(private="file")
wall :: proc(b: Bay, style: int) {
	WIDTHS := [8]int{13, 32, 9, 64, 9, 16, 32, 8}
	HEIGHTS := [8]int{6, 24, 6, 64, 6, 16, 32, 7}
	width, height := f64(WIDTHS[style]), f64(HEIGHTS[style])
	bay_rect(b, .Color, walls[style], 0, 0, 256, 256)
	for row := 0; row < 256; row += HEIGHTS[style] {
		y := f64(row)
		bay_rect(b, .Color, 0x2422224b, 0, y, 256, 1)
		bay_rect(b, .Color, 0xffffff35, 0, y + 1, 256, 1)
		for x := -width / 2 if style == 4 && row % 12 != 0 else 0; x < 256; x += width {
			bay_rect(b, .Color, 0x21191b3f, x, y, 1, height)
			strength := random(b.rand) * .052
			tone: Color = 0x000000ff if random(b.rand) < .52 else 0xffffffff
			if b.layer == .Color {
				opacity(b.canvas, strength)
				rect(b.canvas, tone, x + 1, y, width - 1, height)
				opacity(b.canvas, 1)
			}
		}
	}
	bay_shade(b, 0, 256, {{0, 0x140f0c8f}, {.19, 0x120f0c09}, {.76, 0x180d0b00}, {1, 0x25130031}}, 0, 0, 256, 256)
	for _ in 0 ..< 45 {
		x := random(b.rand) * 256
		length := math.pow(random(b.rand), 3) * 102
		bay_shade(b, 0, length, {{0, 0x27201542}, {1, 0x261b1300}}, x, 0, random(b.rand) * 12 + 1, length)
	}
}

@(private="file")
room :: proc(b: Bay, style, variant: int) {
	if variant == 7 {
		return
	}
	is_bathroom := variant == 6
	is_office := style == 1 || style == 3 || style == 6
	x, y, h: f64
	switch {
	case is_bathroom: x, y, h = 84, 60, 62
	case is_office:   x, y, h = 1, 37, 145
	case:             x, y, h = 39, 42, 132 if style == 4 else 184
	}
	w := 256 - 2 * x
	frame: Color = 0x705646ff if style == 2 || style == 4 else 0x969996ff
	count := 2 if is_bathroom || !is_office else 3
	span := (w - 6) / f64(count)
	is_lit := !is_bathroom && random(b.rand) < .14
	shade := int(random(b.rand) * 7)
	sky := [4]Stop{
		{0, 0x39474eff},
		{.42, 0xaf8966ff if is_lit else 0x6a7b7eff},
		{.46, 0x907651ff if is_lit else 0x5a6769ff},
		{1, 0x66513bff if is_lit else 0x232b2fff},
	}
	bay_rect(b, .Color, 0x33251c36, x - 1, y + h + 2, w + 2, 10)
	bay_rect(b, .Color, 0x322820ff, x - 1, y - 1, w + 2, h + 4)
	bay_rect(b, .Color, frame, x + 1, y + 1, w - 2, h)
	bay_rect(b, .Color, 0x161919ff, x + 2, y + 2, w - 4, h - 4)
	for k in 0 ..< count {
		left := x + 5 + span * f64(k)
		width := span - 4
		bay_shade(b, y, y + h, sky[:], left, y + 4, width, h - 9)
		bay_rect(b, .Surface, 0x003474ff, left, y + 4, width, h - 9)
		if is_lit {
			bay_rect(b, .Light, 0xb37239ff, left, y + 4, width, h - 9)
		}
		if shade < 4 && !is_bathroom {
			drop := (random(b.rand) * .75 if shade == 0 else .9) * (h - 9)
			bay_rect(b, .Color, 0xebd9b67d if is_lit else 0xb7b3ac78, left, y + 4, width, drop)
			if is_office {
				for slat := 0.0; slat < drop; slat += 3 {
					bay_rect(b, .Color, 0x181b184d, left, y + 4 + slat, width, .85)
				}
			} else {
				for fold := 0.0; fold < width; fold += 5 {
					color: Color = 0x151c1942 if random(b.rand) < .42 else 0xeee8e22e
					bay_rect(b, .Color, color, left + fold, y + 4, random(b.rand) * 4, drop)
				}
			}
		}
		// Irregular roofline reflected in the lower part of the glass
		for i := 0.0; i < width; i += 14 {
			rise := (.14 + random(b.rand) * .28) * (h - 9)
			bay_rect(b, .Color, 0x16212444, left + i, y + h - 5 - rise, min(14, width - i), rise)
		}
		if is_lit && is_office {
			bay_rect(b, .Light, 0xfff5deff, left + 4, y + 17, width - 8, 3)
		}
		bay_rect(b, .Color, frame, left - 4, y + 3, 3, h - 6)
		bay_rect(b, .Color, 0xd4d2c6ff, left - 3, y + 3, 1, h - 6)
		bay_rect(b, .Color, 0x1118176c, left, y + 3, 2, h - 7)
	}
	if !is_bathroom && style != 3 {
		cut := y + h * (.22 if is_office else .63)
		bay_rect(b, .Color, 0x1b1c1dff, x, cut, w, 4)
		bay_rect(b, .Color, frame, x, cut, w, 2.7)
	}
	// Shutters.
	if variant == 5 && !is_office {
		bay_rect(b, .Color, 0x665f58ff, x + 3, y + 3, w - 6, h - 6)
		for i := 4.0; i < h - 3; i += 5 {
			bay_rect(b, .Color, 0xc3b9a8ff, x + 3, y + i, w - 6, 3)
		}
		bay_rect(b, .Surface, 0x80ae32ff, x + 3, y + 3, w - 6, h - 6)
		bay_rect(b, .Light, 0x000000ff, x + 3, y + 3, w - 6, h - 6)
	}
	bay_rect(b, .Color, 0x1016166e, x + 3, y + 2, w - 6, 6)
	bay_rect(b, .Color, 0xcecfc7ff, x - 2, y + h - 1, w + 4, 2)
	for corner in ([?]f64{x, x + w - 4}) {
		bay_shade(b, y + h + 3, 256, {{0, 0x291f1588}, {1, 0x291f1500}}, corner, y + h + 3, 4, 256 - y - h)
	}
}

@(private)
facades :: proc(c: Canvas, layer: Layer) {
	rand := Random(322)
	switch layer {
	case .Color:
	case .Surface:
		rect(c, 0xffdf08ff, 0, 0, 1024, 1024)
		scale(c, .5, .5)
	case .Light:
		rect(c, 0x000000ff, 0, 0, 1024, 1024)
		scale(c, .5, .5)
	}
	for style in 0 ..< len(walls) {
		for variant in 0 ..< 8 {
			save(c)
			translate(c, f64(variant * 256), f64(style * 256))
			clip_rect(c, 0, 0, 256, 256)
			bay := Bay{c, layer, &rand}
			wall(bay, style)
			room(bay, style, variant)
			restore(c)
		}
	}
}

@(private="file")
Hoarding :: struct {
	name, copy, badge: string,
	background, text:  Color,
	style:             enum {Badge, Emblem, Frame},
}

@(private="file", rodata)
hoardings := [12]Hoarding{
	{"中央ゼミ", "受験と進学の個別指導", "高円寺校", 0x00589dff, 0xffffffff, .Badge},
	{"お部屋探し", "高 円 寺 不 動 産", "賃 貸", 0x087768ff, 0xfbf6d9ff, .Badge},
	{"富士薬局", "くすり ・ 化粧品", "処方せん", 0xfcf6e6ff, 0xae181cff, .Emblem},
	{"高円寺歯科", "土曜・日曜診療", "駅 徒歩１分", 0xf4f6f3ff, 0x18538fff, .Emblem},
	{"カラオケ", "歌のひろば", "２４時間", 0xa00e19ff, 0xf9f3e5ff, .Badge},
	{"珈琲 茶房", "C O F F E E    &    T E A", "喫 茶", 0x443024ff, 0xf8e6caff, .Frame},
	{"杉並信用金庫", "S U G I N A M I   B A N K", "高円寺支店", 0xf7f5eaff, 0x175182ff, .Emblem},
	{"北口商店街", "お買物は地元で", "純 情", 0xc03821ff, 0xffefceff, .Frame},
	{"魚市場", "産地直送・旬の肴", "大 衆 酒 場", 0xf1e8cdff, 0x24252bff, .Frame},
	{"個別指導塾", "小学生・中学生・高校生", "無料体験", 0x214d80ff, 0xffffedff, .Badge},
	{"古着倉庫", "USED CLOTHING", "高円寺店", 0xd7aa39ff, 0x20252aff, .Frame},
	{"東京ホーム", "あなたの住まいを考える", "売 買", 0xffefe1ff, 0x077278ff, .Badge},
}

@(private="file")
SIGN_GOTHIC :: `"Yu Gothic", Meiryo, sans-serif`

// Squeezed to `most` pixels if they are wider.
@(private="file")
squeezed :: proc(c: Canvas, words: string, x, y, size, most: f64, color: Color, weight: i32 = BOLD, family: string = SIGN_GOTHIC) {
	fill_color(c, color)
	font(c, weight, size, family)
	text(c, words, x, y, most)
}

@(private)
billboards :: proc(c: Canvas, _: ^Random) {
	joined :: proc(parts: ..string) -> string {
		return strings.concatenate(parts, context.temp_allocator)
	}
	for h, index in hoardings {
		save(c)
		translate(c, f64(index % 2 * 1024), f64(index / 2 * 256))
		rect(c, h.background, 0, 0, 1024, 256)
		align(c, .Center, .Alphabetic)
		switch h.style {
		case .Emblem:
			if index == 6 {
				stroke_color(c, h.text)
				line_width(c, 20)
				for x in ([?]f64{112, 180}) {
					begin_path(c)
					arc(c, x, 125, 61, 0, math.TAU)
					stroke(c)
				}
			} else {
				rect(c, h.text, 102, 32, 71, 189)
				rect(c, h.text, 42, 91, 191, 71)
			}
			squeezed(c, h.name, 635, 154, 144, 676, h.text, 900)
			squeezed(c, joined(h.copy, "    ", h.badge), 635, 219, 44, 670, h.text)
		case .Frame:
			SERIF :: `"Yu Mincho", serif`
			stroke_color(c, h.text)
			line_width(c, 3)
			stroke_rect(c, 17, 15, 990, 226)
			squeezed(c, h.name, 512, 156, 137, 880, h.text, family = SERIF)
			squeezed(c, joined(h.copy, "    /    ", h.badge), 512, 217, 38, 840, h.text, 400, SERIF)
		case .Badge:
			rect(c, h.text, 741, 36, 251, 165)
			squeezed(c, h.name, 378, 158, 157, 675, h.text, 900)
			squeezed(c, h.copy, 378, 225, 43, 640, h.text)
			squeezed(c, h.badge, 866, 139, 62, 233, h.background)
		}
		for x := 0.0; x < 1024; x += 256 {
			rect(c, 0x18121630, x, 0, 2, 256)
			rect(c, 0xffffff42, x + 2, 0, 2, 256)
		}
		fill_linear(c, 0, 0, 0, 256, {{0, 0x25100045}, {.09, 0x25100000}, {.84, 0x25100000}, {1, 0x2510001a}})
		fill_rect(c, 0, 0, 1024, 256)
		restore(c)
	}
}

@(private)
projecting_signs :: proc(c: Canvas, _: ^Random) {
	for h, index in hoardings {
		save(c)
		translate(c, f64(index * 128), 0)
		rect(c, h.background, 0, 0, 128, 512)
		rect(c, h.text, 5, 5, 118, 70)
		align(c, .Center, .Alphabetic)
		squeezed(c, h.badge, 64, 51, 30, 109, h.background)
		name, _ := strings.remove_all(h.name, " ", context.temp_allocator)
		letters := characters(name)
		step := 413 / f64(len(letters))
		for letter, i in letters {
			printed(c, letter, 64, 77 + (f64(i) + .86) * step, min(98, step), h.text, family = SIGN_GOTHIC)
		}
		restore(c)
	}
}

// A whole building.
@(private)
high_rise :: proc(c: Canvas, rand: ^Random, style: int) {
	rect(c, walls[style], 0, 0, 768, 1024)
	columns, inset: f64
	switch style {
	case 4: columns, inset = 6, 22
	case 6: columns, inset = 12, 2
	case:   columns, inset = 6, 12
	}
	spacing := 768 / columns
	for floor in 0 ..< 12 {
		y := f64(floor * 1024 / 12)
		for column := 0.0; column < columns; column += 1 {
			x := column * spacing
			tone := 44 + random(rand) * 78
			color := rgb(tone, tone + 12, tone + 17)
			if random(rand) < .06 {
				color = 0xce9e62ff
			}
			rect(c, color, x + inset, y + 8, spacing - 2 * inset, 59)
			rect(c, 0x121f239b, x + inset, y + 8, spacing - 2 * inset, 6)
			rect(c, 0xccccbeff, x + spacing / 2 - 2, y + 8, 3, 59)
		}
		rect(c, 0x0b0d1055, 0, y, 768, 20 if style == 4 else 5)
		rect(c, 0xf0efdbff, 0, y - 5, 768, 4)
	}
}

// Each from 0 to 255.
@(private, require_results)
rgb :: proc(red, green, blue: f64) -> Color {
	return Color(red + .5) << 24 | Color(green + .5) << 16 | Color(blue + .5) << 8 | 0xff
}

@(private)
air_conditioner :: proc(c: Canvas, _: ^Random) {
	rect(c, 0xbcbaafff, 0, 0, 240, 164)
	disk(c, 0x464742ff, 86, 82, 76)
	stroke_color(c, 0xadaea3ff)
	line_width(c, 2)
	for radius := 8.0; radius < 80; radius += 6 {
		begin_path(c)
		arc(c, 86, 82, radius, 0, math.TAU)
		stroke(c)
	}
	rect(c, 0x727573ff, 174, 0, 2, 164)
	rect(c, 0x467793ff, 190, 20, 40, 8)
	rect(c, 0xefe6cfff, 190, 34, 40, 22)
}

@(private)
viaduct_notice :: proc(c: Canvas, _: ^Random) {
	BLACK :: 0x292624ff
	rect(c, 0xd7d4c0ff, 0, 0, 256, 128)
	printed(c, "1 5", 81, 96, 101, BLACK, 800, "sans-serif")
	rect(c, BLACK, 14, 22, 17, 81)
	rect(c, BLACK, 41, 22, 11, 81)
}

// For the arch over the shopping street.
@(private)
arch_letters :: proc(c: Canvas, words: string, color: Color) {
	FAMILY :: `"Yu Mincho", "Meiryo", serif`
	letters := characters(words)
	step := 1024 / f64(len(letters))
	align(c, .Center, .Middle)
	for letter, i in letters {
		x := step * (f64(i) + .5)
		squeezed(c, letter, x + 6, 135, 200, step * .9, 0x564739ff, 900, FAMILY)
		squeezed(c, letter, x, 119, 200, step * .9, color, 900, FAMILY)
	}
}
