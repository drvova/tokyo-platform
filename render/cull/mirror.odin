package cull

import "core:math"
import "core:math/linalg"

// Level water that a mirror is drawn for.
Pool :: struct {
	low, high: [2]f32, // In x and z.
}

// Pixels of an image, from its top left corner.
Area :: struct {
	low, high: [2]f32,
}

// Boxes around whatever `texels` are at least `threshold`, in rows of `columns` that cover
// `low` to `high`. Each leaves a texel around, for filtering.
@(require_results)
pools_of :: proc(texels: []u8, columns: int, threshold: u8, low, high: [2]f32) -> []Pool {
	BAND :: 48 // Rows.
	rows := len(texels) / columns
	pools := make([dynamic]Pool)
	for y := 0; y < rows; y += BAND {
		for half in 0 ..< 2 {
			first, last := columns, -1
			for row in y ..< min(y + BAND, rows) {
				for x in half * columns / 2 ..< (half + 1) * columns / 2 {
					if texels[row * columns + x] >= threshold {
						first, last = min(first, x), max(last, x)
					}
				}
			}
			if last >= 0 {
				size := (high - low) / {f32(columns), f32(rows)}
				append(&pools, Pool{
					low + {f32(first - 1), f32(y - 1)} * size,
					low + {f32(last + 2), f32(y + BAND + 1)} * size,
				})
			}
		}
	}
	return pools[:]
}

// Steepest waves of the tracks' water and of a puddle, as water.wgsl has them, with the
// rain that drips from the canopy.
STEEPEST_FLOOD  :: .093 / math.SQRT_TWO + STEEPEST_DRIP
STEEPEST_PUDDLE :: .33 * .093 / math.SQRT_TWO + STEEPEST_DRIP
@(private)
STEEPEST_DRIP   :: .023 * 1.44

// How long the ring around a footstep lasts.
@(private)
RING_LIFE :: 1.68

// What a mirror image of `size` pixels needs for `pools`, which lie at `level`. Nil when
// none is in view. `clip` and `eye` are the mirrored camera's, and `projection` part of
// `clip`. `steepest` bounds the slope of the waves. Each of `footsteps`, its x and z and
// then when it fell, adds to that until some time after.
@(require_results)
footprint :: proc(
	pools: []Pool,
	level, steepest: f32,
	footsteps: [][4]f32,
	time: f32,
	clip, projection: matrix[4, 4]f32,
	eye: [3]f32,
	size: [2]f32,
) -> (area: Area, ok: bool) {
	lens := [2]f32{projection[0, 0], projection[1, 1]}
	// Of a direction of unit length, at the corner of the view.
	least_depth := 1 / linalg.length([3]f32{1, 1 / lens.x, 1 / lens.y})
	spread := [2]f32{math.hypot(lens.x, 1), math.hypot(lens.y, 1)}
	view := view_of(clip, eye, min(f32))
	low, high: [2]f32 = 1, -1
	for pool in pools {
		b := Bounds{{pool.low.x, level, pool.low.y}, {pool.high.x, level, pool.high.y}}
		if !sees(view, b) {
			continue
		}
		slope := steepest
		for step in footsteps {
			if time - step.z < RING_LIFE {
				away := distance_to(b, {step.x, level, step.y})
				slope += .13 * 1.44 * math.exp(-6 * max(0, away - 1.52))
			}
		}
		// A reflected ray turns by up to twice the slope of the wave.
		turn := 2 * slope * (1 - .83 * math.smoothstep(f32(6), 25, distance_to(b, eye)))
		margin := turn / max(least_depth - turn, .001) * spread
		for corner in 0 ..< 4 {
			x := pool.low.x if corner % 2 == 0 else pool.high.x
			z := pool.low.y if corner / 2 == 0 else pool.high.y
			at := clip * [4]f32{x, level, z, 1}
			if at.w <= 0 {
				return {{}, size}, true
			}
			low = linalg.min(low, at.xy / at.w - margin)
			high = linalg.max(high, at.xy / at.w + margin)
		}
	}
	return area_between(low, high, size)
}

// What a mirror image of `size` pixels needs for the flat mirror with these `corners`. Nil when it
// is not in view. `clip` is the mirrored camera's.
@(require_results)
outline :: proc(corners: [][3]f32, clip: matrix[4, 4]f32, size: [2]f32) -> (area: Area, ok: bool) {
	low, high: [2]f32 = max(f32), min(f32)
	hidden := 0
	for corner in corners {
		at := clip * [4]f32{corner.x, corner.y, corner.z, 1}
		if at.w <= 0 {
			hidden += 1
			continue
		}
		low = linalg.min(low, at.xy / at.w)
		high = linalg.max(high, at.xy / at.w)
	}
	switch hidden {
	case 0:            return area_between(low, high, size)
	case len(corners): return
	}
	return {{}, size}, true
}

// The pixels between two points in clip space.
@(private="file", require_results)
area_between :: proc(low, high, size: [2]f32) -> (area: Area, ok: bool) {
	if high.x <= low.x || high.y <= low.y {
		return
	}
	// Rows run downwards. Two more pixels let the image be filtered.
	area.low = linalg.max(linalg.floor([2]f32{low.x + 1, 1 - high.y} * size / 2) - 2, 0)
	area.high = linalg.min(linalg.ceil([2]f32{high.x + 1, 1 - low.y} * size / 2) + 2, size)
	return area, area.high.x > area.low.x && area.high.y > area.low.y
}

// Takes clip space for the whole of an image to that for only `area` of it.
@(require_results)
crop :: proc(area: Area, size: [2]f32) -> matrix[4, 4]f32 {
	extent := area.high - area.low
	scale := size / extent
	shift := (size - area.low - area.high) / extent
	return {
		scale.x, 0, 0, shift.x,
		0, scale.y, 0, -shift.y,
		0, 0, 1, 0,
		0, 0, 0, 1,
	}
}
