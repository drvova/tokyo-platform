// How much of the station the window shows, and in how many pixels.
package screen

import "core:math"

// The largest texture or canvas that every WebGPU device has.
@(private)
LARGEST :: 8192

Fit :: struct {
	size: [2]u32, // Of the canvas, in pixels.
	fov:  f64, // Vertical, in degrees.
}

// `window` is in CSS pixels, each of them `density` pixels of the screen. The visitor may
// have chosen to draw `chosen` pixels for each instead, unless it is zero.
@(require_results)
fit :: proc "contextless" (window: [2]f64, density, chosen: f64, is_phone: bool) -> Fit {
	scale := chosen
	if is_phone || chosen == 0 {
		// What the GPU is likely to keep up with.
		densest := 1.35 if is_phone else 1.6
		pixels := 1_250_000.0 if is_phone else 3_500_000.0
		scale = min(densest, density, math.sqrt(pixels / (window.x * window.y)))
	}
	scale = min(scale, LARGEST / max(window.x, window.y))

	// Upright windows see more above and below, to not lose too much of the sides.
	aspect := window.x / window.y
	fov := clamp(68 + (1 - aspect) * 28, 67, 84) if aspect < 1 else clamp(68 - (aspect - 1) * 9, 52, 67)
	return {{u32(math.ceil(window.x * scale)), u32(math.ceil(window.y * scale))}, fov}
}
