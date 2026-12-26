package render

// The page's generator, `random` in src/parts.ts, so that both scatter alike.
@(private)
Random :: distinct u32

// From 0 up to 1.
@(private)
random :: proc "contextless" (state: ^Random) -> f64 {
	state^ = state^ * 1664525 + 1013904223
	return f64(state^) / (1 << 32)
}
