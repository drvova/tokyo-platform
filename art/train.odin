package art

import "core:math"

@(private)
train_destination :: proc(c: Canvas, _: ^Random) {
	rect(c, 0x0b1010ff, 0, 0, 800, 140)
	rect(c, 0xce4611ff, 11, 10, 284, 120)
	centered(c, "快 速", 152, 62, 75, 0xffffffff)
	centered(c, "Rapid", 151, 112, 30, 0xffffffff)
	centered(c, "東　京", 550, 58, 85, 0xfff2c9ff)
	centered(c, "Tokyo", 544, 114, 38, 0xffedccff)
	for x := 0.0; x < 800; x += 4 {
		rect(c, 0x0403028c, x, 0, 1, 140)
	}
	for y := 0.0; y < 140; y += 4 {
		rect(c, 0x04030277, 0, y, 800, 1)
	}
}

@(private)
train_notice :: proc(c: Canvas, _: ^Random) {
	IVORY :: 0xfffaf2ff
	rect(c, IVORY, 0, 0, 256, 160)
	rect(c, 0x2c576dff, 0, 0, 256, 60)
	centered(c, "優先席", 128, 33, 47, IVORY)
	centered(c, "Priority Seats", 128, 83, 26)
	for i in 0 ..< 4 {
		x := f64(i) * 57
		rect(c, 0x245470ff, 18 + x, 105, 49, 49, 7)
		centered(c, "♿", 42 + x, 132, 31, 0xffffffff)
	}
}

@(private)
train_number :: proc(c: Canvas, _: ^Random) {
	rect(c, 0x111517ff, 0, 0, 256, 88)
	centered(c, "1718 T", 128, 45, 62, 0xfc7d32ff)
}

@(private)
car_number :: proc(c: Canvas, number: string) {
	rect(c, 0x383f42ff, 0, 0, 128, 128)
	centered(c, number, 64, 66, 95, 0xfffff8ff)
}

// Of the train that rusts on the tracks of 2126.
@(private)
wreck_badge :: proc(c: Canvas, rand: ^Random) {
	rect(c, 0x242320ff, 0, 0, 640, 118)
	centered(c, "クハ E233 - 27", 320, 58, 78, 0xc3b692ff)
	for i in 0 ..< 1772 {
		color: Color = 0x73402279 if i % 2 == 0 else 0x271d1b98
		rect(c, color, random(rand) * 640, random(rand) * 118, math.pow(random(rand), 4) * 18, random(rand) * 9)
	}
}
