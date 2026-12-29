// The kiosk in the wall of the concourse. Its counter closes it off from the hall.
#+private file
package model

import "core:math"
import "core:math/linalg"

SHOP_WIDTH :: 3.9
SHOP_HEIGHT :: 2.36
CREAM :: Paint{0xe9e1cd, .42, .05, 0}
WOOD :: Paint{0x8d6440, .46, .04, 0}
DARK_WOOD :: Paint{0x4d3524, .48, .04, 0}
STEEL :: Paint{0xb4b8b6, .3, .72, 0}
BLACK :: Paint{0x1d2122, .42, .12, 0}
TUBE :: Paint{0xfff0d8, .3, .05, 3.2}
SCREEN :: Paint{0x4fc1dd, .3, .08, 1.2}
SUGAR :: Paint{0xf0a9bd, .3, .02, 0}
CHOCOLATE :: Paint{0x3a1c10, .28, .02, 0}
DOUGH :: Paint{0xc98a45, .5, .02, 0}
CUP :: Paint{0xf4efe3, .45, .04, 0}

// The cells of the picture with all of them, from the upper left.
Goods :: enum {
	Salmon_Rice,
	Plum_Rice,
	Salted_Crisps,
	Curry_Crisps,
	Chocolate,
	Mints,
	Railway_Magazine,
	Town_Magazine,
	Sandwich,
	Lunch,
	Noodles,
	Offer,
}
COLUMNS :: 4
ROWS :: 3

// How it is packed: how thick its middle is, and how wide its upper end is for its lower one.
Pack :: struct {
	size:        [2]f64,
	thickness:   f64,
	top:         f64,
}

@(rodata)
packs := #partial [Goods]Pack{
	.Salmon_Rice   = {{.095, .09}, .034, .16},
	.Plum_Rice     = {{.095, .09}, .034, .16},
	.Salted_Crisps = {{.155, .2}, .066, 1},
	.Curry_Crisps  = {{.155, .2}, .066, 1},
	.Sandwich      = {{.115, .1}, .045, .16},
}

on_picture :: proc(what: Goods, u, v: f64) -> [2]f64 {
	i := int(what)
	return {(f64(i % COLUMNS) + .01 + u * .98) / COLUMNS, (f64(ROWS - 1 - i / COLUMNS) + .01 + v * .98) / ROWS}
}

// Film around something soft: it is thickest in the middle, and its edges are pressed together.
wrapped :: proc(what: Goods) -> ^Geometry {
	CELLS :: 8
	pack := packs[what]
	surface :: proc(pack: Pack, u, v: f64) -> [3]f64 {
		x, y := 2 * u - 1, 2 * v - 1
		return {
			pack.size.x / 2 * x * math.lerp(1., pack.top, v),
			pack.size.y / 2 * y,
			pack.thickness / 2 * math.sqrt(max((1 - x * x * x * x) * (1 - y * y * y * y), 0)),
		}
	}
	m := new_mold()
	for side in ([?]f64{1, -1}) {
		base := len(m.positions)
		for row in 0 ..= CELLS {
			for column in 0 ..= CELLS {
				STEP :: 1e-3
				u, v := f64(column) / CELLS, 1 - f64(row) / CELLS
				// The slope right at the edge has no end.
				a, b := clamp(u, .04, .96), clamp(v, .04, .96)
				right := surface(pack, a + STEP, b) - surface(pack, a - STEP, b)
				up := surface(pack, a, b + STEP) - surface(pack, a, b - STEP)
				normal := linalg.normalize(linalg.cross(right, up))
				turn := [3]f64{side, 1, side}
				smooth_vertex(&m, surface(pack, u, v) * turn, normal * turn, on_picture(what, u, v))
			}
		}
		mold_grid(&m, base, CELLS, CELLS)
	}
	return cast_mold(m)
}

Shop :: struct {
	goods:   ^Material,
	glass:   ^Material,
	wrapped: [Goods]^Geometry,
}

// One of the things that stand on `at`, turned by `yaw` and leaning back by `lean`.
soft :: proc(g: ^Node, shop: Shop, what: Goods, at: [3]f64, yaw := 0.0, lean := 0.0) {
	middle := [3]f64{0, packs[what].size.y / 2, 0}
	put(g, shop.wrapped[what], shop.goods, at + middle, {-lean, yaw, 0})
}

// A carton with its picture on the front.
carton :: proc(g: ^Node, shop: Shop, what: Goods, side: Paint, at, size: [3]f64, lean := 0.0) {
	part := group(g, at.x, at.y, at.z)
	part.angles.x = -lean
	box(part, side, 0, size.y / 2, -size.z / 2, size.x, size.y, size.z)
	face(part, shop.goods, 0, size.y / 2, .0015, size.x, size.y, int(what), COLUMNS, ROWS)
}

// What stands on the boards along the back.
shelves :: proc(g: ^Node, shop: Shop) {
	LEFT, RIGHT, BACK :: -1.88, .32, -SHOP_DEPTH + .03
	middle: f64 = (LEFT + RIGHT) / 2
	for y in ([?]f64{.86, 1.2, 1.54, 1.88}) {
		box(g, CREAM, middle, y - .012, BACK + .15, RIGHT - LEFT, .024, .3)
		box(g, STEEL, middle, y - .012, BACK + .303, RIGHT - LEFT, .034, .008)
		box(g, TUBE, middle, y - .03, BACK + .27, RIGHT - LEFT - .06, .01, .014)
	}
	for x in ([?]f64{LEFT, RIGHT}) {
		box(g, CREAM, x, 1.02, BACK + .15, .03, 2.04, .31)
	}
	FRONT :: BACK + .24
	for i in 0 ..< 12 {
		x := LEFT + .11 + f64(i) * .18
		soft(g, shop, .Salted_Crisps if i < 6 else .Curry_Crisps, {x, 1.88, FRONT - .04}, .07 * math.sin(f64(i) * 7), .1)
		carton(g, shop, .Noodles, CUP, {x, 1.54, FRONT}, {.115, .13, .11})
		carton(g, shop, .Noodles, CUP, {x, 1.67, FRONT - .012}, {.115, .13, .11})
	}
	for i in 0 ..< 22 {
		x := LEFT + .075 + f64(i) * .0985
		is_mint := i / 4 % 2 == 1
		what: Goods = .Mints if is_mint else .Chocolate
		side := Paint{0x2ea36f, .35, .05, 0} if is_mint else Paint{0x57231b, .35, .05, 0}
		for layer in 0 ..< 3 {
			carton(g, shop, what, side, {x, 1.2 + f64(layer) * .058, FRONT}, {.088, .056, .16})
		}
	}
	for i in 0 ..< 9 {
		for layer in 0 ..< 2 {
			at := [3]f64{LEFT + .14 + f64(i) * .24, .86 + f64(layer) * .06, FRONT + .03}
			box(g, BLACK, at.x, at.y + .026, at.z - .08, .2, .05, .16)
			lid := face(g, shop.goods, at.x, at.y + .0525, at.z - .08, .19, .15, int(Goods.Lunch), COLUMNS, ROWS)
			lid.angles.x = -math.PI / 2
		}
	}
}

// An open one with drinks. Returns what they stand in.
cooler :: proc(g: ^Node) -> ^Node {
	WIDTH, DEPTH :: 1.46, .42
	c := group(g, 1.14, 0, -SHOP_DEPTH + .03)
	box(c, BLACK, 0, .19, DEPTH / 2, WIDTH, .38, DEPTH)
	box(c, CREAM, 0, 1.18, .02, WIDTH, 1.76, .04)
	for s in ([?]f64{-1, 1}) {
		box(c, CREAM, s * (WIDTH / 2 - .015), 1.2, DEPTH / 2, .03, 1.72, DEPTH)
		box(c, STEEL, s * (WIDTH / 2 - .015), 1.2, DEPTH + .004, .034, 1.72, .008)
	}
	box(c, CREAM, 0, 2.09, DEPTH / 2, WIDTH, .1, DEPTH)
	box(c, SCREEN, 0, 2.09, DEPTH + .004, WIDTH - .04, .07, .006)
	box(c, TUBE, 0, 2.032, DEPTH - .05, WIDTH - .1, .014, .03)
	for y in SHOP_DRINKS_UP {
		box(c, STEEL, 0, y - .008, .22, WIDTH - .06, .016, .36)
		box(c, CREAM, 0, y - .005, .405, WIDTH - .06, .04, .01)
	}
	return c
}

counter :: proc(g: ^Node, shop: Shop) {
	TOP, DEPTH :: .94, .56
	box(g, DARK_WOOD, 0, TOP / 2, -DEPTH / 2 - .03, SHOP_WIDTH, TOP, DEPTH - .06)
	SLATS :: 48
	for i in 0 ..< SLATS {
		x := (f64(i) - (SLATS - 1) / 2.) * SHOP_WIDTH / SLATS
		box(g, WOOD, x, TOP / 2 + .03, -.02, .048, TOP - .1, .028)
	}
	box(g, STEEL, 0, .05, -.012, SHOP_WIDTH, .1, .03)
	box(g, CREAM, 0, TOP + .015, -DEPTH / 2, SHOP_WIDTH, .036, DEPTH + .03)
	SURFACE :: TOP + .033

	// Magazines hang in front of the counter.
	for row in 0 ..< 2 {
		y := .3 + f64(row) * .31
		box(g, STEEL, .98, y, .045, 1.62, .012, .07)
		rod(g, STEEL, .17, y + .06, .08, 1.79, y + .06, .08, .004)
		for i in 0 ..< 7 {
			what: Goods = .Railway_Magazine if (i + row) % 2 == 0 else .Town_Magazine
			carton(g, shop, what, CUP, {.29 + f64(i) * .23, y + .008, .066}, {.2, .268, .008}, .1)
		}
	}

	// Doughnuts behind glass, on two levels.
	CASE_X, CASE_WIDTH, CASE_HEIGHT, CASE_DEPTH :: -1.28, 1.16, .4, .4
	for y in ([?]f64{SURFACE + .012, SURFACE + .2}) {
		box(g, CUP, CASE_X, y, -.27, CASE_WIDTH - .02, .014, CASE_DEPTH - .02)
		for i in 0 ..< 18 {
			at := [3]f64{CASE_X + (f64(i % 9) - 4) * .118, y + .024, -.35 + f64(i / 9) * .13}
			put(g, carving(.Doughnut), DOUGH, at)
			topping := SUGAR if (i % 9) / 3 == 1 else CHOCOLATE
			icing := put(g, carving(.Doughnut), topping, at + {0, .0045, 0})
			icing.scale = {.94, .85, .94}
		}
	}
	box(g, TUBE, CASE_X, SURFACE + CASE_HEIGHT - .022, -.1, CASE_WIDTH - .06, .012, .016)
	box(g, STEEL, CASE_X, SURFACE + CASE_HEIGHT, -.27, CASE_WIDTH + .012, .018, CASE_DEPTH + .012)
	for s in ([?]f64{-1, 1}) {
		box(g, STEEL, CASE_X + s * CASE_WIDTH / 2, SURFACE + CASE_HEIGHT / 2, -.075, .012, CASE_HEIGHT, .012)
		box(g, shop.glass, CASE_X + s * CASE_WIDTH / 2, SURFACE + CASE_HEIGHT / 2, -.27, .004, CASE_HEIGHT - .02, CASE_DEPTH - .02)
	}
	box(g, shop.glass, CASE_X, SURFACE + CASE_HEIGHT / 2, -.072, CASE_WIDTH - .01, CASE_HEIGHT - .02, .004)

	// Rice balls and sandwiches in trays that lean forward.
	for tray in 0 ..< 2 {
		t := group(g, -.32 + f64(tray) * .5, SURFACE, -.26)
		box(t, DARK_WOOD, 0, .012, 0, .46, .024, .4)
		for s in ([?]f64{-1, 1}) {
			box(t, WOOD, s * .23, .035, 0, .014, .07, .41)
			box(t, WOOD, 0, .035, s * .2, .46, .07, .014)
		}
		for i in 0 ..< 12 {
			what: Goods = .Sandwich if tray == 1 else .Salmon_Rice if i % 4 < 2 else .Plum_Rice
			soft(t, shop, what, {(f64(i % 4) - 1.5) * .108, .026, .13 - f64(i / 4) * .115}, .05 * math.sin(f64(i) * 5), .3)
		}
		carton(t, shop, .Offer, CUP, {0, .07, .212}, {.11, .09, .004}, .12)
	}

	// The till: a screen on a foot, a drawer and what the card is held to.
	till := group(g, .98, SURFACE, -.3)
	slab(till, BLACK, 0, .045, -.03, .36, .09, .36, .008)
	rod(till, STEEL, 0, .09, -.03, 0, .2, -.05, .018, 12)
	slab(till, BLACK, 0, .29, -.05, .34, .23, .025, .008, -.2)
	box(till, SCREEN, 0, .291, -.036, .3, .19, .004, -.2)
	put(till, carving(.Reader), BLACK, {.34, .04, .1}, {.25, 0, 0})
	box(till, SCREEN, .34, .062, .1, .1, .006, .1, .25)
	slab(till, STEEL, -.34, .008, .1, .2, .016, .15, .006)
}

@(private="package")
SHOP_DEPTH :: 1.9
// Along the wall.
@(private="package")
SHOP_MIDDLE :: -27.7
@(private="package")
SHOP_ENDS :: [2]f64{SHOP_MIDDLE - SHOP_WIDTH / 2, SHOP_MIDDLE + SHOP_WIDTH / 2}
// How far above the floor its drinks stand.
@(private="package", rodata)
SHOP_DRINKS_UP := [?]f64{.44, .84, 1.24, 1.64}

// Returns the cooler, to put drinks into.
@(private="package", require_results)
build_shop :: proc(concourse: ^Node) -> ^Node {
	g := group(concourse, -CONCOURSE_HALF_WIDTH, 0, SHOP_MIDDLE, math.PI / 2)
	shop := Shop{
		goods = label(.Shop_Goods, .12),
		glass = new_material({tint = linear(0xb9c6c6), opacity = .05, roughness = .06, transparent = true}),
	}
	shop.goods.roughness = .34
	for what in Goods {
		if packs[what].thickness > 0 {
			shop.wrapped[what] = wrapped(what)
		}
	}
	box(g, WOOD, 0, .01, -SHOP_DEPTH / 2, SHOP_WIDTH, .02, SHOP_DEPTH)
	box(g, CREAM, 0, SHOP_HEIGHT / 2, -SHOP_DEPTH - .05, SHOP_WIDTH + .2, SHOP_HEIGHT, .1)
	box(g, CREAM, 0, SHOP_HEIGHT + .05, -SHOP_DEPTH / 2 - .06, SHOP_WIDTH + .2, .1, SHOP_DEPTH + .1)
	for s in ([?]f64{-1, 1}) {
		box(g, CREAM, s * (SHOP_WIDTH / 2 + .05), SHOP_HEIGHT / 2, -SHOP_DEPTH / 2, .1, SHOP_HEIGHT, SHOP_DEPTH)
		// What the shutter runs in at night.
		box(g, STEEL, s * (SHOP_WIDTH / 2 + .01), SHOP_HEIGHT / 2, .02, .1, SHOP_HEIGHT, .07)
		box(g, BLACK, s * (SHOP_WIDTH / 2 - .041), SHOP_HEIGHT / 2, .02, .004, SHOP_HEIGHT, .02)
	}
	for x in ([?]f64{-1, 1}) {
		put(g, carving(.Batten), CREAM, {x, SHOP_HEIGHT, -.95}, {0, math.PI / 2, 0})
		rod(g, TUBE, x - .69, SHOP_HEIGHT - .075, -.95, x + .69, SHOP_HEIGHT - .075, -.95, .02, 10)
	}
	middle := [3]f64{-CONCOURSE_HALF_WIDTH - .95, SHOP_HEIGHT - .1, SHOP_MIDDLE}
	shine(concourse, middle - {0, 0, 1.69}, middle + {0, 0, 1.69}, {1.5, 1.34, 1.1}, 4)

	// Over the opening, up to the ceiling.
	box(g, DARK_WOOD, 0, (SHOP_HEIGHT + CONCOURSE_HEIGHT) / 2, .01, SHOP_WIDTH + .12, CONCOURSE_HEIGHT - SHOP_HEIGHT, .06)
	slab(g, BLACK, 0, SHOP_HEIGHT + .17, .07, SHOP_WIDTH - .06, .37, .1, .01)
	raise(sheet(g, label(.Shop_Sign, .75), 0, SHOP_HEIGHT + .17, .122, SHOP_WIDTH - .12, .335))
	shelves(g, shop)
	counter(g, shop)
	return cooler(g)
}
