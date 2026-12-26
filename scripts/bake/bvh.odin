package bake

import "core:math/linalg"

// The browser hands them over as they are.
Triangle :: struct {
	corners: [3][3]f32,
	color:   [3]f32, // Reflected in linear light.
	glow:    f32, // How much of that color it gives off itself.
}

#assert(size_of(Triangle) == 52)

// The triangles in boxes in boxes, for rays to find.
Bvh :: struct {
	nodes:     [dynamic]Node,
	triangles: []Triangle, // Ordered for the leaves.
}

// Either a leaf with `count` triangles from `first`, or a branch of the nodes `first` and
// `first + 1`.
@(private)
Node :: struct {
	using box:    Box,
	first, count: u32,
}

@(private)
Box :: struct {
	low, high: [3]f32,
}

@(private)
EMPTY :: Box{max(f32), min(f32)}

// Deeper nodes stay leaves, so that rays need no more room than this.
@(private)
MAX_DEPTH :: 48

@(private)
join :: proc "contextless" (a, b: Box) -> Box {
	return {linalg.min(a.low, b.low), linalg.max(a.high, b.high)}
}

@(private)
half_area :: proc "contextless" (b: Box) -> f32 {
	e := b.high - b.low
	return e.x * e.y + e.y * e.z + e.z * e.x
}

@(private)
triangle_box :: proc "contextless" (t: Triangle) -> Box {
	a, b, c := expand_values(t.corners)
	return {linalg.min(a, b, c), linalg.max(a, b, c)}
}

// Reorders `triangles`, and keeps them.
@(require_results)
bvh_make :: proc(triangles: []Triangle) -> (bvh: Bvh) {
	bvh.triangles = triangles
	append(&bvh.nodes, Node{count = u32(len(triangles))})
	split(&bvh, 0, 0)
	return
}

bvh_destroy :: proc(bvh: ^Bvh) {
	delete(bvh.nodes)
}

// Split where the rays that hit a side are likely to have the least to test, which grows
// with its area and its triangles.
@(private="file")
split :: proc(bvh: ^Bvh, index: u32, depth: int) {
	BINS :: 16
	LEAF :: 4
	node := bvh.nodes[index]
	triangles := bvh.triangles[node.first:][:node.count]

	node.box = EMPTY
	centers := EMPTY
	for t in triangles {
		box := triangle_box(t)
		center := (box.low + box.high) / 2
		node.box = join(node.box, box)
		centers = join(centers, {center, center})
	}
	bvh.nodes[index] = node
	if len(triangles) <= LEAF || depth == MAX_DEPTH {
		return
	}

	bin_of :: proc "contextless" (t: Triangle, centers: Box, axis: int) -> int {
		box := triangle_box(t)
		center := (box.low[axis] + box.high[axis]) / 2
		return min(int((center - centers.low[axis]) / (centers.high[axis] - centers.low[axis]) * BINS), BINS - 1)
	}
	best_cost, best_axis, best_bin := max(f32), -1, 0
	for axis in 0 ..< 3 {
		if centers.low[axis] == centers.high[axis] {
			continue
		}
		boxes: [BINS]Box = EMPTY
		counts: [BINS]int
		for t in triangles {
			bin := bin_of(t, centers, axis)
			boxes[bin] = join(boxes[bin], triangle_box(t))
			counts[bin] += 1
		}
		costs_after: [BINS]f32 // Of all bins from this one on.
		after, count := EMPTY, 0
		#reverse for box, bin in boxes {
			after = join(after, box)
			count += counts[bin]
			costs_after[bin] = half_area(after) * f32(count) if count > 0 else 0
		}
		before := EMPTY
		count = 0
		for bin in 1 ..< BINS {
			before = join(before, boxes[bin - 1])
			count += counts[bin - 1]
			if count == 0 || count == len(triangles) {
				continue
			}
			if cost := half_area(before) * f32(count) + costs_after[bin]; cost < best_cost {
				best_cost, best_axis, best_bin = cost, axis, bin
			}
		}
	}
	if best_axis < 0 {
		return // They all have the same center.
	}

	middle := 0
	for &t in triangles {
		if bin_of(t, centers, best_axis) < best_bin {
			t, triangles[middle] = triangles[middle], t
			middle += 1
		}
	}
	left := u32(len(bvh.nodes))
	append(&bvh.nodes, Node{first = node.first, count = u32(middle)})
	append(&bvh.nodes, Node{first = node.first + u32(middle), count = node.count - u32(middle)})
	bvh.nodes[index].first = left
	bvh.nodes[index].count = 0
	split(bvh, left, depth + 1)
	split(bvh, left + 1, depth + 1)
}

Hit :: struct {
	distance:  f32,
	triangle:  int,
	normal:    [3]f32, // Towards where the ray comes from.
	from_back: bool, // Of the triangle, whose corners run clockwise from there.
}

// What a ray meets first, or with `any_hit` anything it meets.
@(require_results)
bvh_hit :: proc "contextless" (bvh: Bvh, from, towards: [3]f32, $any_hit: bool) -> (hit: Hit, ok: bool) {
	enter :: #force_inline proc "contextless" (box: Box, from, inverse: [3]f32, nearest: f32) -> f32 {
		a := (box.low - from) * inverse
		b := (box.high - from) * inverse
		near := max(min(a.x, b.x), min(a.y, b.y), min(a.z, b.z), 0)
		far := min(max(a.x, b.x), max(a.y, b.y), max(a.z, b.z), nearest)
		return near if near <= far else max(f32)
	}
	Waiting :: struct {
		node:     u32,
		distance: f32,
	}
	inverse := 1 / towards
	hit.distance = max(f32)
	waiting: [MAX_DEPTH + 1]Waiting
	count := 0
	node := &bvh.nodes[0]
	if enter(node.box, from, inverse, hit.distance) == max(f32) {
		return
	}
	for {
		if node.count == 0 {
			near, far := Waiting{node = node.first}, Waiting{node = node.first + 1}
			near.distance = enter(bvh.nodes[near.node].box, from, inverse, hit.distance)
			far.distance = enter(bvh.nodes[far.node].box, from, inverse, hit.distance)
			if far.distance < near.distance {
				near, far = far, near
			}
			if near.distance < max(f32) {
				if far.distance < max(f32) {
					waiting[count] = far
					count += 1
				}
				node = &bvh.nodes[near.node]
				continue
			}
		}
		for &t, i in bvh.triangles[node.first:][:node.count] {
			// Closes the seams between triangles.
			TOLERANCE :: -1e-5
			edge1, edge2 := t.corners[1] - t.corners[0], t.corners[2] - t.corners[0]
			normal := linalg.cross(edge1, edge2)
			facing := -linalg.dot(towards, normal)
			offset := from - t.corners[0]
			distance := linalg.dot(offset, normal) / facing
			if !(distance >= TOLERANCE && distance < hit.distance) {
				continue
			}
			across := linalg.cross(offset, towards)
			u := linalg.dot(edge2, across) / facing
			v := -linalg.dot(edge1, across) / facing
			if !(u >= TOLERANCE && v >= TOLERANCE && 1 - u - v >= TOLERANCE) {
				continue
			}
			hit = {distance, int(node.first) + i, normal, facing < 0}
			ok = true
			when any_hit {
				return
			}
		}
		for {
			if count == 0 {
				if ok {
					hit.normal = linalg.normalize(-hit.normal if hit.from_back else hit.normal)
				}
				return
			}
			count -= 1
			if waiting[count].distance < hit.distance {
				node = &bvh.nodes[waiting[count].node]
				break
			}
		}
	}
}
