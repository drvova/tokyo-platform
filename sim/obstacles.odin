package sim

import "core:math"

MAX_OBSTACLES :: 256
PLAYER_RADIUS :: 0.248

// Footprint centred on `x, z` with half extents `w, d`.
Obstacle :: struct {
	x, z, w, d, height: f64,
}

Obstacles :: [dynamic; MAX_OBSTACLES]Obstacle

// Push a disc of PLAYER_RADIUS out of the walls and every obstacle in turn.
@(require_results)
constrain :: proc "contextless" (obstacles: []Obstacle, position: [2]f64) -> [2]f64 {
	p := position
	p.x = clamp(p.x, -3.433, 3.433)
	p.y = clamp(p.y, -53.34, 53.34)
	for o in obstacles {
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
