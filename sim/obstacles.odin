package sim

import "core:math"

import "../stairs"

MAX_OBSTACLES :: 256
PLAYER_RADIUS :: 0.248

// Footprint centred on `x, z` with half extents `w, d`, standing on `base`.
Obstacle :: struct {
	x, z, w, d, height: f64,
	base:               f64,
}

Obstacles :: [dynamic; MAX_OBSTACLES]Obstacle

// Where the player's feet are. `height` is where they were before.
@(require_results)
ground :: proc "contextless" (at: [2]f64, height: f64) -> f64 {
	switch {
	case !stairs.is_below(at, height): return 0
	case stairs.is_beside(at):         return stairs.FLOOR
	}
	return stairs.slope(at.y)
}

// The same for a single foot, which stands on a step.
@(require_results)
foothold :: proc "contextless" (at: [2]f64, height: f64) -> f64 {
	switch {
	case !stairs.is_below(at, height): return 0
	case stairs.is_beside(at):         return stairs.FLOOR
	}
	return stairs.tread(at.y)
}

// Push a disc of PLAYER_RADIUS out of the walls and of every obstacle in turn that is not
// far above or below somebody who stands at `height`.
@(require_results)
constrain :: proc "contextless" (obstacles: []Obstacle, position: [2]f64, height: f64) -> [2]f64 {
	KNEE, HEAD :: .35, 1.5
	p := position
	p.x = clamp(p.x, -3.433, 3.433)
	p.y = clamp(p.y, -53.34, 53.34)
	for o in obstacles {
		if o.base > height + HEAD || o.base + o.height < height + KNEE {
			continue
		}
		nearest := [2]f64{clamp(p.x, o.x - o.w, o.x + o.w), clamp(p.y, o.z - o.d, o.z + o.d)}
		offset := p - nearest
		squared := offset.x * offset.x + offset.y * offset.y
		if squared >= PLAYER_RADIUS * PLAYER_RADIUS || squared == 0 {
			continue
		}
		p += offset * (PLAYER_RADIUS / math.sqrt(squared) - 1)
	}
	return p
}
