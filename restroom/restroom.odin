// What works in the toilets on either side of the stairs, in meters. The model is built to it, the
// player uses it, and the renderer lets the water run from it.
package restroom

import "../stairs"

// Across, the rooms run from the wall of the stairs to that of the concourse.
NEAR :: 1.15
FAR  :: 3.7

// Behind the front of a room.
MENS_VANITY   :: 2.12
WOMENS_VANITY :: 2.7
MENS_STALLS   :: 2.93
WOMENS_STALLS :: 1.93
URINALS       :: 2.55
// From the middle of a vanity to each of its two basins.
BASIN        :: .37
STALL        :: 1.0
URINAL_PITCH :: .8

Kind :: enum {
	Tap,
	Toilet,
	Urinal,
}

Fixture :: struct {
	kind:   Kind,
	room:   f64, // -1 for the men's, 1 for the women's, as along X.
	z:      f64, // Behind the front of the room.
	is_far: bool, // On the wall across from the stairs.
}

@(rodata)
fixtures := [?]Fixture{
	{.Tap, -1, MENS_VANITY - BASIN, false},
	{.Tap, -1, MENS_VANITY + BASIN, false},
	{.Toilet, -1, MENS_STALLS + STALL / 2, false},
	{.Toilet, -1, MENS_STALLS + STALL * 3 / 2, false},
	{.Urinal, -1, URINALS, true},
	{.Urinal, -1, URINALS + URINAL_PITCH, true},
	{.Urinal, -1, URINALS + URINAL_PITCH * 2, true},
	{.Toilet, 1, WOMENS_STALLS + STALL / 2, false},
	{.Toilet, 1, WOMENS_STALLS + STALL * 3 / 2, false},
	{.Toilet, 1, WOMENS_STALLS + STALL * 5 / 2, false},
	{.Tap, 1, WOMENS_VANITY - BASIN, true},
	{.Tap, 1, WOMENS_VANITY + BASIN, true},
}

// How much water runs at each, from 0 to 1.
Flows :: [len(fixtures)]f64

// Which way along X it faces.
@(require_results)
out_of :: proc "contextless" (f: Fixture) -> f64 {
	return -f.room if f.is_far else f.room
}

// From a fixture, with X to its left as it faces the room, Y up from the floor and Z out of the
// wall, into the station.
@(require_results)
place :: proc "contextless" (f: Fixture, at: [3]f64) -> [3]f64 {
	out := out_of(f)
	return {
		f.room * (FAR if f.is_far else NEAR) + out * at.z,
		stairs.FLOOR + at.y,
		stairs.BOTTOM + f.z - out * at.x,
	}
}

// Whoever looks into this room, given by two corners, means the fixture.
@(require_results)
room_of :: proc "contextless" (f: Fixture) -> (low, high: [3]f64) {
	a, b: [3]f64
	switch f.kind {
	case .Tap:    a, b = {-.26, .7, 0}, {.26, 1.12, .42}
	case .Toilet: a, b = {-.5, .1, 0}, {.5, 1.2, .8} // Up to the buttons on the wall.
	case .Urinal: a, b = {-.3, .2, 0}, {.3, 1.42, .36}
	}
	a, b = place(f, a), place(f, b)
	for i in 0 ..< 3 {
		low[i], high[i] = min(a[i], b[i]), max(a[i], b[i])
	}
	return
}

// Where one stands before a urinal, along X and Z.
@(require_results)
front_of :: proc "contextless" (f: Fixture) -> [2]f64 {
	AWAY :: .6
	at := place(f, {0, 0, AWAY})
	return at.xz
}

// What somebody can do.
Offer :: enum {
	None,
	Open_Tap,
	Close_Tap,
	Flush,
	Go,
	Finish,
}
