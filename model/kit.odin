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
}

STONES :: 8
SLEEPERS :: 3

@(private="file")
carvings: [Carving]^Geometry

// Shared, like all that is cast here.
@(private, require_results)
carving :: proc(which: Carving) -> ^Geometry {
	if carvings[Carving.Stone_1] == nil {
		words := #load("kit.bin", []u32)
		take :: proc(words: ^[]u32, $T: typeid, count: int) -> []T {
			size := count * size_of(T) / size_of(u32)
			defer words^ = words[size:]
			return slice.reinterpret([]T, words[:size])
		}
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
		assert(len(words) == 0, "scripts/kit.js saved other parts")
	}
	return carvings[which]
}
