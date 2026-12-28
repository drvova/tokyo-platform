// The benches in the middle of the platform, in meters. The model is built to them, and the
// player sits down on them.
package benches

// Their middles, along the platform.
@(rodata)
places := [?]f64{-43.84, -34.8, -4, 20.33, 35.7, 45.6}

SEATS :: 5 // On either side.
PITCH :: .53
// The room that a bench takes up from its middle, armrests and backs included, and its height.
HALF_DEPTH :: .64
HEIGHT     :: 1.0

// Whoever sits has their feet this far from the middle of the bench, and their hips behind them
// and above the cushion.
FEET    :: .91
BACK    :: .56
CUSHION :: .43
// How far from the middle of a bench something small stands on it.
CUSHION_OUT :: .371
// How much its seat rises towards the front, in radians.
CUSHION_SLOPE :: .142

Seat :: struct {
	bench, index: int,
	side:         f64, // Which way along X it faces.
}

// The way to its feet, from where somebody stands who sits down on it.
@(require_results)
front_of :: proc "contextless" (seat: Seat) -> [2]f64 {
	return {seat.side * FEET, along(seat)}
}

// Where something small stands on it.
@(require_results)
cushion_of :: proc "contextless" (seat: Seat) -> [3]f64 {
	UP :: .4345
	return {seat.side * CUSHION_OUT, UP, along(seat)}
}

// Somebody has forgotten theirs on this one.
NEWSPAPER :: Seat{2, 2, 1}

// Whoever looks into this room, given by two corners, means the seat. It is a little higher than the
// seat, for a lens that looks over their shoulder.
@(require_results)
room_of :: proc "contextless" (seat: Seat) -> (low, high: [3]f64) {
	INNER, OUTER :: .05, .62
	z := along(seat)
	low = {min(seat.side * INNER, seat.side * OUTER), .1, z - PITCH / 2}
	high = {max(seat.side * INNER, seat.side * OUTER), 1.1, z + PITCH / 2}
	return
}

@(private, require_results)
along :: proc "contextless" (seat: Seat) -> f64 {
	return places[seat.bench] - seat.side * (f64(seat.index) - (SEATS - 1) / 2.) * PITCH
}

// The seats that somebody has unscrewed or broken off by 2126, by the side that they face.
@(rodata)
missing := [len(places)][2]bit_set[0 ..< SEATS]{
	{{2, 3}, {1, 4}},
	{{2, 4}, {1}},
	{{4}, {3, 4}},
	{{2, 4}, {0}},
	{{0}, {1, 4}},
	{{2}, {0, 1}},
}

@(require_results)
is_missing :: proc "contextless" (seat: Seat) -> bool {
	return seat.index in missing[seat.bench][int(seat.side > 0)]
}

// What somebody can do.
Offer :: enum {
	None,
	Sit,
	Rise,
}
