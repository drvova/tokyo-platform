package art

import "core:fmt"
import "core:math"

import "../vending"

// A drink's label.
@(private="file")
Brand :: struct {
	name, detail:     string,
	background, text: Color,
}

@(private="file", rodata)
brands := [vending.Drink]Brand{
	.Water        = {"天然水", "ALPS", 0xdaebfbff, 0x077597ff},
	.Green_Tea    = {"緑茶", "若 葉", 0x6cb122ff, 0xf8ffdcff},
	.Strong_Tea   = {"濃い茶", "深 む し", 0x165e32ff, 0xf3de79ff},
	.Soda         = {"SODA", "POP", 0x0849c4ff, 0xf2f7ffff},
	.Black_Coffee = {"BLACK", "珈 琲", 0x14171cff, 0xdca865ff},
	.Latte        = {"LATTE", "MILK", 0xded9bbff, 0x3b2117ff},
	.Apple        = {"林檎", "青 森", 0xda2b16ff, 0xffffffff},
	.Lemon        = {"LEMON", "SQUASH", 0xf4d929ff, 0x186346ff},
	.Coffee       = {"珈琲", "微 糖", 0xa8511dff, 0xffdb7cff},
	.Cola         = {"Cola", "CLASSIC", 0xbe071eff, 0xffeee7ff},
	.Sport        = {"SWEAT", "SPORT", 0x79d5deff, 0x0949a7ff},
	.Black_Tea    = {"紅茶", "午後の旅", 0xf5cda9ff, 0x932718ff},
}

@(private)
drink_labels :: proc(c: Canvas, _: ^Random) {
	for brand, drink in brands {
		i := int(drink)
		save(c)
		translate(c, f64(i % 4 * 512), f64(i / 4 * 512))
		rect(c, brand.background, 0, 0, 512, 512)
		rect(c, brand.text, 0, 14, 512, 8)
		rect(c, brand.text, 0, 473, 512, 21)
		centered(c, brand.detail, 256, 81, 42, brand.text)
		save(c)
		translate(c, 256, 239)
		rotate(c, -.14)
		is_latin := brand.name[0] >= 'A' && brand.name[0] <= 'Z'
		if is_latin {
			scale(c, 1, 1.87)
			centered(c, brand.name, 0, 0, 284 / f64(len(brand.name)), brand.text, 900)
		} else {
			name := characters(brand.name)
			for character, j in name {
				centered(c, character, 0, (f64(j) - f64(len(name) - 1) * .5) * 91, 101, brand.text, family = MINCHO)
			}
		}
		restore(c)
		rect(c, brand.text, 175, 401, 162, 47, 6)
		centered(c, "185 g" if drink in vending.CANS else "500 ml", 256, 426, 35, brand.background)
		for j in 0 ..< 21 {
			rect(c, brand.text, f64(12 + j * 4), 97, f64(1 + j % 4), 233)
		}
		// Light around the bottle.
		SHINE :: Color(0xffffff00)
		fill_linear(c, 86, 0, 421, 0, {
			{0, fade(SHINE, .6)},
			{.22, SHINE},
			{.27, fade(SHINE, .25)},
			{.55, SHINE},
			{.61, fade(SHINE, .43)},
			{.74, SHINE},
			{1, fade(SHINE, .62)},
		})
		fill_rect(c, 0, 0, 512, 512)
		restore(c)
	}
}

@(private)
prices :: proc(c: Canvas, hot: bool) {
	rect(c, 0xbd1e16ff if hot else 0x1177ceff, 0, 0, 1550, 51)
	for i in 0 ..< vending.COLUMNS {
		x := (f64(i) + .5) * 1550 / vending.COLUMNS
		rect(c, WHITE, x - 53, 15, 106, 34, 5)
		centered(c, "あったか～い" if hot else "つめた～い", x, 8, 13, WHITE)
		centered(c, fmt.tprintf("¥ %d", vending.price({column = i})), x, 33, 30, weight = 900)
	}
}

@(private)
ic_reader :: proc(c: Canvas, _: ^Random) {
	rect(c, INK, 0, 0, 288, 381)
	rect(c, 0x93dfcdff, 18, 21, 252, 89, 6)
	centered(c, "ご利用できます", 144, 52, 29)
	centered(c, "¥ 0", 222, 86, 28)
	rect(c, 0x27a4d2ff, 26, 133, 236, 159, 30)
	centered(c, "IC", 144, 196, 92, WHITE)
	centered(c, "タッチしてください", 144, 264, 21, WHITE)
	centered(c, "交通系電子マネー", 144, 335, 23, WHITE)
}

@(private)
vending_logo :: proc(c: Canvas, _: ^Random) {
	rect(c, 0xf3faf7ff, 0, 0, 731, 105)
	centered(c, "aqua+", 158, 45, 91, 0x00a3bcff, 900)
	centered(c, "駅で、ひといき。", 492, 51, 35, 0x045672ff)
	rect(c, 0x0885b0ff, 652, 0, 79, 105)
	centered(c, "24h", 690, 59, 31, WHITE)
}

@(private)
water_advert :: proc(c: Canvas, _: ^Random) {
	fill_linear(c, 0, 0, 830, 300, {{0, 0x01558dff}, {1, 0x73c9dbff}})
	fill_rect(c, 0, 0, 850, 300)
	rand := Random(51)
	for _ in 0 ..< 70 {
		x, y := random(&rand) * 850, random(&rand) * 300
		size := math.pow(random(&rand), 3) * 28 + 3
		rect(c, 0xffffff20, x - size, y - size, size * 2, size * 2, size)
		rect(c, 0xffffff50, x - size * .58, y - size * .46, size * .37, size * .32, size)
	}
	centered(c, "水のふるさとへ。", 318, 112, 70, WHITE, 600, MINCHO)
	centered(c, "信 州 の 天 然 水", 315, 225, 36, WHITE)
	translate(c, 734, 141)
	rotate(c, .25)
	rect(c, 0xa1deffff, -51, -92, 102, 219, 24)
	rect(c, WHITE, -26, -117, 52, 29, 6)
	rect(c, 0xf4fcffff, -52, -42, 104, 122, 3)
	centered(c, "天然水", 0, 15, 30, 0x116887ff)
}

@(private)
vending_info :: proc(c: Canvas, _: ^Random) {
	rect(c, WHITE, 0, 0, 412, 400)
	rect(c, 0x156287ff, 0, 0, 412, 61)
	centered(c, "自動販売機  管理番号", 207, 32, 35, WHITE)
	centered(c, "T K – 0 8 3 4", 206, 113, 53)
	centered(c, "商品が出ない場合・おつりの不足", 206, 181, 23)
	centered(c, "金額と商品名をお知らせください", 206, 221, 23)
	rect(c, 0xfbe53aff, 16, 260, 380, 66)
	centered(c, "駅係員にお申し出ください", 206, 296, 28)
	centered(c, "飲料サービスセンター", 206, 362, 31)
}

@(private)
recycling_kinds :: proc(c: Canvas, _: ^Random) {
	rect(c, WHITE, 0, 0, 620, 107)
	rect(c, 0x0684b2ff, 0, 0, 310, 34)
	rect(c, 0x19824cff, 310, 0, 310, 34)
	centered(c, "CANS / BOTTLES", 156, 18, 25, WHITE)
	centered(c, "PET BOTTLES", 465, 18, 25, WHITE)
	centered(c, "あきカン・びん", 156, 75, 34)
	centered(c, "ペットボトル", 465, 75, 34)
}

@(private)
coffee_advert :: proc(c: Canvas, _: ^Random) {
	fill_radial(c, 390, 242, 43, 523, 291, 810, {{0, 0xd95123ff}, {.69, 0x801a11ff}, {1, 0x310f10ff}})
	fill_rect(c, 0, 0, 680, 816)
	rand := Random(321)
	for _ in 0 ..< 270 {
		x, y := random(&rand) * 680, random(&rand) * 790
		size := 1 + math.pow(random(&rand), 5) * 25
		rect(c, 0xffd3771a, x, y, size, size, size / 2)
	}
	save(c)
	translate(c, 431, 396)
	rotate(c, .205)
	// The can, from the side.
	cylinder :: proc(c: Canvas, y, width, height: f64, shades: [7]Color) {
		stops: [len(shades)]Stop
		for shade, i in shades {
			stops[i] = {f64(i) / f64(len(shades) - 1), shade}
		}
		fill_linear(c, -width * .5, 0, width * .5, 0, stops[:])
		begin_path(c)
		round_rect(c, -width / 2, y, width, height, 13)
		fill(c)
	}
	GOLD :: [7]Color{0x55382cff, 0xf0d5a7ff, 0xfff4d7ff, 0xddb571ff, 0xc99853ff, 0xffdfa9ff, 0x755433ff}
	BLACK :: [7]Color{0x100e14ff, 0x3c3936ff, 0x211e1fff, 0x11101aff, 0x0b0b0dff, 0x2b2825ff, 0x111015ff}
	cylinder(c, -234, 247, 479, GOLD)
	cylinder(c, -207, 274, 439, BLACK)
	cylinder(c, -221, 262, 27, GOLD)
	cylinder(c, 202, 264, 24, GOLD)
	centered(c, "珈 琲", 0, -89, 82, 0xeae4d3ff, 900, MINCHO)
	centered(c, "東   京   焙   煎", 0, -13, 31, 0xf3ba65ff)
	centered(c, "BLACK", 0, 60, 66, WHITE, 900, "Georgia")
	centered(c, "無  糖", 0, 132, 44, 0xead39cff)
	// Drops of condensation.
	for _ in 0 ..< 430 {
		x, y := random(&rand) * 250 - 125, random(&rand) * 402 - 200
		size := math.pow(random(&rand), 3) * 6 + .6
		rect(c, 0x00000073, x, y, size, size, size * .5)
		rect(c, 0xffffff92, x + 1, y - .5, size * .6, size * .4, size * .2)
	}
	restore(c)
	for character, i in characters("一息、つこう。") {
		centered(c, character, 108, f64(78 + i * 88), 83, WHITE, family = MINCHO)
	}
	rect(c, 0x110e11ff, 0, 698, 680, 118)
	centered(c, "KŌENJI  COFFEE", 340, 763, 62, 0xe9d8baff, family = "Georgia")
}

@(private)
recycling_mark :: proc(c: Canvas, _: ^Random) {
	rect(c, 0xf3f5e9ff, 0, 0, 400, 410)
	rect(c, 0x226854ff, 10, 10, 380, 390)
	centered(c, "リサイクル", 200, 72, 58, WHITE)
	for i in 0 ..< 3 {
		save(c)
		translate(c, 200, 205)
		rotate(c, 2.094395 * f64(i))
		translate(c, 0, -57)
		fill_color(c, WHITE)
		begin_path(c)
		for corner in ([?][2]f64{{-62, -14}, {25, -14}, {25, -34}, {64, 0}, {25, 34}, {25, 14}, {-80, 14}}) {
			line_to(c, corner.x, corner.y)
		}
		fill(c)
		restore(c)
	}
	centered(c, "飲料容器専用", 200, 349, 48, WHITE)
}
