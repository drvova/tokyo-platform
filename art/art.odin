// Draws everything printed on the station: signs, posters, facades, leaves and wear.
package art

import "../model"
import "../web"
import "core:math"
import "core:strconv"
import "core:strings"

@(private)
Random :: model.Random
random :: model.random

@(private)
Picture :: struct {
	width, height: i32,
	draw:          proc(c: Canvas, rand: ^Random), // `rand` is shared with the parts around it.
}

@(private, rodata)
pictures := [model.Artwork]Picture{
	.Boarding_Arrow          = {128, 128, boarding_arrow},
	.Boarding_Mark           = {768, 224, boarding_mark},
	.Exit                    = {1024, 256, exit},
	.Platform_End            = {512, 256, platform_end},
	.Return_Ticket           = {640, 320, return_ticket},
	.Dropped_Ticket          = {320, 170, dropped_ticket},
	.Column_Band             = {512, 256, column_band},
	.Column_Number           = {128, 168, column_number},
	.Koenji_Local            = {768, 260, koenji_local},
	.Local_Line              = {1088, 350, local_line},
	.Name_West               = {1840, 572, proc(c: Canvas, _: ^Random) {station_name(c, true)}},
	.Name_East               = {1840, 572, proc(c: Canvas, _: ^Random) {station_name(c, false)}},
	.Line_To_Tachikawa       = {1536, 430, proc(c: Canvas, _: ^Random) {destination(c, true)}},
	.Line_To_Tokyo           = {1536, 430, proc(c: Canvas, _: ^Random) {destination(c, false)}},
	.Departures_To_Tachikawa = {1536, 428, proc(c: Canvas, _: ^Random) {departures(c, true)}},
	.Departures_To_Tokyo     = {1536, 428, proc(c: Canvas, _: ^Random) {departures(c, false)}},
	.Way_Out                 = {1280, 357, way_out},
	.Column_Name             = {192, 1024, column_name},
	.Emergency_Stop          = {400, 257, emergency_stop},
	.Clock_Dial              = {512, 512, clock_dial},
	.Signal_Numbers          = {192 * len(SIGNAL_NUMBERS), 156, signal_numbers},
	.Drink_Labels            = {2048, 1536, drink_labels},
	.Prices_Cold             = {1550, 51, proc(c: Canvas, _: ^Random) {prices(c, false)}},
	.Prices_Hot              = {1550, 51, proc(c: Canvas, _: ^Random) {prices(c, true)}},
	.Ic_Reader               = {288, 381, ic_reader},
	.Vending_Logo            = {731, 105, vending_logo},
	.Water_Advert            = {850, 300, water_advert},
	.Vending_Info            = {412, 400, vending_info},
	.Recycling_Kinds         = {620, 107, recycling_kinds},
	.Coffee_Advert           = {680, 816, coffee_advert},
	.Recycling_Mark          = {400, 410, recycling_mark},
	.Poster_Journey          = {800, 1100, poster_journey},
	.Poster_Noodles          = {800, 1100, poster_noodles},
	.Poster_Festival         = {800, 1100, poster_festival},
	.Poster_Fares            = {800, 1100, poster_fares},
	.Newspaper               = {480, 680, newspaper},
	.Gate_Glass              = {768, 576, gate_glass},
	.Gate_Numbers            = {1536, 1344, gate_numbers},
	.Gate_Notice             = {768, 200, gate_notice},
	.Gate_Hands_Off          = {384, 432, gate_hands_off},
	.Gate_Panel_24           = {320, 640, proc(c: Canvas, _: ^Random) {gate_panel(c, 24)}},
	.Gate_Panel_573          = {320, 640, proc(c: Canvas, _: ^Random) {gate_panel(c, 573)}},
	.Gate_Panel_4612         = {320, 640, proc(c: Canvas, _: ^Random) {gate_panel(c, 4612)}},
	.Gate_Release            = {320, 304, gate_release},
	.Gate_Steel              = {768, 384, gate_steel},
	.Facades                 = {2048, 2048, proc(c: Canvas, _: ^Random) {facades(c, .Color)}},
	.Facade_Surfaces         = {1024, 1024, proc(c: Canvas, _: ^Random) {facades(c, .Surface)}},
	.Facade_Lights           = {1024, 1024, proc(c: Canvas, _: ^Random) {facades(c, .Light)}},
	.Billboards              = {2048, 1536, billboards},
	.Projecting_Signs        = {1536, 512, projecting_signs},
	.High_Rise_1             = {768, 1024, proc(c: Canvas, rand: ^Random) {high_rise(c, rand, 1)}},
	.High_Rise_4             = {768, 1024, proc(c: Canvas, rand: ^Random) {high_rise(c, rand, 4)}},
	.High_Rise_5             = {768, 1024, proc(c: Canvas, rand: ^Random) {high_rise(c, rand, 5)}},
	.High_Rise_6             = {768, 1024, proc(c: Canvas, rand: ^Random) {high_rise(c, rand, 6)}},
	.Air_Conditioner         = {240, 164, air_conditioner},
	.Tree_Crown              = {512, 512, tree_crown},
	.Viaduct_Notice          = {256, 128, viaduct_notice},
	.Arch_Koenji             = {1024, 224, proc(c: Canvas, _: ^Random) {arch_letters(c, "高円寺", 0xcb501fff)}},
	.Arch_Junjo              = {1024, 224, proc(c: Canvas, _: ^Random) {arch_letters(c, "純情商店街", 0x0085a8ff)}},
	.Train_Destination       = {800, 140, train_destination},
	.Train_Notice            = {256, 160, train_notice},
	.Train_Number            = {256, 88, train_number},
	.Car_1                   = {128, 128, proc(c: Canvas, _: ^Random) {car_number(c, "1")}},
	.Car_2                   = {128, 128, proc(c: Canvas, _: ^Random) {car_number(c, "2")}},
	.Car_3                   = {128, 128, proc(c: Canvas, _: ^Random) {car_number(c, "3")}},
	.Car_4                   = {128, 128, proc(c: Canvas, _: ^Random) {car_number(c, "4")}},
	.Car_5                   = {128, 128, proc(c: Canvas, _: ^Random) {car_number(c, "5")}},
	.Car_6                   = {128, 128, proc(c: Canvas, _: ^Random) {car_number(c, "6")}},
	.Car_7                   = {128, 128, proc(c: Canvas, _: ^Random) {car_number(c, "7")}},
	.Car_8                   = {128, 128, proc(c: Canvas, _: ^Random) {car_number(c, "8")}},
	.Car_9                   = {128, 128, proc(c: Canvas, _: ^Random) {car_number(c, "9")}},
	.Car_10                  = {128, 128, proc(c: Canvas, _: ^Random) {car_number(c, "10")}},
	.Car_11                  = {128, 128, proc(c: Canvas, _: ^Random) {car_number(c, "11")}},
	.Car_12                  = {128, 128, proc(c: Canvas, _: ^Random) {car_number(c, "12")}},
	.Wreck_Badge             = {640, 118, wreck_badge},
	.Foliage                 = {1024, 1024, proc(c: Canvas, _: ^Random) {draw_photo(c, .Foliage, 0, 0, 1024, 1024)}},
	.Leaf_Sprays             = {1536, 1536, proc(c: Canvas, _: ^Random) {draw_photo(c, .Sprays, 0, 0, 1536, 1536)}},
	.Ticket_Gates            = {1280, 256, ticket_gates},
	.To_Platforms            = {1536, 320, to_platforms},
	.Ticket_Machine          = {640, 480, ticket_machine},
	.Shop_Sign               = {1536, 144, shop_sign},
	.Shop_Goods              = {1024, 768, shop_goods},
	.Fare_Machine            = {640, 480, fare_machine},
	.Locker_Sign             = {1024, 108, locker_sign},
	.Locker_Numbers          = {128 * model.LOCKER_COLUMNS, 64 * model.LOCKERS / model.LOCKER_COLUMNS, locker_numbers},
	.Toilet_Sign             = {1024, 802, toilet_sign},
	.Toilet_Doors            = {640, 768, toilet_doors},
	.Ways_Out                = {1536, 176, ways_out},
	.Ways_Up                 = {1536, 176, ways_up},
	.Screens                 = {432 * model.SLIDES, 768, screens},
}

// The large letters of these are made of solid material too.
@(private="file")
RAISED :: bit_set[model.Artwork; u128]{
	.Exit, .Platform_End, .Koenji_Local, .Local_Line, .Name_West, .Name_East, .Line_To_Tachikawa, .Line_To_Tokyo,
	.Way_Out, .Column_Name, .Emergency_Stop, .Clock_Dial, .Ticket_Gates, .To_Platforms,
	.Poster_Journey, .Poster_Noodles, .Poster_Festival, .Poster_Fares,
	.Billboards, .Projecting_Signs, .Arch_Koenji, .Arch_Junjo,
	.Shop_Sign, .Toilet_Sign, .Locker_Sign,
}

// For the model to draw with.
PAINTER :: model.Painter{paint, new_sheet, place, raised_letters}

// Draw on a new canvas, continuing with the generator of the parts around the picture.
@(require_results)
paint :: proc(artwork: model.Artwork, seed: ^model.Random) -> (id: model.Picture_Id, size: [2]i32) {
	picture := pictures[artwork]
	c := new_canvas(picture.width, picture.height)
	if artwork in RAISED {
		prints[c] = {}
	}
	picture.draw(c, seed)
	return c, {picture.width, picture.height}
}

// Copy RGBA rows of a picture, from the top.
@(require_results)
read :: proc(picture: model.Picture_Id) -> []byte {
	return read_canvas(picture)
}

// Free every picture.
forget :: proc() {
	for c in contexts {
		web.drop(c)
	}
	delete(contexts)
	contexts = nil
	for _, letters in prints {
		delete(letters)
	}
	delete(prints)
	prints = nil
}

@(private="file")
new_sheet :: proc(size: [2]i32) -> model.Picture_Id {
	return new_canvas(size.x, size.y)
}

@(private="file")
place :: proc(sheet, picture: model.Picture_Id, at, size: [2]i32, margin: i32) {
	draw_canvas(sheet, picture, 0, 0, size.x, size.y, at.x, at.y, size.x, size.y)
	// The border around it, from the outermost pixels.
	far := at + size
	last := size - 1
	draw_canvas(sheet, picture, 0, 0, size.x, 1, at.x, at.y - margin, size.x, margin)
	draw_canvas(sheet, picture, 0, last.y, size.x, 1, at.x, far.y, size.x, margin)
	draw_canvas(sheet, picture, 0, 0, 1, size.y, at.x - margin, at.y, margin, size.y)
	draw_canvas(sheet, picture, last.x, 0, 1, size.y, far.x, at.y, margin, size.y)
	draw_canvas(sheet, picture, 0, 0, 1, 1, at.x - margin, at.y - margin, margin, margin)
	draw_canvas(sheet, picture, last.x, 0, 1, 1, far.x, at.y - margin, margin, margin)
	draw_canvas(sheet, picture, 0, last.y, 1, 1, at.x - margin, far.y, margin, margin)
	draw_canvas(sheet, picture, last.x, last.y, 1, 1, far.x, far.y, margin, margin)
}

@(private)
INK :: Color(0x121820ff)
@(private)
ORANGE :: Color(0xf06415ff)
@(private)
WHITE :: Color(0xfafbf3ff)

@(private)
GOTHIC :: `Arial, "BIZ UDGothic", Meiryo, sans-serif`
@(private)
YU_GOTHIC :: `"Yu Gothic", sans-serif`
@(private)
MINCHO :: `"Yu Mincho", "Hiragino Mincho ProN", "MS Mincho", serif`

@(private)
BOLD :: 700

// `color` with an opacity from 0 to 1.
@(private, require_results)
fade :: proc(color: Color, opacity: f64) -> Color {
	return color &~ 0xff | Color(opacity * 255 + .5)
}

@(private)
rect :: proc(c: Canvas, color: Color, x, y, width, height: f64, radius := 0.0) {
	fill_color(c, color)
	if radius == 0 {
		fill_rect(c, x, y, width, height)
	} else {
		begin_path(c)
		round_rect(c, x, y, width, height, radius)
		fill(c)
	}
}

@(private)
disk :: proc(c: Canvas, color: Color, x, y, radius: f64) {
	fill_color(c, color)
	begin_path(c)
	arc(c, x, y, radius, 0, math.TAU)
	fill(c)
}

// Around a point.
@(private)
centered :: proc(c: Canvas, words: string, x, y, size: f64, color := INK, weight: i32 = BOLD, family: string = GOTHIC) {
	fill_color(c, color)
	align(c, .Center, .Middle)
	font(c, weight, size, family)
	text(c, words, x, y)
}

// From the left end of the line that the characters stand on.
@(private)
printed :: proc(c: Canvas, words: string, x, y, size: f64, color: Color, weight: i32 = BOLD, family: string = YU_GOTHIC) {
	fill_color(c, color)
	font(c, weight, size, family)
	text(c, words, x, y)
}

// One string for each.
@(private, require_results)
characters :: proc(word: string) -> []string {
	return strings.split(word, "", context.temp_allocator)
}

@(private, require_results)
digits :: proc(number: int) -> string {
	return strconv.write_int(make([]byte, 20, context.temp_allocator), i64(number), 10)
}
