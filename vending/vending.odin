// The vending machines: where they stand, in meters, and what they sell, and the machines that
// top up the card. The model is built and painted by it, the player buys by it, and what they
// bought is drawn by it.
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
// Where a hand holds it, and how high that is.
DRINK_RADIUS  :: .032
DRINK_GRIP    :: .085

// The outside of a bottle without its cap, from the ground up: how high and how wide it is.
@(rodata)
bottle := [?][2]f64{
	{0, .0265}, {.0015, .029}, {.005, .0308}, {.012, .0316}, {.024, .0318},
	{.134, .0318}, {.140, .0316}, {.146, .0310}, {.152, .0297}, {.158, .0275},
	{.164, .0243}, {.170, .0205}, {.175, .0172}, {.180, .0146}, {.186, .0134}, {.199, .0130},
}
// The same of a can, up to its lid. The rim stands around that.
@(rodata)
can := [?][2]f64{{0, .025}, {.004, .027}, {.024, .0318}, {.134, .0318}, {CAN_LID, .029}}
CAN_LID   :: .1372
// The mouth in the lid is an ellipse: how far it is from the middle along X, and its radii along
// X and Z.
CAN_MOUTH :: [3]f64{.0142, .0088, .0112}
// The tab lies on the lid and swings around its middle. The end that a finger lifts is this far
// from there, away from the mouth, and gets this far up, in radians.
TAB_REACH :: .0165
TAB_LIFT  :: 1.1
// Where the label of a bottle starts and ends. What is in it shows above and below.
LABEL :: [2]f64{.046, .114}
// Up to where a new bottle or can is full.
BRIM, CAN_BRIM :: .160, .126

// Turns of the wrist that a cap takes, and how far it turns with each, in radians.
CAP_TURNS :: 3
CAP_TWIST :: 1.6

Liquid :: struct {
	color: int, // Of a bottle full of it, from far away.
	clear: int, // What is left of white light that has crossed the bottle.
	cloud: f64, // How much of the light it scatters on the way, from 0 to 1.
}

@(rodata)
liquids := [Drink]Liquid{
	.Water        = {0xb3dbed, 0xf6fcff, 0},
	.Green_Tea    = {0xb1a12e, 0xd9cf62, .12},
	.Strong_Tea   = {0x9e8b1d, 0xb5a52a, .2},
	.Soda         = {0x9de1ff, 0xc4efff, 0},
	.Black_Coffee = {0x1b1611, 0x1b1611, 0},
	.Latte        = {0xbf7d38, 0xbf7d38, .98},
	.Apple        = {0xff9915, 0xffbb40, .1},
	.Lemon        = {0xffd839, 0xffee94, .45},
	.Coffee       = {0x312113, 0x312113, 0},
	.Cola         = {0x2a1511, 0x5e2812, 0},
	.Sport        = {0xb2dcdf, 0xe6f1ee, .3},
	.Black_Tea    = {0xd87b23, 0xd8762a, 0},
}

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

// Those by the gates, which top up the card that pays for the drinks. The one on the left settles fares.
@(rodata)
ticket_machines := [?]Machine{
	{{3.7, stairs.FLOOR, -30.52}, -1, false},
	{{3.7, stairs.FLOOR, -29.58}, -1, false},
	{{-3.7, stairs.FLOOR, -30.55}, 1, false},
}
// How wide, how high and how far before its middle the front of one is.
TICKET_FRONT  :: [3]f64{.92, 1.88, .418}
// On its screen.
CHARGE_BUTTON :: [3]f64{-.228, 1.234, .42}

// In yen.
FIRST_BALANCE :: 1000
TOP_UP        :: 1000
MOST_BALANCE  :: 20000

// What a machine does for whoever looks at it.
Offer :: struct {
	kind:  enum {
		Sale,
		Too_Dear, // For what is left on the card.
		Bag_Full,
		Top_Up,
	},
	drink: Drink, // Unless it is a top-up.
	price: int, // Or by how much to top up.
}

// So many can be left in the station at once.
MOST_KEPT :: 12

// What becomes of a drink that is left in the station, or of the place that somebody looks at.
Keep :: struct {
	kind:  enum {
		None,
		Leave,
		Take, // Back.
		Found, // A hundred years later.
		No_Room, // For any more of them.
		Bag_Full,
	},
	drink: Drink,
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

// The hole that drinks drop into. It is as wide as `TRAY_ENDS`, along X, and `tray` is its outline
// from the side, along Z and Y: down the front of the shaft, along the ceiling, down the flap,
// back over the floor and the ramp, and up the back of the shaft.
TRAY_ENDS :: [2]f64{-.533, .087}
@(rodata)
tray := [?][2]f64{
	{.372, SHAFT_TOP}, {.372, .478}, {.452, .478}, {.452, .322}, {.405, .326}, {.285, .404}, {.285, SHAFT_TOP},
}
// The middle of its opening.
TRAY       :: [3]f64{-.223, .4, .452}
SHAFT_TOP  :: .56 // Farther up nobody sees it.
// A clear flap hangs before it from here, along Z and Y, and swings out by at most this much, in
// radians.
FLAP_HINGE :: [2]f64{.458, .474}
FLAP_DROP  :: .134
FLAP_OPENS :: 1.2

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

// Of the button below a drink.
@(require_results)
button :: proc "contextless" (slot: Slot) -> [3]f64 {
	return {(f64(slot.column) - (COLUMNS - 1) / 2.) * PITCH, SHELF_BOTTOM + f64(slot.row) * SHELF_RISE - .047, .466}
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
		hit := meet(m, {WIDTH, HEIGHT, FRONT}, from, direction, nearest) or_continue
		nearest = hit.distance
		machine, at, ok = i, hit.at, true
		slot = {
			// The button and the price are below each bottle.
			row    = clamp(int(math.floor((hit.up - SHELF_BOTTOM) / SHELF_RISE + .25)), 0, ROWS - 1),
			column = clamp(int(math.floor(hit.across / PITCH + COLUMNS / 2)), 0, COLUMNS - 1),
		}
	}
	return
}

// The ticket machine whose front a ray meets first.
@(require_results)
charger_at :: proc "contextless" (from, direction: [3]f64) -> (machine: int, at: [3]f64, ok: bool) {
	nearest := math.INF_F64
	for m, i in ticket_machines {
		hit := meet(m, TICKET_FRONT, from, direction, nearest) or_continue
		nearest = hit.distance
		machine, at, ok = i, hit.at, true
	}
	return
}

@(private)
Hit :: struct {
	distance:   f64,
	at:         [3]f64, // In the station.
	across, up: f64, // On the machine, from the middle of its foot.
}

// `front` is how wide, how high and how far before its middle the front of a machine is.
@(private, require_results)
meet :: proc "contextless" (m: Machine, front, from, direction: [3]f64, nearest: f64) -> (hit: Hit, ok: bool) {
	if direction.x * m.side >= 0 {
		return // From behind, or past it.
	}
	hit.distance = (place_of(m, {0, 0, front.z}).x - from.x) / direction.x
	hit.at = from + direction * hit.distance
	hit.across, hit.up = (m.position.z - hit.at.z) * m.side, hit.at.y - m.position.y
	ok = hit.distance >= 0 && hit.distance < nearest && abs(hit.across) <= front.x / 2 && hit.up >= 0 && hit.up <= front.y
	return
}
