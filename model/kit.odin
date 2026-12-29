package model

import "core:slice"

// What scripts/kit.js modeled, in its order, followed by the parts of scripts/fittings.mjs in theirs.
@(private)
Carving :: enum {
	Stone_1,
	Stone_2,
	Stone_3,
	Stone_4,
	Stone_5,
	Stone_6,
	Stone_7,
	Stone_8,
	Sleeper_1,
	Sleeper_2,
	Sleeper_3,
	// Bays of buildings, a unit square of wall with a window.
	Doors,
	Low_Doors,
	Office,
	Bathroom,
	Shutter,
	Low_Shutter,
	// With only what shows of them from the platform.
	Far_Doors,
	Far_Low_Doors,
	Far_Office,
	Far_Bathroom,
	// Whole buildings, a unit cube, for the pictures of `high_rise` in art/city.odin.
	Tower,
	Ribbon_Tower, // Its windows go all the way around.
	// Posters whose print stands out, a unit square and as high as they are in meters.
	Journey,
	Noodles,
	Festival,
	Fares,
	// Corrugated sheets of the roof, for a box of the same scale.
	Roofing,
	Short_Roofing,
	// Of the train, in meters and facing +z.
	Car_Side, // From the floor of the car. The others are around their own middle, but for the nose.
	Car_Door, // One leaf.
	Door_Gasket,
	Window_Gasket,
	Nose,
	// From here on by scripts/fittings.mjs, in meters. Of the benches.
	Leg,
	Foot,
	Anchor,
	Bracket,
	Rear_Arm,
	Front_Arm,
	Pad,
	Bolt,
	Seat,
	// Of the ticket gates.
	Gate_Body,
	Gate_Plinth,
	Gate_Top,
	Flap, // Goes along +x.
	// Holds a rail in front of a wall at +x.
	Rail_Bracket,
	Button,
	Button_Ring,
	Handle,
	Clock_Case,
	Clock_Rim,
	// Of the machines, with what they are around left open.
	Dial,
	Lever,
	Cup,
	Tray,
	Screen,
	Bin_Rim,
	// Of the concourse's ceiling.
	Speaker,
	Dome_Base,
	// Of the train. Those of a whole car, up to `Aircon`, are at its middle and as high as they are there.
	Wheelset, // Around its axle.
	Bogie_Side,
	Air_Spring,
	Under_Case, // Around its own middle.
	Roof_Shell,
	Aircon,
	Pan_Head,
	Gangway,
	Long_Seat,
	Strap, // Hangs from above, with the top of its ring at the origin.
	Door_Lamp,
	Skirt,
	Coupler,
	Headlight,
	Wiper, // The one at +x, turning around the origin.
	// Of the track and what stands beside it, in meters.
	Rail, // All of it, standing on the origin.
	Rail_Head, // What the wheels keep bright, on top of it.
	Fishplate, // Both of a joint, with the web of the rail between them.
	Rail_Seat,
	Rail_Clips, // Both of a seat, and around the same origin.
	Beacon,
	Track_Box,
	Insulator, // It and the next stand on the origin.
	Line_Post,
	Pole_Band,
	Pole_Cabinet, // Its door faces +x.
	Signal_Head,
	// Under the canopy.
	Lamp_Housing, // The origin is at the rim of the reflector.
	Post_Shoe,
	Cabinet_Door,
	Guard, // Of the train, that keeps things from under its wheels.
	// Of the doors along the platform, and a poster on the wall.
	Leaf_Frame,
	Leaf_Gasket,
	Hatch,
	Panel_Cap,
	Cabinet_Cap,
	Poster_Frame, // Its back is at the origin.
	// Of the stands with posters, the stairs, signs and the concourse.
	Display_Post,
	Display_Foot,
	Display_Frame,
	Display_Crown,
	Stair_Post, // It stands on the origin.
	Parapet_Panel,
	Collar,
	Batten, // Hangs from the origin.
	Exit_Frame,
	// Of the city.
	Water_Tank, // It stands on the origin.
	Roof_Unit,
	Transformer, // It stands on the origin.
	Street_Lamp, // It reaches out along -x.
	// More of the canopy, the machines, the walls and the city.
	Rafter,
	Splice,
	Brace,
	Beam_End,
	Pipe_Clip,
	Drink_Button,
	Coping,
	Pipe_Post,
	Wall_Unit,
	Antenna, // It stands on the origin.
	Roof_Door,
	Slot,
	Reader,
	Pan_Base,
	// Bodies of the machines, and longer parts.
	Machine_Body,
	Machine_Header,
	Flap_Frame,
	Bin_Body,
	Tray_Side, // Opens to +x.
	Gutter, // Two meters of it, that face +x.
	Truss_Chord,
	Pole_Foot,
	Truss_Head,
	Board_Lamp,
	Cross_Arm,
	Pole_Box,
	Lantern_Cap,
	Lantern_Glass,
	Arch_Pier,
	Stop_Housing,
	Nosing,
	Parapet_Cap,
	Exit_Case,
	End_Post, // It stands on the origin.
	Ticket_Body,
	Ticket_Shelf,
	Fence_Bar,
	Lens_Hood, // Its back is at the origin.
	Ladder,
	Relay_Case,
	Cable_Box,
	Pipe_Hanger, // It hangs from its end at -x.
	Corner_Guard,
	Curb,
	// One meter along x, to be stretched that way alone.
	Balcony_Slab,
	Balcony_Wall,
	Balcony_Rail,
	Balcony_Post, // As it is.
	Parapet,
	Roof_Trim,
	Story_Band,
	Window_Trim,
	// One meter high, to be stretched upward alone. That is also how decay shortens them.
	Sign_Case,
	Office_Rib,
	// Drinks on a shelf, that stand on the origin, and more of the machines.
	Bottle,
	Bottle_Cap,
	Can,
	Pay_Panel,
	Bill_Slot,
	Lock, // Its back is at the origin.
	Bin_Front,
	Bin_Well, // It goes back from the origin.
	Clock_Glass, // Domed, over the hands. Its edge is at the origin.
	// Of the kiosk and the lockers.
	Doughnut,
	Locker_Door,
	Shop_Shelf, // The backs of what lies along a wall are at the origin.
	Cooler_Body,
	Cooler_Grille,
	Cooler_Shelf,
	Pastry_Case, // It stands on the origin.
	Snack_Tray,
	Till_Base,
	Till_Stand,
	Till_Screen,
	Counter_Top,
	Counter_Slat,
	Magazine_Rack,
	Noodle_Cup,
	Lunch_Box,
	Snack_Box, // Its front is at the origin.
	Shutter_Rail,
	Fascia,
	Locker_Case,
	Locker_Crown,
	Key_Tag,
	Screen_Case,
	// Of the toilets.
	Stall_Wall,
	Stall_Post,
	Stall_Door,
	Stall_Foot,
	Toilet_Pan,
	Toilet_Seat,
	Toilet_Lid,
	Toilet_Tank,
	Tank_Spout,
	Washlet,
	Washlet_Panel,
	Paper_Holder,
	Paper_Roll,
	Urinal,
	Sensor_Plate,
	Urinal_Screen,
	Vanity,
	Tap,
	Soap,
	Hand_Dryer,
	Baby_Table,
	Waste_Bin,
	Mirror_Frame,
	Doorway,
	Toilet_Sign_Case,
}

STONES :: 8
SLEEPERS :: 3

@(private="file")
carvings: [Carving]^Geometry

@(private="file", rodata)
kit := #load("kit.bin", []u32)

@(private="file", rodata)
fittings := #load("fittings.bin", []u32)

@(private)
take :: proc(words: ^[]u32, $T: typeid, count: int) -> []T {
	size := (count * size_of(T) + size_of(u32) - 1) / size_of(u32)
	defer words^ = words[size:]
	return slice.reinterpret([]T, words[:size])[:count]
}

// Shared, like all that is cast here.
@(private, require_results)
carving :: proc(which: Carving) -> ^Geometry {
	if carvings[Carving.Stone_1] == nil {
		words := kit
		for &geometry, part in carvings {
			if part == .Leg {
				read_letters(words)
				words = fittings
			}
			vertices, corners := int(words[0]), int(words[1])
			words = words[2:]
			geometry = new_clone(Geometry{
				positions = take(&words, [3]f32, vertices),
				normals   = take(&words, [3]f32, vertices),
				uvs       = take(&words, [2]f32, vertices),
				indices   = take(&words, u32, corners),
			})
		}
	}
	return carvings[which]
}

@(private)
forget_carvings :: proc() {
	carvings = {}
}
