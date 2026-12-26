package shapes

import "core:math"
import "core:math/linalg"

// Splats blend over each other, so they are drawn from the farthest to the nearest.
Sorter :: struct {
	order: []u32, // Indices of the splats, sorted.
	spare: []u32,
	keys:  []u16, // How near each splat is.
}

sorter_make :: proc(count: int, allocator := context.allocator) -> Sorter {
	return {
		order = make([]u32, count, allocator),
		spare = make([]u32, count, allocator),
		keys  = make([]u16, count, allocator),
	}
}

sorter_destroy :: proc(s: ^Sorter, allocator := context.allocator) {
	delete(s.order, allocator)
	delete(s.spare, allocator)
	delete(s.keys, allocator)
	s^ = {}
}

// Radix sort by the distance along `forward`, in steps of 1/65535 of the depth of them all.
sort_far_first :: proc "contextless" (s: ^Sorter, splats: []Splat, forward: [3]f32) {
	low, high := math.INF_F32, math.NEG_INF_F32
	for splat in splats {
		depth := linalg.dot(splat.center, forward)
		low, high = min(low, depth), max(high, depth)
	}
	scale := 65535 / max(high - low, math.F32_MIN)
	counts: [2][256]u32
	for splat, i in splats {
		key := u16(clamp((high - linalg.dot(splat.center, forward)) * scale, 0, 65535))
		s.keys[i] = key
		s.spare[i] = u32(i)
		counts[0][key & 255] += 1
		counts[1][key >> 8] += 1
	}
	from, to := s.spare, s.order
	for &count, digit in counts {
		sum: u32
		for &n in count {
			n, sum = sum, sum + n
		}
		for i in from {
			place := &count[(s.keys[i] >> (uint(digit) * 8)) & 255]
			to[place^] = i
			place^ += 1
		}
		from, to = to, from
	}
	s.order, s.spare = from, to
}
