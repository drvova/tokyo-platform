package model

// What the parts have printed on them. art/ draws it.
Artwork :: enum {
	Boarding_Arrow,
	Boarding_Mark,
	Exit,
	Platform_End,
	Return_Ticket, // Only floats through the station during the eclipse.
	Dropped_Ticket,
	Column_Band,
	Column_Number,
	Koenji_Local,
	Local_Line,
	Name_West,
	Name_East,
	Line_To_Tachikawa,
	Line_To_Tokyo,
	Departures_To_Tachikawa,
	Departures_To_Tokyo,
	Way_Out,
	Column_Name,
	Emergency_Stop,
	Clock_Dial,
	Signal_Numbers,
	Drink_Labels,
	Prices_Cold,
	Prices_Hot,
	Ic_Reader,
	Vending_Logo,
	Water_Advert,
	Vending_Info,
	Recycling_Kinds,
	Coffee_Advert,
	Recycling_Mark,
	Poster_Journey,
	Poster_Noodles,
	Poster_Festival,
	Poster_Fares,
	Newspaper,
	Gate_Glass,
	Gate_Numbers,
	Gate_Notice,
	Gate_Hands_Off,
	Gate_Panel_24,
	Gate_Panel_573,
	Gate_Panel_4612,
	Gate_Release,
	Gate_Steel,
	Facades,
	Facade_Surfaces,
	Facade_Lights,
	Billboards,
	Projecting_Signs,
	High_Rise_1,
	High_Rise_4,
	High_Rise_5,
	High_Rise_6,
	Air_Conditioner,
	Tree_Crown,
	Viaduct_Notice,
	Arch_Koenji,
	Arch_Junjo,
	Train_Destination,
	Train_Notice,
	Train_Number,
	Car_1, // The cars of the train are in order.
	Car_2,
	Car_3,
	Car_4,
	Car_5,
	Car_6,
	Car_7,
	Car_8,
	Car_9,
	Car_10,
	Car_11,
	Car_12,
	Wreck_Badge,
	Foliage,
	Leaf_Sprays,
	Ticket_Gates,
	To_Platforms,
	Ticket_Machine,
	Shop_Sign,
	Shop_Goods,
	Fare_Machine,
	Locker_Sign,
	Locker_Numbers,
	Toilet_Sign,
	Toilet_Doors,
	Ways_Out,
	Ways_Up,
	Screens,
}

// The columns and doors of the lockers in the concourse, which are numbered.
LOCKER_COLUMNS :: 5
LOCKERS :: 20
// How many pictures its screens show in turn.
SLIDES :: 3

// Who draws the pictures. Tests do without a page to draw on.
Painter :: struct {
	paint:     proc(artwork: Artwork, seed: ^Random) -> (id: Picture_Id, size: [2]i32),
	new_sheet: proc(size: [2]i32) -> Picture_Id,
	// Copy a picture to `at` on a sheet, and repeat its border around it.
	place:     proc(sheet, picture: Picture_Id, at, size: [2]i32, margin: i32),
	// Which letters of a picture stand out of it.
	prints:    proc(picture: Picture_Id) -> []Print,
}

// Set these before building anything.
painter: Painter
// The width and height of the sheets that signs are gathered on. The default holds two
// signs of 2048 pixels side by side.
atlas_size := 4160
