package model

import "core:slice"

// What scripts/kit.js modeled, in its order.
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
}

STONES :: 8
SLEEPERS :: 3

@(private="file")
carvings: [Carving]^Geometry

@(private="file", rodata)
kit := #load("kit.bin", []u32)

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
		for &geometry in carvings {
			vertices, corners := int(words[0]), int(words[1])
			words = words[2:]
			geometry = new_clone(Geometry{
				positions = take(&words, [3]f32, vertices),
				normals   = take(&words, [3]f32, vertices),
				uvs       = take(&words, [2]f32, vertices),
				indices   = take(&words, u32, corners),
			})
		}
		read_letters(words)
	}
	return carvings[which]
}

@(private)
forget_carvings :: proc() {
	carvings = {}
}
