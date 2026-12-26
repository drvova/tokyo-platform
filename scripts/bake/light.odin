package bake

import "core:math"
import "core:math/linalg"
import "core:math/rand"

// The light in the station at the fixed time of day of either year.
Station :: struct {
	bvh:       Bvh,
	sky:       Sky,
	sun:       [3]f32, // Towards it.
	sunlight:  [3]f32,
	is_future: bool,
}

// Where the light is measured. Matches the probes in render/, as does the layout of `Probe`s.
CELLS  :: [3]int{32, 12, 224}
@(private)
ORIGIN :: [3]f32{-7.75, -.75, -55.75}
@(private)
PITCH  :: .5

// What arrives from around each of six directions: +X, -X, +Y, -Y, +Z and -Z.
Probe :: [6][3]f32

RAYS :: 384

@(require_results)
station_make :: proc(bvh: Bvh, sky: Sky, is_future: bool) -> Station {
	if is_future {
		// The summer sun sits high behind the viewer's right shoulder. Keep its
		// direction identical in the HDR sky, probe bake, shadows and water.
		return {bvh, sky, linalg.normalize([3]f32{.729, 1, .534}), {9.6, 9.26, 8.12}, true}
	}
	return {bvh, sky, linalg.normalize([3]f32{.55, .245, -.8}), {15.8, 9.18, 4.77}, false}
}

@(require_results)
probe_position :: proc "contextless" (cell: [3]int) -> [3]f32 {
	return ORIGIN + PITCH * linalg.array_cast(cell, f32)
}

// Evenly spread over all directions.
@(require_results)
ray_directions :: proc "contextless" () -> (directions: [RAYS][3]f32) {
	for &direction, i in directions {
		sin, cos := math.sincos(f64(i) * 2.39996323)
		y := 1 - (f64(i) + .5) * 2 / RAYS
		r := math.sqrt(1 - y * y)
		direction = {f32(cos * r), f32(y), f32(sin * r)}
	}
	return
}

// Align the solar disc with the key light, preserving the panorama's horizon.
@(private="file")
sky_radiance :: proc "contextless" (s: ^Station, ray: [3]f32) -> [3]f32 {
	elevation := math.asin(clamp(ray.y, -1, 1))
	turn := (math.atan2(ray.z, ray.x) - math.atan2(s.sun.z, s.sun.x)) / math.TAU
	if s.is_future {
		return sky_sample(s.sky, .595 + turn, .5 + elevation / math.PI)
	}
	sun_height := math.asin(s.sun.y)
	tilt := (sun_height - .0399) * (1 - math.smoothstep(sun_height, 1.55, elevation))
	return sky_sample(s.sky, .60034 + turn, .5 + (elevation - tilt) / math.PI)
}

@(private="file")
surroundings :: proc "contextless" (s: ^Station, ray: [3]f32) -> [3]f32 {
	ground := [3]f32{.12, .18, .14} if s.is_future else {.105, .092, .082}
	tint := [3]f32{1.43, 1.66, 1.86} if s.is_future else {.32, .36, .41}
	sky := linalg.clamp(sky_radiance(s, ray), 0, 3.2) * tint
	return math.lerp(ground, sky, math.smoothstep(f32(-.09), .1, ray.y))
}

// Follow light back over two reflections. Not `ok` if the ray starts inside of something.
@(private="file", require_results)
trace :: proc(s: ^Station, start, direction: [3]f32) -> (light: [3]f32, ok: bool) {
	REFLECTIONS :: 2
	from, towards := start, direction
	weight := [3]f32{1, 1, 1}
	for bounce in 0 ..= REFLECTIONS {
		hit, is_hit := bvh_hit(s.bvh, from, towards, false)
		if !is_hit {
			return light + weight * surroundings(s, towards), true
		}
		if bounce == 0 && hit.from_back && hit.distance < .31 {
			return 0, false
		}
		from += towards * hit.distance + hit.normal * .001
		t := &s.bvh.triangles[hit.triangle]
		light += weight * t.color * t.glow
		weight *= linalg.min(t.color, [3]f32{.84, .84, .84})
		// Transport through the flooded track bed. Narrow moving caustics
		// are resolved at display time, only the average tint belongs here.
		WATER_LEVEL :: -.5
		if s.is_future && from.y < WATER_LEVEL && (abs(from.x) > 4.25 || abs(from.z) > 54) && abs(from.x) < 8.36 {
			EXTINCTION :: [3]f32{.66, .28, .19}
			weight *= linalg.exp(EXTINCTION * (from.y - WATER_LEVEL))
		}
		if cosine := linalg.dot(s.sun, hit.normal); cosine > 0 {
			if _, is_shaded := bvh_hit(s.bvh, from, s.sun, true); !is_shaded {
				light += weight * s.sunlight * (cosine / math.PI)
			}
		}
		// More often along the normal, as matte surfaces reflect.
		y := rand.float32() * 2 - 1
		sin, cos := math.sincos(rand.float32() * math.TAU)
		towards = linalg.normalize(hit.normal + {cos * math.sqrt(1 - y * y), y, sin * math.sqrt(1 - y * y)})
	}
	return light, true
}

// Six clamped cosine lobes. Uses the random generator of the context.
@(require_results)
probe_light :: proc(s: ^Station, directions: ^[RAYS][3]f32, position: [3]f32) -> (probe: Probe) {
	weights: [6]f32
	for direction in directions {
		light := trace(s, position, direction) or_continue
		for along, axis in direction {
			lobe := axis * 2 + int(along < 0)
			probe[lobe] += abs(along) * light
			weights[lobe] += abs(along)
		}
	}
	for &light, lobe in probe {
		// Hardly anything is seen from inside of a wall.
		light = light / weights[lobe] if weights[lobe] > 1 else .06
	}
	return
}
