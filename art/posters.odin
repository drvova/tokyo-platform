package art

import "core:math"

// Folds and fibres over a finished poster.
@(private="file")
paper :: proc(c: Canvas) {
	seed := Random(207)
	rand := &seed
	folds: [32]Stop
	for &fold, i in folds {
		fold = {f64(i) / f64(len(folds) - 1), 0xffffff1b if i % 7 == 0 else 0x2818050c}
	}
	fill_linear(c, 0, 40, 792, 0, folds[:])
	fill_rect(c, 0, 0, 800, 1100)
	for i in 0 ..< 7000 {
		color: Color = 0xffffff35 if i % 3 == 0 else 0x301a1018
		rect(c, color, random(rand) * 790, random(rand) * 1100, random(rand) * 2 + 1, 1)
	}
}

@(private="file")
vertical :: proc(c: Canvas, words: string, x, y, size: f64, color: Color) {
	for character, i in characters(words) {
		centered(c, character, x, y + f64(i) * size * 1.12, size, color, family = MINCHO)
	}
}

@(private)
poster_journey :: proc(c: Canvas, _: ^Random) {
	rect(c, 0xf9f4e9ff, 0, 0, 800, 1100)
	draw_photo(c, .Train, 0, 0, 800, 544)
	centered(c, "旅は、つづく。", 342, 102, 74, WHITE, 600, MINCHO)
	centered(c, "あの頃の、あの列車。", 351, 655, 62, 0x142444ff, family = MINCHO)
	centered(c, "写真でめぐる   0 系新幹線の記憶", 339, 754, 38, 0x112243ff)
	rect(c, ORANGE, 67, 804, 665, 4)
	centered(c, "鉄道写真展", 200, 880, 48)
	centered(c, "中央ギャラリー  企画展示室", 563, 875, 26)
	centered(c, "10:00–18:00   月曜休館   入場無料", 396, 956, 34)
	centered(c, "R A I L W A Y   P H O T O   E X H I B I T I O N", 396, 1040, 26, 0x1c5889ff)
	paper(c)
}

@(private)
poster_noodles :: proc(c: Canvas, _: ^Random) {
	rect(c, 0x241c1bff, 0, 0, 800, 1100)
	draw_photo(c, .Ramen, -237, 229, 1333, 751)
	fill_linear(c, 0, 90, 0, 1000, {{.14, 0x241c1bff}, {.36, 0x241c1b00}, {.77, 0x241c1b00}, {.98, 0x241c1bff}})
	fill_rect(c, 0, 90, 800, 910)
	centered(c, "最後の一滴まで。", 402, 153, 88, WHITE, family = MINCHO)
	rect(c, 0xc32815ff, 639, 323, 98, 435)
	vertical(c, "旨辛味噌", 687, 425, 64, WHITE)
	centered(c, "麺処　杉の家", 329, 924, 78, WHITE, family = MINCHO)
	centered(c, "高円寺駅南口より徒歩１分", 311, 1028, 34, WHITE)
	centered(c, "年中無休", 670, 1028, 30, 0xffc756ff)
	paper(c)
}

@(private)
poster_festival :: proc(c: Canvas, _: ^Random) {
	BLUE :: 0x113462ff
	RED :: 0xeb4417ff
	rect(c, 0xf9e9ceff, 0, 0, 800, 1100)
	// Lanterns.
	for x in ([?]f64{87, 226, 350, 462, 591, 735}) {
		y := 230 + 70 * math.sin(x * 2)
		rect(c, BLUE, x - 6, 0, 12, y)
		rect(c, INK, x - 48, y - 137, 96, 279)
		rect(c, RED, x - 61, y - 116, 122, 234, 53)
		for i in -8 ..= 8 {
			rect(c, 0x712a224c, x - 51, y + f64(i) * 13, 102, 3)
		}
		vertical(c, "高円寺", x, y - 52, 45, 0xffebc5ff)
	}
	centered(c, "TOKYO  KOENJI  AWA-ODORI", 400, 442, 38, BLUE)
	centered(c, "東京 高円寺", 400, 565, 121, BLUE, family = MINCHO)
	centered(c, "阿波おどり", 400, 731, 141, RED, family = MINCHO)
	rect(c, BLUE, 0, 843, 800, 257)
	centered(c, "8.29 土  ‒  30 日", 400, 931, 85, WHITE)
	centered(c, "午後５時から８時　高円寺駅周辺", 400, 1028, 34, WHITE)
	paper(c)
}

@(private="file")
Line :: struct {
	color: Color,
	bends: [][2]f64,
}

@(private="file", rodata)
lines := [?]Line{
	{ORANGE, {{0, 380}, {420, 380}, {492, 452}, {642, 452}, {687, 407}, {687, 256}}},
	{0xf8bf04ff, {{0, 394}, {412, 394}, {484, 466}, {760, 466}, {800, 426}}},
	{0x569ecbff, {{555, 100}, {555, 194}, {662, 301}, {662, 716}, {780, 834}, {780, 931}}},
	{0x57a347ff, {{368, 370}, {368, 602}, {461, 695}, {648, 695}, {648, 306}, {539, 197}, {442, 197}, {368, 271}, {368, 370}}},
	{0xe34842ff, {{800, 250}, {734, 250}, {585, 399}, {505, 399}, {473, 367}, {301, 367}, {280, 388}, {280, 597}}},
	{0x19549dff, {{0, 725}, {155, 725}, {326, 554}, {504, 554}, {615, 443}, {615, 223}, {727, 111}}},
	{0xbe5199ff, {{0, 809}, {138, 809}, {301, 646}, {457, 646}, {740, 363}, {800, 363}}},
	{0x8856b3ff, {{260, 922}, {260, 867}, {557, 570}, {675, 570}, {769, 664}, {800, 664}}},
	{0x066961ff, {{162, 94}, {162, 155}, {700, 693}, {700, 926}}},
	{0xec8121ff, {{0, 288}, {260, 288}, {443, 105}}},
	{0x66ac96ff, {{0, 553}, {211, 553}, {531, 233}, {800, 233}}},
	{0x9e493bff, {{112, 96}, {112, 505}, {0, 617}}},
	{0xddba83ff, {{56, 925}, {220, 761}, {493, 761}, {619, 887}, {800, 887}}},
	{0x2486a5ff, {{0, 199}, {268, 199}, {382, 313}, {610, 313}, {800, 123}}},
}

@(private="file")
Station :: struct {
	name: string,
	x, y: f64,
}

@(private="file", rodata)
stations := [?]Station{
	{"新宿", 368, 393}, {"渋谷", 395, 642}, {"中野", 268, 379}, {"吉祥寺", 84, 378}, {"秋葉原", 665, 451},
	{"東京", 662, 576}, {"池袋", 404, 236}, {"上野", 650, 288}, {"品川", 611, 697}, {"原宿", 367, 569},
	{"横浜", 292, 826}, {"大崎", 497, 696}, {"飯田橋", 541, 397}, {"大塚", 474, 195}, {"阿佐ケ谷", 144, 381},
}

@(private)
poster_fares :: proc(c: Canvas, _: ^Random) {
	BLUE :: 0x172f54ff
	RED :: 0xd1212cff
	rect(c, WHITE, 0, 0, 800, 1100)
	rect(c, BLUE, 0, 0, 800, 94)
	centered(c, "首都圏  鉄道路線図", 238, 49, 44, WHITE)
	centered(c, "Tokyo Railway Network", 615, 48, 26, WHITE)
	for line in lines {
		begin_path(c)
		move_to(c, line.bends[0].x, line.bends[0].y)
		for bend in line.bends[1:] {
			line_to(c, bend.x, bend.y)
		}
		stroke_color(c, line.color)
		line_width(c, 8)
		stroke(c)
		for bend, i in line.bends[1:] {
			from := line.bends[i]
			along := bend - from
			stops := math.ceil(math.hypot(along.x, along.y) / 50)
			for j := 0.0; j < stops; j += 1 {
				x, y := from.x + along.x * j / stops, from.y + along.y * j / stops
				rect(c, INK, x - 6, y - 6, 12, 12, 5)
				rect(c, WHITE, x - 4, y - 4, 8, 8, 4)
			}
		}
	}
	for station in stations {
		rect(c, WHITE, station.x - 37, station.y - 16, 74, 30, 3)
		centered(c, station.name, station.x, station.y, 18)
	}
	rect(c, RED, 158, 302, 118, 49, 9)
	centered(c, "高円寺", 217, 326, 31, WHITE)
	rect(c, RED, 211, 339, 12, 45)
	rect(c, BLUE, 0, 935, 800, 165)
	centered(c, "中央線  快速", 173, 991, 36, WHITE)
	centered(c, "のりかえ案内    Transfer Guide", 536, 989, 28, WHITE)
	centered(c, "中央・総武線（各駅停車）は１・２番線です", 387, 1052, 24, WHITE)
	paper(c)
}

@(private)
newspaper :: proc(c: Canvas, _: ^Random) {
	rect(c, 0xcec7b3ff, 0, 0, 480, 680)
	centered(c, "中 央 日 報", 242, 64, 73, family = MINCHO)
	rect(c, INK, 18, 119, 444, 3)
	centered(c, "夕刊   文化・芸能      東京版", 239, 148, 23)
	rect(c, INK, 18, 172, 444, 6)
	rect(c, 0x75838aff, 32, 195, 197, 133)
	rect(c, 0x333837ff, 32, 275, 197, 53)
	seed := Random(275)
	rand := &seed
	for i in 0 ..< 32 {
		height := random(rand) * 80
		rect(c, 0x656560ff if i % 2 == 0 else 0x323736ff, f64(33 + i * 6), 289 - height, 8, height)
	}
	for character, i in characters("商店街に夏の足音") {
		centered(c, character, 398, f64(234 + i * 53), 51, family = MINCHO)
	}
	// Columns of text, around the picture.
	for x := 24.0; x < 338; x += 20 {
		for y: f64 = 356 if x < 230 else 204; y < 645; y += 15 {
			if random(rand) > .1 {
				rect(c, 0x504a40ff, x, y, 12, random(rand) * 6 + 4)
			}
		}
	}
}
