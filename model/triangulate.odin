package model

import "core:math"
import "core:math/linalg"

// A corner of a polygon that is being cut apart, in a ring with the others.
@(private="file")
Corner :: struct {
	using at:   [2]f64,
	index:      int,
	prev, next: ^Corner,
}

// Three indices for each triangle inside a polygon. All run counterclockwise, whichever
// way the polygon does. Cuts off one ear after the other, as Mapbox's earcut does, whose
// order it follows.
@(private, require_results)
triangulate :: proc(points: [][2]f64) -> []int {
	context.allocator = context.temp_allocator
	last: ^Corner
	surface: f64
	for p, i in points {
		surface += linalg.cross(points[(i + len(points) - 1) % len(points)], p)
	}
	for i in 0 ..< len(points) {
		index := i if surface > 0 else len(points) - 1 - i
		last = insert(index, points[index], last)
	}
	if same(last, last.next) {
		unlink(last)
		last = last.next
	}
	triangles := make([dynamic]int)
	if last.next != last.prev {
		clip_ears(last, &triangles, .Plain)
	}
	return triangles[:]
}

// What to try once no ears are left.
@(private="file")
Attempt :: enum {
	Plain, // Drop points that lie on a line.
	Tidied, // Cut off corners whose neighbors cross.
	Untangled, // Split the polygon in two.
}

@(private="file")
clip_ears :: proc(start: ^Corner, triangles: ^[dynamic]int, attempt: Attempt) {
	if start == nil {
		return
	}
	ear, stop := start, start
	for ear.prev != ear.next {
		prev, next := ear.prev, ear.next
		if is_ear(ear) {
			append(triangles, prev.index, ear.index, next.index)
			unlink(ear)
			// Skipping a corner leaves fewer slivers.
			ear = next.next
			stop = next.next
			continue
		}
		ear = next
		if ear == stop {
			switch attempt {
			case .Plain:
				clip_ears(tidy(ear, ear), triangles, .Tidied)
			case .Tidied:
				clip_ears(untangle(tidy(ear, ear), triangles), triangles, .Untangled)
			case .Untangled:
				split(ear, triangles)
			}
			return
		}
	}
}

@(private="file", require_results)
is_ear :: proc(ear: ^Corner) -> bool {
	a, b, c := ear.prev, ear, ear.next
	if area(a, b, c) >= 0 {
		return false
	}
	for p := c.next; p != a; p = p.next {
		if !same(a, p) && in_triangle(a, b, c, p) && area(p.prev, p, p.next) >= 0 {
			return false
		}
	}
	return true
}

// Drop repeated points and those on a line between their neighbors.
@(private="file", require_results)
tidy :: proc(start, end: ^Corner) -> ^Corner {
	p, end := start, end
	for {
		if same(p, p.next) || area(p.prev, p, p.next) == 0 {
			unlink(p)
			end = p.prev
			p = end
			if p == p.next {
				return end
			}
			continue
		}
		p = p.next
		if p == end {
			return end
		}
	}
}

@(private="file", require_results)
untangle :: proc(start: ^Corner, triangles: ^[dynamic]int) -> ^Corner {
	start, p := start, start
	for {
		a, b := p.prev, p.next.next
		if !same(a, b) && cross(a, p, p.next, b) && opens_towards(a, b) && opens_towards(b, a) {
			append(triangles, a.index, p.index, b.index)
			unlink(p)
			unlink(p.next)
			start = b
			p = b
		}
		p = p.next
		if p == start {
			return tidy(p, p)
		}
	}
}

@(private="file")
split :: proc(start: ^Corner, triangles: ^[dynamic]int) {
	a := start
	for {
		for b := a.next.next; b != a.prev; b = b.next {
			if a.index != b.index && is_diagonal(a, b) {
				c := cut(a, b)
				clip_ears(tidy(a, a.next), triangles, .Plain)
				clip_ears(tidy(c, c.next), triangles, .Plain)
				return
			}
		}
		a = a.next
		if a == start {
			return
		}
	}
}

// Join `a` and `b` and return the start of the other half.
@(private="file", require_results)
cut :: proc(a, b: ^Corner) -> ^Corner {
	a2, b2 := new_clone(a^), new_clone(b^)
	an, bp := a.next, b.prev
	a.next, b.prev = b, a
	a2.next, an.prev = an, a2
	b2.next, a2.prev = a2, b2
	bp.next, b2.prev = b2, bp
	return b2
}

@(private="file", require_results)
is_diagonal :: proc(a, b: ^Corner) -> bool {
	if a.next.index == b.index || a.prev.index == b.index || crosses_ring(a, b) {
		return false
	}
	if opens_towards(a, b) && opens_towards(b, a) && middle_inside(a, b) && (area(a.prev, a, b.prev) != 0 || area(a, b.prev, b) != 0) {
		return true
	}
	return same(a, b) && area(a.prev, a, a.next) > 0 && area(b.prev, b, b.next) > 0
}

@(private="file", require_results)
crosses_ring :: proc(a, b: ^Corner) -> bool {
	p := a
	for {
		if p.index != a.index && p.next.index != a.index && p.index != b.index && p.next.index != b.index && cross(p, p.next, a, b) {
			return true
		}
		p = p.next
		if p == a {
			return false
		}
	}
}

@(private="file", require_results)
opens_towards :: proc(a, b: ^Corner) -> bool {
	if area(a.prev, a, a.next) < 0 {
		return area(a, b, a.next) >= 0 && area(a, a.prev, b) >= 0
	}
	return area(a, b, a.prev) < 0 || area(a, a.next, b) < 0
}

@(private="file", require_results)
middle_inside :: proc(a, b: ^Corner) -> (inside: bool) {
	middle := (a.at + b.at) / 2
	p := a
	for {
		q := p.next
		if (p.y > middle.y) != (q.y > middle.y) && middle.x < (q.x - p.x) * (middle.y - p.y) / (q.y - p.y) + p.x {
			inside = !inside
		}
		p = q
		if p == a {
			return
		}
	}
}

// Negative where the path turns left.
@(private="file", require_results)
area :: proc(p, q, r: ^Corner) -> f64 {
	return (q.y - p.y) * (r.x - q.x) - (q.x - p.x) * (r.y - q.y)
}

@(private="file", require_results)
same :: proc(p, q: ^Corner) -> bool {
	return p.at == q.at
}

@(private="file", require_results)
in_triangle :: proc(a, b, c, p: ^Corner) -> bool {
	return (c.x - p.x) * (a.y - p.y) >= (a.x - p.x) * (c.y - p.y) &&
		(a.x - p.x) * (b.y - p.y) >= (b.x - p.x) * (a.y - p.y) &&
		(b.x - p.x) * (c.y - p.y) >= (c.x - p.x) * (b.y - p.y)
}

// Whether the segments from p1 to q1 and from p2 to q2 meet.
@(private="file", require_results)
cross :: proc(p1, q1, p2, q2: ^Corner) -> bool {
	on_segment :: proc(p, q, r: ^Corner) -> bool {
		return q.x <= max(p.x, r.x) && q.x >= min(p.x, r.x) && q.y <= max(p.y, r.y) && q.y >= min(p.y, r.y)
	}
	o1, o2 := math.sign(area(p1, q1, p2)), math.sign(area(p1, q1, q2))
	o3, o4 := math.sign(area(p2, q2, p1)), math.sign(area(p2, q2, q1))
	return o1 != o2 && o3 != o4 ||
		o1 == 0 && on_segment(p1, p2, q1) ||
		o2 == 0 && on_segment(p1, q2, q1) ||
		o3 == 0 && on_segment(p2, p1, q2) ||
		o4 == 0 && on_segment(p2, q1, q2)
}

@(private="file", require_results)
insert :: proc(index: int, at: [2]f64, last: ^Corner) -> ^Corner {
	p := new_clone(Corner{at = at, index = index})
	if last == nil {
		p.prev, p.next = p, p
	} else {
		p.next, p.prev = last.next, last
		last.next.prev = p
		last.next = p
	}
	return p
}

@(private="file")
unlink :: proc(p: ^Corner) {
	p.next.prev = p.prev
	p.prev.next = p.next
}
