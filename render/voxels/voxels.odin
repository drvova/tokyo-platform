/*
Surfaces as the small cubes of space that they pass through.

What a cube holds is averaged over the area in it, so it stands for its surfaces as well as
its size allows, whatever they were made of. Nothing here touches the GPU.
*/
package voxels

import "core:math"
import "core:math/linalg"

Cell :: struct {
	color:  [3]f32, // Summed by area, as are the next three.
	glow:   [3]f32,
	normal: [3]f32,
	middle: [3]f32, // Of its surfaces, in the world.
	area:   f32,
}

Grid :: struct {
	low:    [3]f32,
	size:   f32, // Of a cube, in meters.
	count:  [3]int,
	cells:  []Cell, // By x, then y, then z. There can be more than `count` needs.
	filled: [dynamic]int, // Those that hold anything.
}

@(require_results)
make_grid :: proc(low: [3]f32, size: f32, count: [3]int) -> Grid {
	return {low = low, size = size, count = count, cells = make([]Cell, count.x * count.y * count.z)}
}

// Empty the grid and move it elsewhere. It must not need more cells than it was made with.
move_grid :: proc(g: ^Grid, low: [3]f32, size: f32, count: [3]int) {
	assert(count.x * count.y * count.z <= len(g.cells))
	for i in g.filled {
		g.cells[i] = {}
	}
	clear(&g.filled)
	g.low, g.size, g.count = low, size, count
}

delete_grid :: proc(g: Grid) {
	delete(g.cells)
	delete(g.filled)
}

// Add a triangle that reflects `color` and gives off `glow`, of which only a `share` is there.
// What lies outside is left out.
add_triangle :: proc(g: ^Grid, corners: [3][3]f32, color, glow: [3]f32, share: f32 = 1) {
	// Rows along the longest side, so that slivers need few.
	corners := corners
	longest, first := f32(0), 0
	for corner, i in corners {
		if side := linalg.distance(corner, corners[(i + 1) % 3]); side > longest {
			longest, first = side, i
		}
	}
	corners = {corners[first], corners[(first + 1) % 3], corners[(first + 2) % 3]}
	along, across := corners[1] - corners[0], corners[2] - corners[0]
	turned := linalg.cross(along, across)
	twice := linalg.length(turned)
	if twice < 1e-12 || share <= 0 {
		return
	}
	normal := turned / twice
	// Two points to a cube each way, each for as much of the row as the others.
	rows := max(int(math.ceil(twice / longest / g.size * 2)), 1)
	for j in 0 ..< rows {
		low, high := f32(j) / f32(rows), f32(j + 1) / f32(rows)
		v := (low + high) / 2
		columns := max(int(math.ceil(longest * (1 - v) / g.size * 2)), 1)
		area := twice * (high - low) * (1 - v) / f32(columns) * share
		for i in 0 ..< columns {
			u := (f32(i) + .5) / f32(columns) * (1 - v)
			point := corners[0] + along * u + across * v
			cell := linalg.array_cast(linalg.floor((point - g.low) / g.size), int)
			if min(cell.x, cell.y, cell.z) < 0 || cell.x >= g.count.x || cell.y >= g.count.y || cell.z >= g.count.z {
				continue
			}
			at := (cell.z * g.count.y + cell.y) * g.count.x + cell.x
			c := &g.cells[at]
			if c.area == 0 {
				append(&g.filled, at)
			}
			c.color += color * area
			c.glow += glow * area
			c.normal += normal * area
			c.middle += point * area
			c.area += area
		}
	}
}

// The share of the light that a cube stops. A flat surface through all of it stops everything.
@(require_results)
coverage :: proc(g: Grid, c: Cell) -> f32 {
	return min(c.area / (g.size * g.size), 1)
}

// Brightest that `images` can hold.
MOST_GLOW :: 8

// Levels of a volume for the GPU, each half of the one before along every axis. The left half
// of each holds the color in RGB and the coverage in A, the right half the glow. All of it is
// scaled by the coverage, so that it can be filtered.
@(require_results)
images :: proc(g: Grid, levels: int) -> [][][4]u8 {
	Half :: struct {
		color, glow: [4]f32,
	}
	halves := make([]Half, len(g.cells))
	defer delete(halves)
	for &half, i in halves {
		c := g.cells[i]
		if c.area > 0 {
			share := coverage(g, c)
			half.color.rgb = c.color / c.area * share
			half.color.a = share
			half.glow.rgb = c.glow / c.area * share / MOST_GLOW
		}
	}
	result := make([][][4]u8, levels)
	count := g.count
	for &image, level in result {
		if level > 0 {
			// In place, as each is read before anything is written over it.
			next := count / 2
			for z in 0 ..< next.z {
				for y in 0 ..< next.y {
					for x in 0 ..< next.x {
						sum: Half
						for k in 0 ..< 8 {
							from := halves[((z * 2 + k / 4) * count.y + y * 2 + k / 2 % 2) * count.x + x * 2 + k % 2]
							sum.color += from.color / 8
							sum.glow += from.glow / 8
						}
						// Two layers of four cubes stop what goes through either.
						both := 2 - sum.color.a
						sum.color *= both
						sum.glow *= both
						halves[(z * next.y + y) * next.x + x] = sum
					}
				}
			}
			count = next
		}
		image = make([][4]u8, count.x * count.y * count.z * 2)
		for z in 0 ..< count.z {
			for y in 0 ..< count.y {
				row := (z * count.y + y) * count.x
				for half, x in halves[row:][:count.x] {
					image[row * 2 + x] = byte_of(half.color)
					image[row * 2 + count.x + x] = byte_of(half.glow)
				}
			}
		}
	}
	return result
}

@(private, require_results)
byte_of :: proc(x: [4]f32) -> (bytes: [4]u8) {
	for &b, i in bytes {
		b = u8(math.round(clamp(x[i], 0, 1) * 255))
	}
	return
}
