package model

import "core:math"

// The scans that scripts/wear.py made even: what a real surface does to a plain one. The renderer
// lays them on everything painted and on walls. After them come the sculpts of scripts/relief.js,
// whose brightness is their true height.

// Counts from one, in the order of texture-sources/wear/textureholic.txt. Zero for none.
Scan :: distinct u8

// What a scan suits.
Scan_Kind :: enum {
	Metal, // Scratches, dust, and streaks as from a brush.
	Enamel, // Flakes, runs and rows.
	Mineral, // Paper like plaster, creases, bark and rock.
	Cloth, // Weaves, wrinkles, and printed waves.
	Sculpted, // As in `Sculpt`.
}

Sculpt :: enum {
	Boards, // Concrete cast between boards.
	Gravel, // Washed out of concrete.
	Trowel, // Plaster in strokes. It cracks and comes off.
	Dressed, // Stone worked with a pick. Paint on it flakes.
	// What the renderer makes of the last two in 2126.
	Plaster,
	Flakes,
	// For metal.
	Blisters, // Rust below its paint.
	Pits, // Rust without any.
}

@(rodata)
scan_counts := [Scan_Kind]int {
	.Metal    = 41,
	.Enamel   = 22,
	.Mineral  = 26,
	.Cloth    = 15,
	.Sculpted = len(Sculpt),
}

// One of a kind, always the same for a `seed`.
@(require_results)
scan :: proc(kind: Scan_Kind, seed: u32) -> Scan {
	first := 1
	for count, other in scan_counts {
		if other == kind {
			return Scan(first + int(seed % u32(count)))
		}
		first += count
	}
	unreachable()
}

@(require_results)
sculpt :: proc(sculpt: Sculpt) -> Scan {
	return scan(.Sculpted, u32(sculpt))
}

// Moulded plastic and powder coating, which get scratched and dusty but do not flake.
@(private, require_results)
is_coated :: proc(paint: Paint) -> bool {
	return paint.metalness <= .2 && paint.roughness <= .5
}

@(private, require_results)
kind_of :: proc(paint: Paint) -> Scan_Kind {
	light := linear(paint.color)
	switch {
	case paint.metalness >= .4, is_coated(paint):
		return .Metal
	case paint.metalness > .12 && paint.roughness >= .8:
		return .Sculpted // Too rough for anything but rust.
	case paint.metalness > .12:
		return .Enamel
	case light.r * .2126 + light.g * .7152 + light.b * .0722 < .1 && paint.roughness < .95:
		return .Cloth
	case paint.roughness >= .65:
		return .Sculpted
	}
	return .Mineral
}

// What lies on a part. Parts of one color that stand together share it.
@(private, require_results)
scan_of :: proc(paint: Paint, at: [3]f64) -> Scan {
	if paint.glow > 0 {
		return 0
	}
	STRETCH :: [3]f64{4, 5, 6}
	seed := u32(paint.color)
	for x in at / STRETCH {
		seed = (seed ~ u32(i32(math.floor(x)))) * 0x9e3779b1
		seed ~= seed >> 15
	}
	kind := kind_of(paint)
	if kind == .Sculpted {
		if paint.metalness > .12 {
			return sculpt(.Blisters if seed % 2 == 0 else .Pits)
		}
		// Nobody paints washed gravel.
		PAINTED :: [?]Sculpt{.Boards, .Trowel, .Dressed}
		painted := PAINTED
		if pick := seed % (len(PAINTED) + 1); pick < len(PAINTED) {
			return sculpt(painted[pick])
		}
		return scan(.Mineral, seed / (len(PAINTED) + 1))
	}
	return scan(kind, seed)
}
