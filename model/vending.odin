#+private file
package model

import "core:math"

CHALK :: Paint{0xe2e1d8, .37, .25, 0}
SILVER :: Paint{0xb2b8b7, .28, .7, 0}
TRIM :: Paint{0x555958, .45, .56, 0}
DARK :: Paint{0x1f2424, .4, .18, 0}
AQUA :: Paint{0x1287a5, .32, .28, 0}
ACCENT :: Paint{0xff9816, .28, .12, .34}
GLOW :: Paint{0xe2f9fe, .5, .08, 1.42}

Drink :: struct {
	bottle: ^Geometry, // With its label out of twelve.
	liquid: Paint,
	is_can: bool,
}

// What the machines share.
Art :: struct {
	prices:                    [enum {Cold, Hot}]^Material,
	ic, logo, advert, info:    ^Material,
	labels, glass:             ^Material,
	drinks:                    [12]Drink,
}

machine_art :: proc() -> Art {
	LIQUIDS :: [12]Color{
		0xb3dbed, 0xb1a12e, 0x9e8b1d, 0x9de1ff, 0x1b1611, 0xbf7d38,
		0xff9915, 0xffd839, 0x312113, 0x2a1511, 0xb2dcdf, 0xd87b23,
	}
	art := Art{
		prices = {.Cold = label(.Prices_Cold, .48), .Hot = label(.Prices_Hot, .48)},
		ic     = label(.Ic_Reader, .64),
		logo   = label(.Vending_Logo, .78),
		advert = label(.Water_Advert),
		info   = label(.Vending_Info),
		labels = label(.Drink_Labels, .42),
		glass  = new_material({
			tint        = linear(0x9dc3c7),
			opacity     = .079,
			roughness   = .081,
			metalness   = .26,
			transparent = true,
		}),
	}
	art.labels.roughness = .28
	for liquid, i in LIQUIDS {
		bottle := cylinder_geometry(.032, .032, .11, 12, open = true, start = -math.PI)
		for &uv in bottle.uvs {
			u := (f64(i % 4) + .004 + f64(uv.x) * .992) / 4
			v := (f64(2 - i / 4) + .004 + f64(uv.y) * .992) / 3
			uv = {f32(u), f32(v)}
		}
		art.drinks[i] = {bottle, {liquid, .145, .21, .45}, i == 4 || i == 8}
	}
	return art
}

drinks :: proc(g: ^Node, art: Art, blue: bool) {
	box(g, GLOW, 0, 1.36, .241, 1.113, .88, .03)
	box(g, GLOW, 0, 1.737, .345, 1.105, .015, .155)
	for row in 0 ..< 3 {
		y := .953 + f64(row) * .268
		hot := row == 0 && blue
		led := Paint{0xff400e, .27, .12, 1.75} if hot else Paint{0x38b8ff, .25, .1, 1.8}
		box(g, CHALK, 0, y - .026, .349, 1.109, .065, .193)
		sheet(g, art.prices[.Hot if hot else .Cold], 0, y - .012, .447, 1.10, .036)
		box(g, TRIM, 0, y - .047, .445, 1.102, .025, .012)
		for i in 0 ..< 12 {
			x := (f64(i) - 5.5) * 1.1 / 12
			HOT := [3]int{4, 8, 5}
			choice := HOT[i % 3] if hot else (i + row * 3 + (1 if blue else 0)) % 12
			drink := art.drinks[choice]
			put(g, drink.bottle, art.labels, {x, y + .079, .367}, {0, .085 * math.sin(31 * f64(i) + f64(row)), 0})
			rod(g, SILVER if drink.is_can else drink.liquid, x, y + .006, .367, x, y + .025, .367, .031, 12)
			rod(g, SILVER if drink.is_can else drink.liquid, x, y + .133, .367, x, y + (.14 if drink.is_can else .168), .367, .031, 12)
			if !drink.is_can {
				rod(g, drink.liquid, x, y + .167, .367, x, y + .18, .367, .023)
				rod(g, AQUA if choice == 1 else CHALK, x, y + .18, .367, x, y + .201, .367, .015)
			}
			rod(g, SILVER, x, y - .047, .449, x, y - .047, .463, .011, 10).scale.x *= 2.42
			rod(g, led, x, y - .047, .463, x, y - .047, .466, .008, 10).scale.x *= 2.41
		}
	}
	box(g, art.glass, 0, 1.319, .433, 1.105, .847, .002)
	for dir in ([?]f64{-1, 1}) {
		box(g, CHALK, .585 * dir, 1.374, .359, .061, .973, .187)
		box(g, SILVER, .553 * dir, 1.374, .445, .009, .964, .01)
	}
}

machine :: proc(parent: ^Node, art: Art, z: f64, sign: f64, blue: bool) {
	block(parent.position.x + .28 * sign, z, .928, 1.237, 1.95, parent.position.y)
	g := group(parent, .28 * sign, 0, z, sign * math.PI * .5)
	body := AQUA if blue else CHALK
	slab(g, body, 0, .973, -.05, 1.224, 1.804, .643, .031)
	slab(g, body, 0, .481, .336, 1.225, .819, .219, .019)
	box(g, TRIM, 0, .892, .35, 1.198, .009, .194)
	slab(g, CHALK, 0, 1.793, .356, 1.224, .139, .207, .013)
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
	drinks(g, art, blue)
	// Payment module and change return.
	slab(g, SILVER, .352, .68, .455, .415, .356, .031, .013)
	slab(g, DARK, .266, .69, .495, .182, .261, .076, .019)
	sheet(g, art.ic, .266, .692, .534, .155, .211)
	rod(g, SILVER, .464, .762, .461, .464, .762, .502, .06, 16)
	box(g, DARK, .464, .761, .505, .009, .067, .007)
	rod(g, ACCENT, .465, .619, .479, .465, .619, .509, .029, 12)
	slab(g, ACCENT, .487, .617, .516, .084, .021, .025, .007, 0, 0, -.34)
	box(g, DARK, .339, .45, .459, .222, .061, .039)
	box(g, ACCENT, .339, .451, .482, .175, .006, .008)
	slab(g, SILVER, .353, .303, .455, .197, .129, .028, .009)
	box(g, DARK, .353, .302, .474, .175, .106, .009)
	box(g, SILVER, .353, .325, .481, .163, .052, .009, -.18)
	rod(g, TRIM, .553, .424, .438, .553, .424, .462, .016)
	box(g, DARK, .553, .424, .463, .004, .019, .006)
	// Hinged dispensing door and illuminated return marker.
	slab(g, SILVER, -.223, .392, .461, .689, .223, .043, .016)
	slab(g, DARK, -.223, .392, .482, .641, .192, .026, .009)
	box(g, TRIM, -.223, .421, .497, .612, .121, .014, -.11)
	box(g, SILVER, -.223, .337, .495, .619, .014, .036)
	box(g, GLOW, -.223, .472, .507, .556, .006, .006)
	sheet(g, art.advert, -.219, .687, .447, .653, .227)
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

recycle :: proc(g: ^Node, kinds, mark: ^Material, z, sign: f64) {
	block(.258 * sign, z, .577, .655, 1.1)
	body := group(g, .258 * sign, 0, z, sign * math.PI / 2)
	slab(body, TRIM, 0, .552, 0, .65, 1.043, .554, .028)
	slab(body, DARK, 0, .58, .275, .605, .968, .023, .011)
	box(body, TRIM, 0, .376, .298, .567, .512, .018)
	box(body, DARK, 0, .041, 0, .629, .082, .486)
	box(body, SILVER, 0, .651, .313, .58, .015, .012)
	sheet(body, kinds, 0, .744, .288, .57, .098)
	sheet(body, mark, -.326, .711, .03, .241, .248, -math.PI * .5)
	for x in ([?]f64{-.326, .326}) {
		box(body, DARK, x, .153, 0, .004, .006, .496)
		box(body, DARK, x, .99, 0, .004, .007, .496)
		for j in -1 ..= 1 {
			box(body, DARK, x, .231 + f64(j) * .022, 0, .004, .007, .28)
		}
	}
	for dir in ([?]f64{-1, 1}) {
		rod(body, SILVER, .141 * dir, .909, .285, .141 * dir, .909, .306, .099, 24)
		rod(body, Paint{0x07090a, .65, .1, 0}, .141 * dir, .909, .305, .141 * dir, .909, .312, .081, 24)
		rod(body, SILVER, .256 * dir, .598, .307, .256 * dir, .598, .316, .011)
	}
}

@(private="package")
install_vending :: proc(g, concourse: ^Node) {
	art := machine_art()
	machine(g, art, 4.55, 1, false)
	sheet(g, label(.Coffee_Advert, .063), .24, 1.43, 5.166, .568, .681)
	machine(g, art, 3.21, 1, true)
	machine(g, art, -28.36, -1, false)
	shop := group(concourse, -CONCOURSE_HALF_WIDTH + .17, 0, 0)
	machine(shop, art, -23.4, 1, true)
	machine(shop, art, -24.72, 1, false)
	kinds, mark := label(.Recycling_Kinds), label(.Recycling_Mark, .058)
	recycle(g, kinds, mark, 5.57, 1)
	recycle(g, kinds, mark, -29.38, -1)
	// A crushed can near the waste bin.
	can := put(g, art.drinks[9].bottle, art.labels, {.501, .029, 5.17}, {.17, .4, 1.58})
	can.scale = {.89, .72, .92}
	rod(g, SILVER, .464, .029, 5.187, .539, .029, 5.154, .026, 12)
}
