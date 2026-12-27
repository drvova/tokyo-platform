#+private
package model

import "core:math"
import "core:math/linalg"

// Trees that share their bark and leaves.
Grove :: struct {
	group:        ^Node,
	rand:         Random,
	bark, leaves: ^Material,
	fans:         [8]^Geometry, // Four sprays, folded once for far trees, then twice for near ones.
}

@(private="file")
UP :: [3]f64{0, 1, 0}

@(require_results)
plant_grove :: proc(group: ^Node) -> (grove: Grove) {
	grove = {
		group  = group,
		rand   = 62631,
		bark   = new_material({
			color_map     = File("bark_brown_02"),
			normal_map    = File("bark_brown_02-normal"),
			roughness_map = File("bark_brown_02-depth"),
			depth         = .03,
			relief        = 1.3,
			roughness     = 1,
			organic       = true,
		}),
		leaves = new_material({
			color_map        = picture(.Leaf_Sprays),
			roughness        = .83,
			cutoff           = .31,
			look             = .Crown,
			organic          = true,
			sways            = true,
			two_sided        = true,
			colored_vertices = true,
		}),
	}
	for &fan, i in grove.fans {
		fan = fan_geometry(i % 4, i >= 4)
	}
	return
}

// Slightly folded sprays catch light on different surfaces and break up the
// silhouettes. Less detail is required on the far side of the viaduct.
@(private="file", require_results)
fan_geometry :: proc(variant: int, near: bool) -> ^Geometry {
	m := new_mold()
	n := 2 if near else 1
	for j in 0 ..= n {
		for i in 0 ..= n {
			u, v := f64(i) / f64(n), f64(j) / f64(n)
			x := u - .5
			vertex(&m, {x, v, x * x * .44 - v * v * .21 if near else 0})
			append(&m.uvs, [2]f32{f32((u + f64(variant % 2)) / 2), f32((v + 1 - f64(variant / 2)) / 2)})
			append(&m.colors, narrow(.37 + .63 * v))
			k := j * (n + 1) + i
			if i > 0 && j > 0 {
				triangle(&m, k - n - 2, k - n - 1, k)
				triangle(&m, k - n - 2, k, k - 1)
			}
		}
	}
	return cast_mold(m)
}

// The path as a curve through its points, with `steps` from one to the next.
@(private="file", require_results)
bent :: proc(path: [][3]f64, steps: int) -> [][3]f64 {
	curve := make([dynamic][3]f64, 0, len(path) * steps, context.temp_allocator)
	last := len(path) - 1
	for i in 0 ..< last {
		a, b, c, d := path[max(i - 1, 0)], path[i], path[i + 1], path[min(i + 2, last)]
		for step in 0 ..< steps {
			append(&curve, linalg.catmull_rom(a, b, c, d, f64(step) / f64(steps)))
		}
	}
	append(&curve, path[last])
	return curve[:]
}

// A stem with a wavy outline that gets thinner along its path.
@(private="file")
limb :: proc(grove: ^Grove, path: [][3]f64, base, tip: f64, sides: int) {
	path, sides := path, sides
	if base > .15 {
		path, sides = bent(path, 5), sides * 3
	}
	m := new_mold()
	// The bark is a meter wide. It has to meet itself, and is finer on what is thinner.
	girth := math.TAU * base
	repeats := max(1, math.round(girth))
	distance := 0.0
	normal := [3]f64{1, 0, 0}
	if abs(linalg.normalize(path[1] - path[0]).x) > .85 {
		normal = {0, 0, 1}
	}
	for point, j in path {
		t := f64(j) / f64(len(path) - 1)
		r := tip + (base - tip) * math.pow(1 - t, 1.3)
		if j > 0 {
			distance += linalg.distance(point, path[j - 1])
		}
		tangent := linalg.normalize(path[min(j + 1, len(path) - 1)] - path[max(j - 1, 0)])
		across := linalg.normalize(linalg.cross(tangent, normal))
		normal = linalg.normalize(linalg.cross(across, tangent))
		for k in 0 ..= sides {
			a := math.TAU * f64(k) / f64(sides)
			radius := r * (1 + .105 * math.cos(5 * a + t * 1.86) + .087 * math.sin(3 * a + t))
			vertex(&m, point + normal * (radius * math.cos(a)) + across * (radius * math.sin(a)))
			append(&m.uvs, [2]f32{f32(repeats * f64(k) / f64(sides)), f32(repeats * distance / girth)})
			if k > 0 && j > 0 {
				i := j * (sides + 1) + k
				triangle(&m, i - sides - 2, i - sides - 1, i)
				triangle(&m, i - sides - 2, i, i - 1)
			}
		}
	}
	put(grove.group, cast_mold(m), grove.bark, 0)
}

// Allow overhanging foliage above the roof, never across the platform path.
@(private="file", require_results)
reaches_platform :: proc(spray: ^Node) -> bool {
	if abs(spray.position.x) > 4.3 + 1.6 * spray.scale.y {
		return false
	}
	at := placement(spray)
	for position in spray.geometry.positions {
		corner := at.axes * widen(position) + at.origin
		if abs(corner.x) < 4.3 && corner.y < 4.34 {
			return true
		}
	}
	return false
}

plant_cluster :: proc(grove: ^Grove, at: [3]f64, size: f64, near: bool, count: int, drop := 0.0) {
	rand := &grove.rand
	start := random(rand) * math.TAU
	for i in 0 ..< count {
		around := start + f64(i) * 2.4
		angle := range(rand, .14, 1.65) + drop
		width := range(rand, .69, 1.2) * size
		spray := new_mesh(grove.fans[(4 if near else 0) + pick(rand, 4)], grove.leaves)
		direction := [3]f64{math.sin(angle) * math.cos(around), math.cos(angle), math.sin(angle) * math.sin(around)}
		spray.aim = upright_to(direction) * linalg.quaternion_angle_axis_f64(range(rand, -1.6, 1.6), UP)
		spray.position = at
		spray.scale = {width * range(rand, .73, 1.31), width, width}
		if !reaches_platform(spray) {
			add(grove.group, spray)
		}
	}
}

@(private="file")
roots :: proc(grove: ^Grove, origin: [3]f64, scale: f64) {
	rand := &grove.rand
	for i in 0 ..< 9 {
		a := f64(i) * math.TAU / 9 + random(rand) * .24
		path: [5][3]f64
		path[0] = origin + UP * (.82 * scale)
		for &point, step in path[1:] {
			step := f64(step + 1)
			r := step * .51 * scale
			angle := a + random(rand) * .29
			point = origin + {r * math.cos(angle), (.76 / step - step * .069) * scale, r * math.sin(angle)}
		}
		limb(grove, path[:], .185 * scale, .01, 7)
	}
}

@(private="file")
branch :: proc(grove: ^Grove, path: [][3]f64, radius, size: f64) {
	rand := &grove.rand
	limb(grove, path, radius, .025, 8)
	plant_cluster(grove, path[len(path) - 1], size, true, 7)
	for i in 0 ..< 8 {
		around := f64(i) * 2.4 + random(rand) * .48
		start := path[1 + i % (len(path) - 1)]
		reach := range(rand, .35, .96) * size
		sin, cos := math.sincos(around)
		middle := start + {.51 * reach * sin, reach * range(rand, -.19, .25), .51 * reach * cos}
		end := start + {reach * sin, reach * range(rand, .19, .78), reach * cos}
		limb(grove, {start, middle, end}, radius * .285, .008, 5)
		if random(rand) < .94 {
			plant_cluster(grove, end, size * range(rand, .53, .9), true, 4)
		}
	}
}

// A trunk bends toward the vacant track and splits where the messenger
// wires pass through the fork. Fine lower branches frame the solar gap.
plant_track_tree :: proc(grove: ^Grove, x, z, scale, direction: f64) {
	place :: proc(path: [][3]f64, x, z, scale, direction: f64) {
		for &point in path {
			point = {x + point.x * scale, -1.52 + point.y * scale, z + point.z * scale * direction}
		}
	}
	stem := [?][3]f64{
		{0, -.12, 0}, {.05, .19, .05}, {.16, .78, .06}, {-.03, 1.49, -.16},
		{-.49, 2.6, -.81}, {-.61, 3.44, -1.24}, {-.43, 4.22, -1.53},
		{-.27, 4.94, -1.57}, {-.34, 5.52, -1.14}, {-.78, 6.44, -.81},
		{-.66, 7.44, -.67}, {-.16, 8.21, -.93}, {-.47, 9.03, -.55},
	}
	place(stem[:], x, z, scale, direction)
	limb(grove, stem[:], .485 * scale, .07, 15)
	roots(grove, stem[0], scale)
	Bough :: struct {
		from:         int, // Along the stem.
		path:         [][3]f64,
		radius, size: f64,
	}
	boughs := [?]Bough{
		{5, {{-1.32, 4.15, -1.1}, {-2.02, 4.55, -.71}, {-2.28, 4.73, -.15}, {-2.39, 5.21, .32}}, .206, 1.15},
		{6, {{.19, 4.52, -2.27}, {.64, 4.75, -3.37}, {.75, 5.53, -4.24}}, .17, 1.7},
		{7, {{.46, 5.2, -1.93}, {1.29, 5.09, -2.66}, {2.29, 5.81, -3.27}}, .149, 1.42},
		{7, {{-1.14, 5.45, -2.36}, {-1.88, 5.61, -3.47}, {-2.42, 6.45, -3.82}}, .163, 1.68},
		{8, {{-1.05, 5.73, -.04}, {-1.84, 5.32, .72}, {-2.06, 5.52, 1.63}}, .143, 1.35},
	}
	for bough in boughs {
		path: [5][3]f64
		path[0] = stem[bough.from]
		count := 1 + copy(path[1:], bough.path)
		place(path[1:count], x, z, scale, direction)
		branch(grove, path[:count], bough.radius * scale, bough.size * scale)
	}
	for i in 0 ..< 6 {
		a := 2.4 * f64(i)
		start := stem[8 + i % 4]
		arm := [3]f64{math.cos(a) * scale, range(&grove.rand, .18, .54) * scale, math.sin(a) * scale}
		branch(grove, {start, start + arm * 1.39, start + arm * 2.69 + UP * scale}, .14 * scale, 1.85 * scale)
	}
	plant_cluster(grove, stem[12], 1.91 * scale, true, 11)
	for point in stem[1:5] {
		plant_cluster(grove, point, .56 * scale, true, 5)
	}
}

plant_tree :: proc(grove: ^Grove, x, y, z, height: f64, sparse := false) {
	rand := &grove.rand
	slope := range(rand, -.133, .133)
	wave := random(rand) * math.TAU
	radius := height * range(rand, .017, .041)
	stem: [7][3]f64
	for &point, i in stem {
		t := f64(i) / 6
		point = {
			x + height * t * (slope + .053 * math.sin(wave + f64(i) * 1.45)),
			y + height * t * .86,
			z + t * height * .079 * math.cos(wave + f64(i)),
		}
	}
	limb(grove, stem[:], radius, radius * .115, 5 if sparse else 8)
	boughs := 7 if sparse else 13
	width := range(rand, .18, .33) * height
	for i in 0 ..< boughs {
		t := f64(i) / f64(boughs)
		start := stem[2 + int(t * 4)]
		angle := wave + f64(i) * 2.4
		r := width * range(rand, .71, 1.21) * (1 - t * .56)
		end := start + {r * math.cos(angle), height * range(rand, .115, .235), r * math.sin(angle)}
		bend := linalg.lerp(start, end, .55)
		bend.y -= .065 * height
		limb(grove, {start, bend, end}, radius * (.51 - t * .23), radius * .053, 4 if sparse else 5)
		plant_cluster(grove, end, height * range(rand, .19, .29), false, 5 if sparse else 7)
		if !sparse && i % 2 == 0 {
			plant_cluster(grove, bend, height * .19, false, 4)
		}
	}
	plant_cluster(grove, stem[6], height * .257, false, 7)
}

plant_vine :: proc(grove: ^Grove, path: [][3]f64) {
	limb(grove, path, .051, .018, 5)
}
