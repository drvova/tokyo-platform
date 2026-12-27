package model

import "core:math"

Random :: distinct u32

// From 0 up to 1.
random :: proc "contextless" (state: ^Random) -> f64 {
	state^ = state^ * 1664525 + 1013904223
	return f64(state^) / (1 << 32)
}

@(private)
range :: proc(state: ^Random, low, high: f64) -> f64 {
	return low + random(state) * (high - low)
}

// An index below `count`.
@(private)
pick :: proc(state: ^Random, count: int) -> int {
	return int(random(state) * f64(count))
}

// Between `low` and `high`, and always the same for what is at `place`. Unlike `random` it leaves alone
// what comes after it.
@(private)
seeded :: proc(place: [3]f64, low, high: f64) -> f64 {
	state := Random(2026)
	for meters in place {
		state ~= Random(i32(math.round(meters * 1000)))
		random(&state)
	}
	return range(&state, low, high)
}
