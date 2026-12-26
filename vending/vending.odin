// The vending machines: where they stand, in meters, and what they sell. The model is built
// and painted by it, the player buys by it, and what they bought is drawn by it.
package vending

import "core:math"

import "../stairs"

Drink :: enum {
	Water,
	Green_Tea,
	Strong_Tea,
	Soda,
	Black_Coffee,
	Latte,
	Apple,
	Lemon,
	Coffee,
	Cola,
	Sport,
	Black_Tea,
}

// The others are bottles.
CANS :: bit_set[Drink]{.Black_Coffee, .Coffee}

// Of what is sold, which stands on its own Y = 0.
BOTTLE_HEIGHT :: .201
CAN_HEIGHT    :: .14

Machine :: struct {
	position: [3]f64, // On the floor, below its middle.
	side:     f64, // Where along X its front faces: 1 or -1.
	is_blue:  bool, // Those sell hot drinks as well, in the lowest row.
}

@(rodata)
machines := [?]Machine{
	{{.28, 0, 4.55}, 1, false},
	{{.28, 0, 3.21}, 1, true},
	{{-.28, 0, -28.36}, -1, false},
	{{-3.25, stairs.FLOOR, -23.4}, 1, true},
	{{-3.25, stairs.FLOOR, -24.72}, 1, false},
}

// A drink in a machine, from the lowest row and from the left as one stands before it.
Slot :: struct {
	row, column: int,
}

ROWS    :: 3
COLUMNS :: 12
// Of the shelves, relative to the middle of a machine that faces +Z.
PITCH        :: 1.1 / COLUMNS
SHELF_BOTTOM :: .953 // Where the lowest bottles stand.
SHELF_RISE   :: .268
FRONT        :: .447 // The price tags.
WIDTH        :: 1.225
HEIGHT       :: 1.95
// Where one reaches into the machine for what has dropped.
TRAY :: [3]f64{-.223, .4, .53}

// In yen, by the column.
@(rodata)
prices := [?]int{140, 160, 150, 130}

@(require_results)
price :: proc "contextless" (slot: Slot) -> int {
	return prices[slot.column % len(prices)]
}

@(require_results)
is_hot :: proc "contextless" (machine: Machine, row: int) -> bool {
	return row == 0 && machine.is_blue
}

@(require_results)
stocked :: proc "contextless" (machine: Machine, slot: Slot) -> Drink {
	if is_hot(machine, slot.row) {
		HOT := [?]Drink{.Black_Coffee, .Coffee, .Latte}
		return HOT[slot.column % len(HOT)]
	}
	return Drink((slot.column + slot.row * 3 + int(machine.is_blue)) % len(Drink))
}

// From a place in the machine, as above, to one in the station.
@(require_results)
place_of :: proc "contextless" (machine: Machine, at: [3]f64) -> [3]f64 {
	return machine.position + {machine.side * at.z, at.y, -machine.side * at.x}
}

// The machine whose front a ray meets first, and the drink nearest to there.
@(require_results)
aimed_at :: proc "contextless" (from, direction: [3]f64) -> (machine: int, slot: Slot, at: [3]f64, ok: bool) {
	nearest := math.INF_F64
	for m, i in machines {
		if direction.x * m.side >= 0 {
			continue // From behind, or past it.
		}
		distance := (place_of(m, {0, 0, FRONT}).x - from.x) / direction.x
		hit := from + direction * distance
		across, up := (m.position.z - hit.z) * m.side, hit.y - m.position.y
		if distance < 0 || distance >= nearest || abs(across) > WIDTH / 2 || up < 0 || up > HEIGHT {
			continue
		}
		nearest = distance
		machine, at, ok = i, hit, true
		slot = {
			// The button and the price are below each bottle.
			row    = clamp(int(math.floor((up - SHELF_BOTTOM) / SHELF_RISE + .25)), 0, ROWS - 1),
			column = clamp(int(math.floor(across / PITCH + COLUMNS / 2)), 0, COLUMNS - 1),
		}
	}
	return
}
