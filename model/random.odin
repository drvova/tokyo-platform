package model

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
