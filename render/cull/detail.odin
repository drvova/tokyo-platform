package cull

import "base:intrinsics"
import "core:math"
import "core:math/bits"
import "core:math/linalg"
import "core:slice"

/*
Levels of detail that change a little at a time, after Karis's virtual geometry.

A mesh is split into clusters. A few neighbors together are made coarser and split again,
until nothing more can go. Each cluster knows how far it is from what it stands for, and how
far that would be of what stands for it. It is drawn where the first cannot be told and the
second could be, which holds for exactly one cluster along every line of descent. Clusters
that are made coarser together change together, and keep the border to their neighbors, so
that nothing opens between them.

The station is made of small separate parts more than of large smooth ones. A part that is
smaller than the error goes altogether.
*/

// How far something is from what it stands for, all of which is within a sphere.
Detail :: struct {
	center:        [3]f32,
	radius, error: f32, // In meters.
}

// Stands for all, so that nothing coarser is ever drawn instead.
COARSEST :: Detail{error = math.INF_F32}

@(private)
CLUSTER :: 128 // Triangles at most.
@(private)
GROUP :: 4 // Clusters that are made coarser together.
@(private)
MOST_LEVELS :: 16
// Each corner of a group's triangles can be a point of its own.
@(private)
MOST_POINTS :: CLUSTER * GROUP * 3

// Whether the camera cannot tell `d` from what it stands for.
@(require_results)
is_fine :: proc(v: View, d: Detail) -> bool {
	away := max(linalg.distance(v.eye, d.center) - d.radius, 0)
	return d.error <= away * v.tolerance
}

// Split a mesh into clusters of all levels. Returns their indices, into the same vertices.
// A corner that moves takes the vertex there that is most `alike`, if any is more than zero.
// What nobody within `EYES` can see from its front is not made coarser if `can_turn_away`.
@(require_results)
clusters :: proc(
	vertices: []$V,
	indices: []u32,
	alike: proc(a, b: V) -> f32,
	can_turn_away: bool,
) -> (chunks: []Chunk, sorted: []u32) where intrinsics.type_has_field(V, "position") {
	corners := make([dynamic]u32, 0, len(indices) * 2)
	list := make([dynamic]Chunk, 0, len(indices) / (3 * CLUSTER) * 5 / 2 + 1)
	points, count := weld(vertices)
	defer delete(points)

	front := split_turned(vertices, indices, can_turn_away)
	arrange(vertices, points, count, indices[:front])
	append_clusters(&corners, &list, vertices, indices[:front], {})
	// Those of the level before that still have something to lose.
	level := make([dynamic]int, len(list))
	defer delete(level)
	for &c, i in level {
		c = i
	}
	next := make([dynamic]int)
	defer delete(next)

	owners := make([]u32, count)
	defer delete(owners)
	g := new(Coarsener)
	defer free(g)
	g.places = make([]u32, count)
	defer delete(g.places)

	for depth in 1 ..= MOST_LEVELS {
		if len(level) < 2 {
			break
		}
		// Shifted at every other level, so that no border stays for long.
		first := depth % 2 * GROUP / 2
		group_end :: proc(first, i, count: int) -> int {
			return min(first if i < first else i + GROUP, count)
		}
		MANY :: max(u32)
		slice.zero(owners)
		// What is not made coarser anymore keeps its border too.
		for c in list {
			if c.coarser == COARSEST {
				for corner in corners[c.first:][:c.count] {
					owners[points[corner]] = MANY
				}
			}
		}
		for i, group := 0, u32(1); i < len(level); group += 1 {
			end := group_end(first, i, len(level))
			for c in level[i:end] {
				for corner in corners[list[c].first:][:list[c].count] {
					owner := &owners[points[corner]]
					owner^ = group if owner^ == 0 || owner^ == group else MANY
				}
			}
			i = end
		}

		clear(&next)
		for i := 0; i < len(level); {
			end := group_end(first, i, len(level))
			members := level[i:end]
			i = end
			from: [dynamic; CLUSTER * GROUP * 3]u32
			inherited: f32
			sphere := NOWHERE
			for c in members {
				append(&from, ..corners[list[c].first:][:list[c].count])
				inherited = max(inherited, list[c].own.error)
				sphere = {linalg.min(sphere.low, list[c].low), linalg.max(sphere.high, list[c].high)}
			}
			kept, error := coarsen(g, vertices, points, owners, from[:], alike)
			if len(kept) * 20 > len(from) * 17 {
				for c in members {
					list[c].coarser = COARSEST
				}
				continue
			}
			made := Detail{center = (sphere.low + sphere.high) / 2, error = inherited + error}
			for c in members {
				own := list[c].own
				made.radius = max(
					made.radius,
					linalg.distance(made.center, own.center) + own.radius,
					linalg.distance(made.center, (list[c].low + list[c].high) / 2) + linalg.distance(list[c].low, list[c].high) / 2,
				)
			}
			for c in members {
				list[c].coarser = made
			}
			before := len(list)
			append_clusters(&corners, &list, vertices, kept, made)
			for c in before ..< len(list) {
				append(&next, c)
			}
		}
		level, next = next, level
	}
	for c in level {
		list[c].coarser = COARSEST
	}

	if front < len(indices) {
		b := NOWHERE
		for index in indices[front:] {
			b = include(b, vertices[index].position)
		}
		append(&list, Chunk{
			bounds      = b,
			first       = u32(len(corners)),
			count       = u32(len(indices) - front),
			turned_away = true,
			coarser     = COARSEST,
		})
		append(&corners, ..indices[front:])
	}
	return list[:], corners[:]
}

// Move the triangles that are turned away to the end. Returns how many indices come before.
@(private, require_results)
split_turned :: proc(vertices: []$V, indices: []u32, can_turn_away: bool) -> (front: int) {
	if !can_turn_away {
		return len(indices)
	}
	turned := make([dynamic]u32)
	defer delete(turned)
	for i := 0; i < len(indices); i += 3 {
		corner := [3]u32{indices[i], indices[i + 1], indices[i + 2]}
		if turns_away({vertices[corner[0]].position, vertices[corner[1]].position, vertices[corner[2]].position}) {
			append(&turned, corner[0], corner[1], corner[2])
		} else {
			copy(indices[front:], corner[:])
			front += 3
		}
	}
	copy(indices[front:], turned[:])
	return
}

// Number the places that vertices are at.
@(private, require_results)
weld :: proc(vertices: []$V) -> (points: []u32, count: int) {
	points = make([]u32, len(vertices))
	size := 1 << uint(bits.log2(uint(max(len(vertices), 1))) + 2)
	table := make([]u32, size) // One more than a vertex.
	defer delete(table)
	for v, i in vertices {
		// Both zeros are one place.
		p := v.position + 0
		word := transmute([3]u32)p
		h := (word.x * 0x9e3779b1) ~ (word.y * 0x85ebca77) ~ (word.z * 0xc2b2ae3d)
		h = (h ~ h >> 15) * 0x2c1b3c6d
		h ~= h >> 13
		for slot := int(h) & (size - 1);; slot = (slot + 1) & (size - 1) {
			if table[slot] == 0 {
				table[slot] = u32(i + 1)
				points[i] = u32(count)
				count += 1
				break
			}
			if vertices[table[slot] - 1].position == v.position {
				points[i] = points[table[slot] - 1]
				break
			}
		}
	}
	return
}

@(private, require_results)
find_root :: proc(parents: []$T, i: T) -> T {
	i := i
	for parents[i] != i {
		parents[i] = parents[parents[i]]
		i = parents[i]
	}
	return i
}

// Sort triangles along a curve that stays near itself. Those of a small part stay together.
@(private)
arrange :: proc(vertices: []$V, points: []u32, count: int, indices: []u32) {
	SMALL :: 96 // Triangles.
	Part :: struct {
		using box: Bounds,
		size:      int,
	}
	parents := make([]u32, count)
	defer delete(parents)
	for &parent, i in parents {
		parent = u32(i)
	}
	for i := 0; i < len(indices); i += 3 {
		a := find_root(parents, points[indices[i]])
		for corner in indices[i + 1:][:2] {
			b := find_root(parents, points[corner])
			parents[b] = a
		}
	}
	parts := make([]Part, count)
	defer delete(parts)
	for &part in parts {
		part.box = NOWHERE
	}
	whole_box := NOWHERE
	for i := 0; i < len(indices); i += 3 {
		part := &parts[find_root(parents, points[indices[i]])]
		part.size += 1
		for corner in indices[i:][:3] {
			part.box = include(part.box, vertices[corner].position)
			whole_box = include(whole_box, vertices[corner].position)
		}
	}
	// The place on the curve, then the triangle.
	AXIS_BITS, TRIANGLE_BITS :: 14, 22
	assert(len(indices) / 3 < 1 << TRIANGLE_BITS)
	keys := make([]u64, len(indices) / 3)
	defer delete(keys)
	extent := whole_box.high - whole_box.low
	scale := f32(1 << AXIS_BITS - 1) / max(extent.x, extent.y, extent.z, 1e-6)
	for &key, t in keys {
		corners := indices[t * 3:][:3]
		part := parts[find_root(parents, points[corners[0]])]
		at := (part.low + part.high) / 2
		if part.size > SMALL {
			at = (vertices[corners[0]].position + vertices[corners[1]].position + vertices[corners[2]].position) / 3
		}
		cell := linalg.array_cast((at - whole_box.low) * scale, u64)
		for x, axis in cell {
			for bit in uint(0) ..< AXIS_BITS {
				key |= (x >> bit & 1) << (bit * 3 + uint(axis) + TRIANGLE_BITS)
			}
		}
		key |= u64(t)
	}
	slice.sort(keys)
	sorted := make([]u32, len(indices))
	defer delete(sorted)
	for key, t in keys {
		copy(sorted[t * 3:], indices[(key & (1 << TRIANGLE_BITS - 1)) * 3:][:3])
	}
	copy(indices, sorted)
}

// Split triangles in their order.
@(private)
append_clusters :: proc(corners: ^[dynamic]u32, list: ^[dynamic]Chunk, vertices: []$V, indices: []u32, own: Detail) {
	count := (len(indices) / 3 + CLUSTER - 1) / CLUSTER
	for i in 0 ..< count {
		// The product is too much for the integers of WebAssembly.
		first := int(i64(len(indices) / 3) * i64(i) / i64(count)) * 3
		last := int(i64(len(indices) / 3) * i64(i + 1) / i64(count)) * 3
		c := Chunk{bounds = NOWHERE, first = u32(len(corners)), count = u32(last - first), own = own}
		for j := first; j < last; j += 3 {
			p: [3][3]f32
			for &corner, k in p {
				corner = vertices[indices[j + k]].position
				c.bounds = include(c.bounds, corner)
			}
			c.hides |= hides(p)
		}
		if own == {} {
			c.own = {center = (c.low + c.high) / 2, radius = linalg.distance(c.low, c.high) / 2}
		}
		append(corners, ..indices[first:last])
		append(list, c)
	}
}

// Squared distances to planes, summed by weight. After Garland and Heckbert.
@(private)
Quadric :: struct {
	xx, xy, xz, yy, yz, zz: f32,
	linear:                 [3]f32,
	constant, weight:       f32,
}

@(private)
add_plane :: proc(q: ^Quadric, n: [3]f32, d, weight: f32) {
	q.xx += n.x * n.x * weight
	q.xy += n.x * n.y * weight
	q.xz += n.x * n.z * weight
	q.yy += n.y * n.y * weight
	q.yz += n.y * n.z * weight
	q.zz += n.z * n.z * weight
	q.linear += n * (d * weight)
	q.constant += d * d * weight
	q.weight += weight
}

@(private, require_results)
squared_error :: proc(a, b: Quadric, p: [3]f32) -> f32 {
	x := (a.xx + b.xx) * p.x + (a.xy + b.xy) * p.y + (a.xz + b.xz) * p.z
	y := (a.xy + b.xy) * p.x + (a.yy + b.yy) * p.y + (a.yz + b.yz) * p.z
	z := (a.xz + b.xz) * p.x + (a.yz + b.yz) * p.y + (a.zz + b.zz) * p.z
	sum := x * p.x + y * p.y + z * p.z + 2 * linalg.dot(a.linear + b.linear, p) + a.constant + b.constant
	return max(sum, 0) / max(a.weight + b.weight, 1e-12)
}

// What a pass can do to a group.
@(private)
Change :: struct {
	cost:     f32, // Squared, in meters.
	from, to: u16, // Points. Both the same to drop the whole part of one.
}

@(private)
Coarsener :: struct {
	places:    []u32, // One more than the number in the group of each point of the mesh, or zero.
	positions: [MOST_POINTS][3]f32,
	quadrics:  [MOST_POINTS]Quadric,
	parents:   [MOST_POINTS]u16,
	boxes:     [MOST_POINTS]Bounds,
	locked:    [MOST_POINTS]bool,
	touched:   [MOST_POINTS]bool,
	// The triangles at each point, one list after another.
	starts:    [MOST_POINTS + 1]u16,
	around:    [CLUSTER * GROUP * 3]u16,
	corners:   [CLUSTER * GROUP][3]u32, // Vertices.
	points:    [CLUSTER * GROUP][3]u16,
	gone:      [CLUSTER * GROUP]bool,
	kept:      [CLUSTER * GROUP * 3]u32,
}

// Take half of the triangles away, if possible. Returns what is left, until the next call,
// and by how much it is off.
@(private, require_results)
coarsen :: proc(
	g: ^Coarsener,
	vertices: []$V,
	points, owners: []u32,
	from: []u32,
	alike: proc(a, b: V) -> f32,
) -> (kept: []u32, error: f32) {
	MANY :: max(u32)
	triangles := len(from) / 3
	target := triangles / 2
	count := 0
	origin := vertices[from[0]].position
	for corner, i in from {
		place := &g.places[points[corner]]
		if place^ == 0 {
			count += 1
			place^ = u32(count)
			g.positions[count - 1] = vertices[corner].position - origin
			g.locked[count - 1] = owners[points[corner]] == MANY
			g.quadrics[count - 1] = {}
		}
		g.corners[i / 3][i % 3] = corner
		g.points[i / 3][i % 3] = u16(place^ - 1)
	}
	defer for corner in from {
		g.places[points[corner]] = 0
	}
	for t in 0 ..< triangles {
		g.gone[t] = false
		p := g.points[t]
		a, b, c := g.positions[p[0]], g.positions[p[1]], g.positions[p[2]]
		across := linalg.cross(b - a, c - a)
		area := linalg.length(across)
		if area < 1e-12 {
			continue
		}
		n := across / area
		for point in p {
			add_plane(&g.quadrics[point], n, -linalg.dot(n, a), area)
		}
	}

	look_around(g, triangles, count)
	for t in 0 ..< triangles {
		hold_outline(g, t)
	}

	left := triangles
	changes: [CLUSTER * GROUP * 6]Change
	for left > target {
		// What is around each point, and what hangs together.
		look_around(g, triangles, count)
		for i in 0 ..< count {
			g.parents[i] = u16(i)
			g.boxes[i] = NOWHERE
			g.touched[i] = false
		}
		for t in 0 ..< triangles {
			if g.gone[t] {
				continue
			}
			a := find_root(g.parents[:], g.points[t][0])
			for point in g.points[t].yz {
				g.parents[find_root(g.parents[:], point)] = a
			}
		}

		listed := 0
		held: [MOST_POINTS]bool // Whether a part has a locked point.
		for i in 0 ..< count {
			if g.starts[i] == g.starts[i + 1] {
				continue
			}
			root := find_root(g.parents[:], u16(i))
			g.boxes[root] = include(g.boxes[root], g.positions[i])
			held[root] |= g.locked[i]
		}
		for i in 0 ..< count {
			if g.boxes[i] != NOWHERE && !held[i] && listed < len(changes) {
				size := linalg.distance(g.boxes[i].low, g.boxes[i].high) / 2
				changes[listed] = {size * size, u16(i), u16(i)}
				listed += 1
			}
		}
		for t in 0 ..< triangles {
			if g.gone[t] {
				continue
			}
			for k in 0 ..< 3 {
				p, q := g.points[t][k], g.points[t][(k + 1) % 3]
				for pair in ([2][2]u16{{p, q}, {q, p}}) {
					if g.locked[pair[0]] || p == q || listed == len(changes) {
						continue
					}
					cost := squared_error(g.quadrics[pair[0]], g.quadrics[pair[1]], g.positions[pair[1]])
					changes[listed] = {cost, pair[0], pair[1]}
					listed += 1
				}
			}
		}
		slice.sort_by(changes[:listed], proc(a, b: Change) -> bool {
			return a.cost < b.cost
		})

		before := left
		for change in changes[:listed] {
			if left <= target {
				break
			}
			if change.from == change.to {
				if drop_part(g, change.from, triangles, count, &left) {
					error = max(error, math.sqrt(change.cost))
				}
			} else if !g.touched[change.from] && !g.touched[change.to] && collapse(g, vertices, change, alike, &left) {
				error = max(error, math.sqrt(change.cost))
			}
		}
		if left == before {
			break
		}
	}

	n := 0
	for t in 0 ..< triangles {
		if !g.gone[t] {
			corner := g.corners[t]
			copy(g.kept[n:], corner[:])
			n += 3
		}
	}
	return g.kept[:n], error
}

// List the triangles at each point.
@(private)
look_around :: proc(g: ^Coarsener, triangles, count: int) {
	slice.zero(g.starts[:count + 1])
	for t in 0 ..< triangles {
		if !g.gone[t] {
			for point in g.points[t] {
				g.starts[point + 1] += 1
			}
		}
	}
	for i in 1 ..= count {
		g.starts[i] += g.starts[i - 1]
	}
	ends: [MOST_POINTS]u16
	copy(ends[:], g.starts[:count])
	for t in 0 ..< triangles {
		if !g.gone[t] {
			for point in g.points[t] {
				g.around[ends[point]] = u16(t)
				ends[point] += 1
			}
		}
	}
}

// A sheet would otherwise shrink for nothing. Its sides are held by planes that stand on them.
@(private)
hold_outline :: proc(g: ^Coarsener, t: int) {
	p := g.points[t]
	for k in 0 ..< 3 {
		from, to := p[k], p[(k + 1) % 3]
		is_shared := false
		for other in g.around[g.starts[from]:g.starts[from + 1]] {
			q := g.points[other]
			is_shared |= int(other) != t && (q[0] == to || q[1] == to || q[2] == to)
		}
		if is_shared {
			continue
		}
		a, b, c := g.positions[from], g.positions[to], g.positions[p[(k + 2) % 3]]
		side := b - a
		across := linalg.cross(linalg.cross(side, c - a), side)
		length := linalg.length(across)
		if length < 1e-18 {
			continue
		}
		n := across / length
		weight := linalg.dot(side, side)
		add_plane(&g.quadrics[from], n, -linalg.dot(n, a), weight)
		add_plane(&g.quadrics[to], n, -linalg.dot(n, a), weight)
	}
}

// Drop what hangs together with the point `root`, unless this pass has changed it.
@(private, require_results)
drop_part :: proc(g: ^Coarsener, root: u16, triangles, count: int, left: ^int) -> bool {
	for i in 0 ..< count {
		if g.touched[i] && find_root(g.parents[:], u16(i)) == root {
			return false
		}
	}
	for t in 0 ..< triangles {
		if !g.gone[t] && find_root(g.parents[:], g.points[t][0]) == root {
			g.gone[t] = true
			left^ -= 1
			for point in g.points[t] {
				g.touched[point] = true
			}
		}
	}
	return true
}

// Move a point onto its neighbor, unless that would turn a triangle over or paint it anew.
@(private, require_results)
collapse :: proc(g: ^Coarsener, vertices: []$V, change: Change, alike: proc(a, b: V) -> f32, left: ^int) -> bool {
	around := g.around[g.starts[change.from]:g.starts[change.from + 1]]
	beyond := g.around[g.starts[change.to]:g.starts[change.to + 1]]
	turned: [64]u32 // Their new vertices.
	if len(around) > len(turned) {
		return false
	}
	target := g.positions[change.to]
	for t, i in around {
		if g.gone[t] {
			continue
		}
		p := g.points[t]
		if p[0] == change.to || p[1] == change.to || p[2] == change.to {
			continue
		}
		k := 0 if p[0] == change.from else 1 if p[1] == change.from else 2
		a, b := g.positions[p[(k + 1) % 3]], g.positions[p[(k + 2) % 3]]
		was := linalg.cross(a - g.positions[change.from], b - g.positions[change.from])
		is := linalg.cross(a - target, b - target)
		if linalg.dot(was, is) <= .25 * linalg.length(was) * linalg.length(is) {
			return false
		}
		most: f32
		for other in beyond {
			if g.gone[other] {
				continue
			}
			for point, corner in g.points[other] {
				if point == change.to {
					likeness := alike(vertices[g.corners[t][k]], vertices[g.corners[other][corner]])
					if likeness > most {
						most, turned[i] = likeness, g.corners[other][corner]
					}
				}
			}
		}
		if most <= 0 {
			return false
		}
	}
	for t, i in around {
		if g.gone[t] {
			continue
		}
		for point in g.points[t] {
			g.touched[point] = true
		}
		p := g.points[t]
		if p[0] == change.to || p[1] == change.to || p[2] == change.to {
			g.gone[t] = true
			left^ -= 1
			continue
		}
		k := 0 if p[0] == change.from else 1 if p[1] == change.from else 2
		g.points[t][k] = change.to
		g.corners[t][k] = turned[i]
	}
	g.touched[change.to] = true
	q, more := &g.quadrics[change.to], g.quadrics[change.from]
	q.xx += more.xx
	q.xy += more.xy
	q.xz += more.xz
	q.yy += more.yy
	q.yz += more.yz
	q.zz += more.zz
	q.linear += more.linear
	q.constant += more.constant
	q.weight += more.weight
	return true
}
