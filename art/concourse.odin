// What is printed in the concourse: the kiosk and what it sells, the lockers, the toilets, the
// ways there, and the screens.
package art

import "../model"

@(private="file")
RED :: Color(0xc9361fff)
@(private="file")
CREAM :: Color(0xfbf4e2ff)
@(private="file")
BLUE :: Color(0x1f5fa8ff)

// Somebody of 100 pixels in height, with their feet at `y`.
@(private="file")
figure :: proc(c: Canvas, x, y, size: f64, color: Color, in_dress := false) {
	save(c)
	defer restore(c)
	translate(c, x, y)
	scale(c, size, size)
	disk(c, color, 0, -89, 10)
	if in_dress {
		begin_path(c)
		move_to(c, -9, -76)
		line_to(c, 9, -76)
		line_to(c, 23, -30)
		line_to(c, -23, -30)
		close_path(c)
		fill(c)
	} else {
		rect(c, color, -15, -76, 30, 44, 8)
	}
	for side in ([?]f64{-1, 1}) {
		rect(c, color, side * 7.5 - 5.5, -36, 11, 36, 4)
		save(c)
		translate(c, side * 17, -72)
		rotate(c, side * (-.38 if in_dress else -.08))
		rect(c, color, -4, 0, 8, 38, 4)
		restore(c)
	}
}

@(private)
shop_sign :: proc(c: Canvas, _: ^Random) {
	rect(c, 0xf7f0dcff, 0, 0, 1536, 144)
	rect(c, 0x1d6b4fff, 0, 0, 1536, 14)
	rect(c, 0xe08a2dff, 0, 130, 1536, 14)
	disk(c, 0x1d6b4fff, 330, 72, 45)
	centered(c, "高", 330, 74, 56, CREAM)
	centered(c, "高円寺売店", 610, 74, 84, 0x1d4637ff)
	centered(c, "KŌENJI KIOSK", 1010, 60, 50, 0x1d6b4fff)
	centered(c, "おにぎり ・ お菓子 ・ お飲みもの", 1010, 106, 26, 0x5d5344ff)
}

// The columns and rows are those of `Goods` in model/shop.odin.
@(private)
shop_goods :: proc(c: Canvas, _: ^Random) {
	CELL :: 256
	at :: proc(c: Canvas, i: int, background: Color) {
		restore(c)
		save(c)
		translate(c, f64(i % 4 * CELL), f64(i / 4 * CELL))
		clip_rect(c, 0, 0, CELL, CELL)
		rect(c, background, 0, 0, CELL, CELL)
	}
	save(c)
	// Rice in a sheet of seaweed.
	for name, i in ([?]string{"鮭", "梅"}) {
		at(c, i, 0xf4f1e6ff)
		rect(c, 0x1c2a20ff, 52, 128, 152, 128)
		rect(c, 0xe8743bff if i == 0 else 0xb8305aff, 0, 98, CELL, 48)
		centered(c, name, 128, 122, 44, WHITE)
		centered(c, "手巻おにぎり", 128, 200, 24, CREAM)
	}
	// Crisps.
	for flavor, i in ([?]string{"うすしお", "カレー"}) {
		at(c, 2 + i, 0xe3b52aff if i == 0 else 0xc7501dff)
		rect(c, 0xd9dcdcff, 0, 0, CELL, 14)
		rect(c, 0xd9dcdcff, 0, 242, CELL, 14)
		centered(c, "ポテト", 128, 66, 62, WHITE)
		centered(c, flavor, 128, 120, 40, 0x3d2313ff)
		for x in ([?]f64{70, 128, 186}) {
			fill_color(c, 0xf6d777ff)
			begin_path(c)
			ellipse(c, x, 188 + (x - 128) * .15, 40, 27, x * .01)
			fill(c)
			stroke_color(c, 0xb98a2eff)
			line_width(c, 3)
			stroke(c)
		}
	}
	at(c, 4, 0x57231bff)
	rect(c, 0xc79a48ff, 0, 180, CELL, 10)
	centered(c, "Chocolat", 128, 96, 54, 0xf0cf8aff, family = MINCHO)
	centered(c, "ミルク", 128, 222, 34, CREAM)
	at(c, 5, 0x2ea36fff)
	centered(c, "MINT", 128, 98, 76, WHITE, 900)
	centered(c, "タブレット", 128, 186, 38, 0xe2ffefff)
	// Magazines.
	for title, i in ([?]string{"鉄道の旅", "中央線散歩"}) {
		at(c, 6 + i, 0x85b7d6ff if i == 0 else 0xf0e2c0ff)
		if i == 0 {
			draw_photo(c, .Train, -60, 74, 376, 182)
		} else {
			draw_photo(c, .Ramen, -50, 96, 356, 200)
		}
		rect(c, CREAM, 0, 0, CELL, 74)
		centered(c, title, 128, 38, 46, RED if i == 0 else 0x1d4637ff)
		rect(c, RED, 10, 212, 116, 34)
		centered(c, "特集 高円寺", 68, 230, 18, WHITE)
	}
	at(c, 8, 0xf6efdfff)
	for color, i in ([?]Color{0x78a83eff, 0xf3cf4aff, 0xe59a93ff, 0x78a83eff}) {
		rect(c, color, 0, 70 + f64(i) * 40, CELL, 22)
	}
	rect(c, 0x2c6fb2ff, 66, 0, 124, 58)
	centered(c, "ミックスサンド", 128, 28, 17, WHITE)
	// A boxed lunch.
	at(c, 9, 0x241a17ff)
	rect(c, 0xf5f2e8ff, 12, 14, 118, 228, 10)
	disk(c, 0xc72a35ff, 71, 128, 17)
	rect(c, 0xf0c33fff, 142, 14, 102, 68, 10)
	rect(c, 0xc98247ff, 142, 92, 102, 78, 10)
	rect(c, 0x5d9440ff, 142, 180, 102, 62, 10)
	at(c, 10, 0xc92a1fff)
	rect(c, 0xf7e9c9ff, 0, 84, CELL, 92)
	centered(c, "麺", 128, 131, 84, 0x7a1510ff, 900, MINCHO)
	centered(c, "味噌", 128, 42, 44, CREAM)
	centered(c, "3 分", 128, 214, 38, CREAM)
	at(c, 11, 0xfff7c9ff)
	rect(c, RED, 0, 0, CELL, 66)
	centered(c, "おすすめ", 128, 34, 44, WHITE)
	centered(c, "¥150", 128, 158, 92, RED, 900)
	restore(c)
}

@(private)
fare_machine :: proc(c: Canvas, _: ^Random) {
	rect(c, 0x3b2f0eff, 0, 0, 640, 480)
	rect(c, 0xf0b51eff, 0, 0, 640, 84)
	centered(c, "のりこし精算", 320, 44, 50)
	rect(c, 0xf7f4e8ff, 22, 104, 596, 244, 12)
	centered(c, "きっぷ・IC カードを", 320, 164, 46)
	centered(c, "入れてください", 320, 226, 46)
	centered(c, "Insert your ticket or IC card", 320, 298, 30)
	rect(c, 0xffb52eff, 22, 368, 292, 90, 10)
	centered(c, "チャージ", 168, 414, 42)
	rect(c, 0x3d8fc4ff, 326, 368, 292, 90, 10)
	centered(c, "English", 472, 414, 42, WHITE)
}

@(private)
locker_sign :: proc(c: Canvas, _: ^Random) {
	rect(c, 0x1b4f8cff, 0, 0, 1024, 108)
	rect(c, WHITE, 26, 20, 66, 68, 8)
	rect(c, 0x1b4f8cff, 36, 30, 46, 48, 4)
	rect(c, WHITE, 66, 50, 8, 14)
	centered(c, "コインロッカー", 318, 56, 56, WHITE)
	centered(c, "Coin Lockers", 690, 56, 40, WHITE)
	centered(c, "¥400–", 920, 56, 42, 0xffe06bff)
}

@(private)
locker_numbers :: proc(c: Canvas, _: ^Random) {
	for i in 0 ..< model.LOCKERS {
		x, y := f64(i % model.LOCKER_COLUMNS) * 128, f64(i / model.LOCKER_COLUMNS) * 64
		rect(c, 0xf1f2ecff, x, y, 128, 64)
		centered(c, digits(i + 1), x + 64, y + 34, 50)
	}
}

// One above the other for the two doorways.
@(private)
toilet_sign :: proc(c: Canvas, _: ^Random) {
	HEIGHT :: 401
	for i in 0 ..< 2 {
		y := f64(i) * HEIGHT
		rect(c, 0x20262cff, 0, y, 1024, HEIGHT)
		rect(c, BLUE if i == 0 else RED, 0, y, 300, HEIGHT)
		figure(c, 150, y + 358, 3.1, WHITE, i == 1)
		centered(c, "お手洗い", 660, y + 128, 148, WHITE)
		centered(c, "男性" if i == 0 else "女性", 470, y + 296, 116, WHITE)
		centered(c, "Men" if i == 0 else "Women", 790, y + 296, 96, 0xd5dadcff)
	}
}

// One panel behind each doorway.
@(private)
toilet_doors :: proc(c: Canvas, _: ^Random) {
	for i in 0 ..< 2 {
		x := f64(i) * 320
		rect(c, BLUE if i == 0 else RED, x, 0, 320, 768)
		figure(c, x + 160, 510, 3.6, WHITE, i == 1)
		centered(c, "男性" if i == 0 else "女性", x + 160, 610, 92, WHITE)
		centered(c, "Men" if i == 0 else "Women", x + 160, 700, 54, WHITE)
	}
}

// For those who come down from the platform, and for those who go up to it.
@(private)
ways_out :: proc(c: Canvas, _: ^Random) {
	rect(c, 0x20262cff, 0, 0, 1536, 176)
	centered(c, "←", 66, 82, 120, WHITE)
	centered(c, "売店 ・ 精算機", 330, 66, 66, WHITE)
	centered(c, "Kiosk / Fare Adjustment", 330, 134, 34, WHITE)
	rect(c, 0xffda13ff, 610, 0, 420, 176)
	centered(c, "↑", 674, 86, 120)
	centered(c, "出口", 860, 66, 78)
	centered(c, "Exit", 860, 136, 38)
	centered(c, "きっぷ", 1260, 66, 66, WHITE)
	centered(c, "Tickets", 1260, 134, 34, WHITE)
	centered(c, "→", 1468, 82, 120, WHITE)
}

@(private)
ways_up :: proc(c: Canvas, _: ^Random) {
	rect(c, 0x20262cff, 0, 0, 1536, 176)
	centered(c, "←", 66, 82, 120, WHITE)
	centered(c, "コインロッカー", 340, 66, 62, WHITE)
	centered(c, "Coin Lockers", 340, 134, 34, WHITE)
	rect(c, 0xf15a22ff, 610, 0, 420, 176)
	centered(c, "↑", 674, 86, 120, WHITE)
	centered(c, "3・4 番線", 865, 66, 66, WHITE)
	centered(c, "Platforms", 865, 136, 38, WHITE)
	centered(c, "お手洗い", 1240, 66, 66, WHITE)
	centered(c, "Toilets", 1240, 134, 34, WHITE)
	centered(c, "→", 1468, 82, 120, WHITE)
}

// What the screens show in turn, next to each other.
@(private)
screens :: proc(c: Canvas, _: ^Random) {
	WIDTH, HEIGHT :: 432, 768
	save(c)
	clip_rect(c, 0, 0, WIDTH, HEIGHT)
	fill_linear(c, 0, 0, 0, HEIGHT, {{0, 0x20164cff}, {.45, 0xb0406eff}, {.75, 0xff9a4aff}, {1, 0x3a1830ff}})
	fill_rect(c, 0, 0, WIDTH, HEIGHT)
	disk(c, 0xffe3a1ff, 216, 470, 92)
	for i in 0 ..< 9 {
		height := f64(90 + (i * 53) % 120)
		rect(c, 0x2a1230ff, f64(i) * 50 - 8, HEIGHT - height, 47, height)
		for j in 0 ..< 4 {
			rect(c, 0xffd37aff, f64(i) * 50 + 2 + f64(j % 2) * 18, HEIGHT - height + 18 + f64(j / 2) * 30, 9, 13)
		}
	}
	centered(c, "夕暮れの", 216, 122, 78, WHITE, family = MINCHO)
	centered(c, "高円寺", 216, 226, 108, WHITE, family = MINCHO)
	centered(c, "Kōenji at dusk", 216, 318, 36, 0xffe3c1ff)
	restore(c)

	save(c)
	translate(c, WIDTH, 0)
	clip_rect(c, 0, 0, WIDTH, HEIGHT)
	draw_photo(c, .Train, -210, 236, 880, 420)
	fill_linear(c, 0, 0, 0, HEIGHT, {{0, 0x0b2c4dff}, {.3, 0x0b2c4dff}, {.44, 0x0b2c4d00}, {.72, 0x0b2c4d00}, {.86, 0x0b2c4dff}})
	fill_rect(c, 0, 0, WIDTH, HEIGHT)
	centered(c, "次の休みは、", 216, 92, 56, WHITE)
	centered(c, "列車で。", 216, 172, 80, WHITE)
	centered(c, "週末フリーきっぷ", 216, 690, 42, 0xffdf70ff)
	centered(c, "¥2,670", 216, 738, 34, WHITE)
	restore(c)

	save(c)
	translate(c, 2 * WIDTH, 0)
	rect(c, 0x0d8ba6ff, 0, 0, WIDTH, HEIGHT)
	for i in 0 ..< 26 {
		disk(c, 0xffffff30, f64(i * 97 % WIDTH), f64(i * 173 % HEIGHT), f64(8 + i * 7 % 26))
	}
	rect(c, 0xe8f6fbff, 140, 270, 152, 370, 46)
	rect(c, 0xe8f6fbff, 184, 214, 64, 70, 10)
	rect(c, 0x1469b8ff, 180, 190, 72, 36, 8)
	rect(c, 0x1469b8ff, 140, 390, 152, 140)
	centered(c, "天然水", 216, 460, 46, WHITE)
	centered(c, "駅で、ひといき。", 216, 104, 50, WHITE)
	centered(c, "aqua+", 216, 706, 78, WHITE)
	restore(c)
}
