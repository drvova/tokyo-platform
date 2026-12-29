#+private file
package model

import "core:math"

import "../stairs"
import "../vending"

// Powder coated. With more metal in it, paint gets the scratches of bare steel.
CHALK :: Paint{0xe9e7de, .36, .06, 0}
SILVER :: Paint{0xb2b8b7, .28, .7, 0}
BRUSHED :: Paint{0xc9cdcb, .42, .3, 0} // The lid of a can, also in the shade.
TRIM :: Paint{0x555958, .45, .56, 0}
DARK :: Paint{0x1f2424, .4, .18, 0}
AQUA :: Paint{0x0f7f9f, .33, .08, 0}
PLASTIC :: Paint{0x6f7774, .47, .06, 0}
VOID :: Paint{0x020303, 1, 0, 0}
ACCENT :: Paint{0xff9816, .28, .12, .34}
GLOW :: Paint{0xe2f9fe, .5, .08, 1.42}

Drink :: struct {
	label:  ^Geometry,
	liquid: Paint,
}

// What the machines share.
Art :: struct {
	prices:                    [enum {Cold, Hot}]^Material,
	ic, logo, advert, info:    ^Material,
	labels, glass:             ^Material,
	steel, flap, flap_edge:    ^Material,
	dust, scuffs:              ^Material, // On the glass, and on the paint.
	tray:                      ^Geometry,
	drinks:                    [vending.Drink]Drink,
}

machine_art :: proc() -> Art {
	art := Art{
		prices = {.Cold = label(.Prices_Cold, .48), .Hot = label(.Prices_Hot, .48)},
		ic     = label(.Ic_Reader, .64),
		logo   = label(.Vending_Logo, .78),
		advert = label(.Water_Advert),
		info   = label(.Vending_Info),
		labels = label(.Drink_Labels, .22),
		glass  = new_material({
			tint        = linear(0x9dc3c7),
			opacity     = .079,
			roughness   = .081,
			metalness   = .26,
			transparent = true,
		}),
		steel     = new_material({tint = {.56, .55, .53}, roughness = .3, metalness = 1, look = .Steel}),
		flap      = new_material({tint = linear(0x8fa3a6), opacity = .16, roughness = .12, transparent = true}),
		flap_edge = new_material({tint = linear(0x20292b), opacity = .93, roughness = .35, transparent = true}),
		dust      = marks(0xd8d2c4, .07),
		scuffs    = marks(0x37322b, .13),
		tray      = tray_geometry(),
	}
	art.labels.roughness = .28
	for liquid, kind in vending.liquids {
		art.drinks[kind] = {labeled(kind, 16, .0011), {Color(liquid.color), .16, 0, .1}}
	}
	return art
}

// What years of hands, bags and weather leave on a surface.
marks :: proc(color: Color, opacity: f64) -> ^Material {
	return new_material({
		tint        = linear(color),
		opacity     = opacity,
		roughness   = .8,
		color_map   = File("marks"),
		aging       = 4,
		transparent = true,
	})
}

CAN_LABEL :: [2]f64{.024, .134}

label_of :: proc(kind: vending.Drink) -> [2]f64 {
	return CAN_LABEL if kind in vending.CANS else vending.LABEL
}

// The label of a drink, bent around it, out of the picture with all twelve. That of a bottle is
// the middle of the picture. With few sides it has to lie `off` the drink, or its flat sides cut in.
labeled :: proc(kind: vending.Drink, sides: int, off := 0.0) -> ^Geometry {
	i := int(kind)
	span := label_of(kind)
	height := span[1] - span[0]
	radius := vending.DRINK_RADIUS + off
	bottle := cylinder_geometry(radius, radius, height, sides, open = true, start = -math.PI)
	share := height / (CAN_LABEL[1] - CAN_LABEL[0])
	for &uv in bottle.uvs {
		u := (f64(i % 4) + .004 + f64(uv.x) * .992) / 4
		v := (f64(2 - i / 4) + .004 + (.5 + (f64(uv.y) - .5) * share + (1 - share) * .07) * .992) / 3
		uv = {f32(u), f32(v)}
	}
	return bottle
}

// A bottle or can on a shelf, that stands on `at`.
pour :: proc(g: ^Node, art: Art, kind: vending.Drink, at: [3]f64, turn := 0.0) {
	x, y, z := expand_values(at)
	is_can := kind in vending.CANS
	drink := art.drinks[kind]
	span := label_of(kind)
	put(g, drink.label, art.labels, {x, y + (span[0] + span[1]) / 2, z}, {0, turn, 0})
	put(g, carving(.Can if is_can else .Bottle), SILVER if is_can else drink.liquid, at)
	if !is_can {
		put(g, carving(.Bottle_Cap), AQUA if kind == .Green_Tea else CHALK, at)
	}
}

// The tab of a can: a ring for the finger, on the side away from the mouth, and a nose that
// presses the mouth open.
@(private="file")
pour_tab :: proc(g: ^Node) {
	Y, THICK, HALF :: vending.CAN_LID + .0011, .0009, .0066
	STEPS :: 10
	// Twice as long as wide, all the way round.
	NOSE, BEND :: .0035, vending.TAB_REACH - HALF
	outline: [2 * STEPS + 2][3]f64
	for i in 0 ..= STEPS {
		sin, cos := math.sincos(f64(i) / STEPS * math.PI)
		outline[i] = {-BEND - HALF * sin, Y, HALF * cos}
		outline[STEPS + 1 + i] = {NOSE + .6 * HALF * sin, Y, -HALF * cos}
	}
	for at, i in outline {
		next := outline[(i + 1) % len(outline)]
		rod(g, BRUSHED, at.x, at.y, at.z, next.x, next.y, next.z, THICK)
	}
	box(g, BRUSHED, .0014, Y, 0, .0085, .0011, 2 * HALF)
	rod(g, BRUSHED, 0, vending.CAN_LID, 0, 0, Y + .0011, 0, .0026, 16)
}

// One to look at from close by, that stands on the origin. Its cap, or the tab of a can, goes into
// `cap`. A bottle is clear, and so is left to the renderer, like the mouth of a can.
pour_finely :: proc(g, cap: ^Node, art: Art, kind: vending.Drink) {
	SIDES :: 40
	Ring :: struct {
		y, radius: f64,
	}
	// From one ring to the next.
	turned :: proc(g: ^Node, finish: Finish, rings: []Ring, open := false) {
		for ring, i in rings[1:] {
			below := rings[i]
			part := cylinder_geometry(ring.radius, below.radius, ring.y - below.y, SIDES, open)
			put(g, part, finish, {0, (ring.y + below.y) / 2, 0})
		}
	}
	span := label_of(kind)
	put(g, labeled(kind, SIDES), art.labels, {0, (span[0] + span[1]) / 2, 0})
	if kind in vending.CANS {
		turned(g, SILVER, {{0, .025}, {.004, .027}, {.024, .0318}})
		// The lid lies lower than the rim.
		turned(g, SILVER, {{.134, .0318}, {.138, .0285}, {.1396, .0285}, {vending.CAN_HEIGHT, .0279}}, open = true)
		turned(g, SILVER, {{vending.CAN_LID, .0268}, {vending.CAN_HEIGHT, .0279}}, open = true)
		put(g, cylinder_geometry(.0268, .0268, .001, SIDES), BRUSHED, {0, vending.CAN_LID - .0005, 0})
		pour_tab(cap)
		return
	}
	plastic := AQUA if kind == .Green_Tea else CHALK
	// The ring that the cap breaks off from stays on the neck.
	turned(g, plastic, {{.1835, .0149}, {.1862, .0149}}, open = true)
	turned(cap, plastic, {{.1866, .0152}, {.199, .0152}, {vending.BOTTLE_HEIGHT, .0142}})
}

drinks :: proc(g: ^Node, art: Art, m: vending.Machine) {
	// Just before the body, and behind what takes its place in 2126.
	box(g, GLOW, 0, 1.36, .266, 1.113, .88, .021)
	box(g, GLOW, 0, 1.737, .345, 1.105, .015, .155)
	for row in 0 ..< vending.ROWS {
		y := vending.SHELF_BOTTOM + f64(row) * vending.SHELF_RISE
		hot := vending.is_hot(m, row)
		led := Paint{0xff400e, .27, .12, .8} if hot else Paint{0x38b8ff, .25, .1, .75}
		box(g, CHALK, 0, y - .026, .349, 1.109, .065, .193)
		sheet(g, art.prices[.Hot if hot else .Cold], 0, y - .012, vending.FRONT, 1.10, .036)
		box(g, TRIM, 0, y - .047, .445, 1.102, .025, .012)
		for i in 0 ..< vending.COLUMNS {
			x := (f64(i) - 5.5) * 1.1 / 12
			pour(g, art, vending.stocked(m, {row, i}), {x, y, .367}, .085 * math.sin(31 * f64(i) + f64(row)))
			put(g, carving(.Drink_Button), SILVER, {x, y - .047, .4575})
			rod(g, led, x, y - .047, .463, x, y - .047, .466, .008, 10).scale.x *= 2.41
		}
	}
	box(g, art.glass, 0, 1.319, .433, 1.105, .847, .002)
	for dir in ([?]f64{-1, 1}) {
		box(g, CHALK, .585 * dir, 1.374, .359, .061, .973, .187)
		box(g, SILVER, .553 * dir, 1.374, .445, .009, .964, .01)
	}
}

machine :: proc(parent: ^Node, art: Art, m: vending.Machine) {
	block(m.position.x, m.position.z, .928, 1.237, vending.HEIGHT, m.position.y)
	at := m.position - parent.position
	g := group(parent, at.x, at.y, at.z, m.side * math.PI * .5)
	body := AQUA if m.is_blue else CHALK
	put(g, carving(.Machine_Body), body, {0, .973, -.05})
	// Around the tray.
	slab(g, body, -.57425, .481, .336, .0765, .819, .219, .019)
	slab(g, body, .35125, .481, .336, .5225, .819, .219, .019)
	box(g, body, -.223, .1955, .336, .66, .247, .219)
	box(g, body, -.223, .6855, .411, .66, .409, .069)
	box(g, TRIM, 0, .892, .35, 1.198, .009, .194)
	put(g, carving(.Machine_Header), CHALK, {0, 1.793, .356})
	sheet(g, art.logo, 0, 1.794, .46, .895, .124)
	for dir in ([?]f64{-1, 1}) {
		box(g, TRIM, 0, .057, dir * .284, 1.225, .077, .136)
		box(g, DARK, dir * .606, .975, .255, .009, 1.762, .024)
		rod(g, SILVER, .505 * dir, .027, .36, .505 * dir, .127, .36, .021)
		box(g, DARK, .49 * dir, .014, .10, .105, .027, .72)
		// Side panels are flush decals, readable when approaching along the platform.
		sheet(g, art.logo, .613 * dir, 1.498, -.049, .58, .092, dir * math.PI * .5)
		sheet(g, art.info, .614 * dir, .609, .088, .18, .173, dir * math.PI * .5)
		for i in 0 ..< 9 {
			box(g, TRIM, dir * .6125, .153 + f64(i) * .019, -.068, .002, .008, .357)
		}
		for i in 0 ..< 2 {
			box(g, SILVER, .614 * dir, .353 + f64(i) * .994, .255, .017, .115, .037)
		}
	}
	drinks(g, art, m)
	// Payment module and change return.
	put(g, carving(.Pay_Panel), SILVER, {.352, .68, .455})
	slab(g, DARK, .266, .69, .495, .182, .261, .076, .019)
	sheet(g, art.ic, .266, .692, .534, .155, .211)
	put(g, carving(.Dial), SILVER, {.464, .762, .465})
	box(g, DARK, .464, .762, .5, .009, .067, .003)
	put(g, carving(.Lever), ACCENT, {.465, .619, .47})
	put(g, carving(.Bill_Slot), DARK, {.339, .45, .459})
	box(g, ACCENT, .339, .459, .468, .175, .004, .012)
	put(g, carving(.Cup), SILVER, {.353, .303, .4455})
	box(g, DARK, .353, .303, .446, .176, .108, .004)
	box(g, SILVER, .353, .325, .458, .163, .052, .005, -.18)
	put(g, carving(.Lock), SILVER, {.553, .424, .4455})
	// Where drinks come out, behind a clear flap that the renderer swings.
	put(g, art.tray, art.steel, 0)
	put(g, carving(.Flap_Frame), SILVER, {-.223, .392, .461})
	box(g, GLOW, -.223, .476, .443, .6, .004, .008)
	box(g, GLOW, -.223, .4905, .483, .556, .005, .003)
	hinge := vending.FLAP_HINGE
	box(g, art.flap, -.223, hinge.y - vending.FLAP_DROP / 2, hinge.x, .612, vending.FLAP_DROP, .003)
	box(g, art.flap_edge, -.223, hinge.y - vending.FLAP_DROP + .005, hinge.x, .613, .01, .006)
	sheet(g, art.advert, -.219, .687, .447, .653, .227)
	sheet(g, art.dust, 0, 1.319, .4355, 1.1, .84)
	sheet(g, art.scuffs, 0, .697, .4485, 1.19, .37)
	for dir in ([?]f64{-1, 1}) {
		sheet(g, art.scuffs, .6155 * dir, .973, -.05, .6, 1.76, dir * math.PI * .5)
	}
	for i in 0 ..< 6 {
		box(g, TRIM, -.079, .128 + f64(i) * .019, .447, .918, .006, .004)
	}
	for i in 0 ..< 12 {
		box(g, body, -.546 + f64(i) * .083, .167, .45, .008, .122, .005)
	}
	// Rear service hatch and cable.
	box(g, TRIM, .0, .94, -.376, 1.135, 1.652, .014)
	box(g, body, .0, .94, -.384, 1.106, 1.634, .016)
	for i in 0 ..< 10 {
		box(g, TRIM, 0, .233 + f64(i) * .02, -.394, .68, .009, .005)
	}
	rod(g, DARK, -.5, .049, -.411, -.5, .45, -.39, .019)
	rod(g, DARK, -.5, .049, -.411, .59, .033, -.415, .019)
}

recycle :: proc(g: ^Node, kinds, mark, dust: ^Material, z, sign: f64) {
	block(.258 * sign, z, .577, .655, 1.1)
	body := group(g, .258 * sign, 0, z, sign * math.PI / 2)
	put(body, carving(.Bin_Body), PLASTIC, {0, .552, 0})
	put(body, carving(.Bin_Front), DARK, {0, .852, .275})
	box(body, DARK, 0, .368, .275, .605, .544, .023)
	box(body, PLASTIC, 0, .376, .298, .567, .512, .018)
	box(body, DARK, 0, .041, 0, .629, .082, .486)
	box(body, SILVER, 0, .651, .313, .58, .015, .012)
	sheet(body, kinds, 0, .744, .288, .57, .098)
	sheet(body, mark, -.326, .711, .03, .241, .248, -math.PI * .5)
	for x in ([?]f64{-.326, .326}) {
		box(body, DARK, x, .153, 0, .004, .006, .496)
		sheet(body, dust, x * 1.009, .55, 0, .5, .95, math.PI / 2 if x > 0 else -math.PI / 2)
		box(body, DARK, x, .99, 0, .004, .007, .496)
		for j in -1 ..= 1 {
			box(body, DARK, x, .231 + f64(j) * .022, 0, .004, .007, .28)
		}
	}
	for dir in ([?]f64{-1, 1}) {
		put(body, carving(.Bin_Rim), SILVER, {.141 * dir, .909, .286})
		put(body, carving(.Bin_Well), VOID, {.141 * dir, .909, .286})
		rod(body, SILVER, .256 * dir, .598, .307, .256 * dir, .598, .316, .011)
	}
}

@(private="package")
install_vending :: proc(g, concourse: ^Node) {
	art := machine_art()
	for m, i in vending.machines {
		machine(concourse if m.position.y == stairs.FLOOR else g, art, m)
		if i == 0 {
			sheet(g, label(.Coffee_Advert, .063), .24, 1.43, 5.166, .568, .681)
		}
	}
	DRINKS_ACROSS :: 17
	cooler := build_shop(concourse)
	for y, row in SHOP_DRINKS_UP {
		for i in 0 ..< DRINKS_ACROSS {
			kind := vending.Drink((i / 2 + row * 5) % len(vending.Drink))
			pour(cooler, art, kind, {(f64(i) - (DRINKS_ACROSS - 1) / 2.) * .081, y, .35}, .1 * math.sin(f64(i * 17 + row)))
		}
	}
	kinds, mark := label(.Recycling_Kinds), label(.Recycling_Mark, .058)
	recycle(g, kinds, mark, art.dust, 5.57, 1)
	recycle(g, kinds, mark, art.dust, -29.38, -1)
	// A crushed can near the waste bin.
	can := put(g, art.drinks[.Coffee].label, art.labels, {.501, .029, 5.17}, {.17, .4, 1.58})
	can.scale = {.89, .72, .92}
	rod(g, SILVER, .464, .029, 5.187, .539, .029, 5.154, .026, 12)
	for &batches, kind in goods {
		alone, cap := new_node(), new_node()
		pour_finely(alone, cap, art, kind)
		batches[.Label].material = art.labels
		for part in alone.children {
			_, is_painted := part.finish.(Paint)
			append(&batches[.Rest if is_painted else .Label].parts, Part{part, placement(part)})
		}
		for part in cap.children {
			append(&batches[.Cap].parts, Part{part, placement(part)})
		}
	}
}
