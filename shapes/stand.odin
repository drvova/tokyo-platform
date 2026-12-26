package shapes

import "core:math"
import "core:math/linalg"
import "core:slice"

// Move and scale a shape to stand on `floor`, about as high as a person. Files do not tell
// their unit.
stand :: proc(shape: ^Shape, floor: [3]f32) {
	HEIGHT :: 1.7
	WIDEST_SHAPE :: 2.4
	flip: [3]f32 = {1, -1, -1} if shape.is_upside_down else 1
	low, high: [3]f32
	if len(shape.splats) > 0 {
		low, high = bounds(shape.splats, offset_of(Splat, center))
	} else {
		low, high = bounds(shape.vertices, offset_of(Vertex, position))
	}
	low, high = linalg.min(low * flip, high * flip), linalg.max(low * flip, high * flip)
	extent := linalg.max(high - low, math.F32_EPSILON)
	scale := min(HEIGHT / extent.y, WIDEST_SHAPE / max(extent.x, extent.z))
	shift := floor - scale * [3]f32{(low.x + high.x) / 2, low.y, (low.z + high.z) / 2}
	shape.low, shape.high = low * scale + shift, high * scale + shift
	for &s in shape.splats {
		s.center = s.center * flip * scale + shift
		s.variance *= scale * scale
		s.covariance *= [3]f32{flip.x * flip.y, flip.x * flip.z, flip.y * flip.z} * scale * scale
	}
	for &v in shape.vertices {
		v.position = v.position * flip * scale + shift
		v.normal *= flip
	}
}

// Leaves out the farthest hundredth of splats on each side, as trained ones have strays.
@(private, require_results)
bounds :: proc(points: []$T, offset: uintptr) -> (low, high: [3]f32) {
	MOST_SAMPLES :: 50_000
	step := max(1, len(points) / MOST_SAMPLES)
	samples := make([]f32, (len(points) + step - 1) / step, context.temp_allocator)
	for axis in 0 ..< 3 {
		for &sample, i in samples {
			at := (^[3]f32)(uintptr(&points[i * step]) + offset)
			sample = at[axis]
		}
		slice.sort(samples)
		strays := 0 when T == Vertex else len(samples) / 100
		low[axis], high[axis] = samples[strays], samples[len(samples) - 1 - strays]
	}
	return
}
