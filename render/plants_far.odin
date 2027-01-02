package render

import "core:math"
import "core:math/linalg"
import "cull"
import "vendor:wgpu"
import "voxels"

// Leaves smaller than a pixel only flicker, so from far away plants are the cells of a grid,
// larger the farther they are. See voxels/voxels.odin and plants_far.wgsl.
@(private)
Plant_Cell :: struct {
	position:   [3]f32,
	color_side: [4]f16, // The side is in meters.
	normal:     [4]i8, // Signed normalized. The last is unused.
}
#assert(size_of(Plant_Cell) == 24)

// Of the cells, in meters.
@(private = "file", rodata)
SIDES := [?]f32{.125, .25, .5}
// Of a grid.
@(private = "file")
MOST_CELLS :: 1 << 18

@(private, require_results)
plants_far_pipeline :: proc() -> wgpu.RenderPipeline {
	attributes := [?]wgpu.VertexAttribute{
		{format = .Float32x3, offset = u64(offset_of(Plant_Cell, position)), shaderLocation = 0},
		{format = .Float16x4, offset = u64(offset_of(Plant_Cell, color_side)), shaderLocation = 1},
		{format = .Snorm8x4, offset = u64(offset_of(Plant_Cell, normal)), shaderLocation = 2},
	}
	return create_pipeline(
		STATION_SHADER + #load("leaves.wgsl", string) + #load("generated/foliage.wgsl", string) + #load("plants_far.wgsl", string),
		{r.frame_layout},
		{{
			stepMode       = .Instance,
			arrayStride    = size_of(Plant_Cell),
			attributeCount = len(attributes),
			attributes     = raw_data(&attributes),
		}},
		SCENE_FORMAT,
		true,
		cull = .None,
	)
}

// Let cells stand for each of `chunks` from where they cannot be told from its triangles, if
// they are fewer. `picture` holds RGBA rows from the top, or nothing for plain leaves.
@(private, require_results)
plants_fill :: proc(
	vertices: []Plant_Vertex,
	indices: []u32,
	chunks: []cull.Chunk,
	picture: []byte,
	size: [2]i32,
	cutoff: f32,
) -> (cells: [dynamic]Plant_Cell, far: [dynamic]cull.Chunk) {
	// What stands for each chunk so far, and how many triangles that takes.
	Current :: struct {
		at:        int, // In `far`, or negative for the chunk itself.
		triangles: int,
	}
	current := make([]Current, len(chunks))
	defer delete(current)
	// What each triangle looks like on average, and the share of it that is not cut away.
	Leaf :: struct {
		color: [3]f32,
		share: f32,
	}
	leaves := make([]Leaf, len(indices) / 3)
	defer delete(leaves)
	for &leaf, i in leaves {
		corners := [3]Plant_Vertex{vertices[indices[i * 3]], vertices[indices[i * 3 + 1]], vertices[indices[i * 3 + 2]]}
		leaf.color, leaf.share = leaf_color(corners, picture, size, cutoff)
	}
	grid := voxels.make_grid(0, 1, {MOST_CELLS, 1, 1})
	defer voxels.delete_grid(grid)
	for &c, i in current {
		c = {-1, int(chunks[i].count) / 3}
	}
	// By size, so that those of neighbors are drawn at once.
	for side in SIDES {
		for &chunk, i in chunks {
			low := linalg.floor(chunk.low / side) * side
			count := linalg.array_cast(linalg.ceil((chunk.high - low) / side), int) + 1
			if i64(count.x) * i64(count.y) * i64(count.z) > MOST_CELLS {
				continue
			}
			voxels.move_grid(&grid, low, side, count)
			// Two triangles for each cell, which should be half of what they replace at most.
			most := current[i].triangles / 4
			for at := chunk.first; at < chunk.first + chunk.count && len(grid.filled) <= most; at += 3 {
				leaf := leaves[at / 3]
				voxels.add_triangle(&grid, {
					vertices[indices[at]].position,
					vertices[indices[at + 1]].position,
					vertices[indices[at + 2]].position,
				}, leaf.color, 0, leaf.share)
			}
			filled := len(grid.filled)
			if filled == 0 || filled > most {
				continue
			}
			detail := cull.Detail{
				center = (chunk.low + chunk.high) / 2,
				radius = linalg.distance(chunk.low, chunk.high) / 2,
				error  = side / 2,
			}
			if at := current[i].at; at < 0 {
				chunk.coarser = detail
			} else {
				far[at].coarser = detail
			}
			current[i] = {len(far), filled * 2}
			append(&far, cull.Chunk{
				bounds  = chunk.bounds,
				first   = u32(len(cells)),
				count   = u32(filled),
				own     = detail,
				coarser = cull.COARSEST,
			})
			for at in grid.filled {
				c := grid.cells[at]
				// Leaves that face every way still look up on the whole.
				normal := linalg.normalize(c.normal * math.sign(c.normal.y + 1e-9) + {0, c.area * .3, 0})
				color := c.color / c.area
				append(&cells, Plant_Cell{
					position   = c.middle / c.area,
					color_side = {f16(color.r), f16(color.g), f16(color.b), f16(min(math.sqrt(c.area / 2), side))},
					normal     = {i8(normal.x * 127), i8(normal.y * 127), i8(normal.z * 127), 0},
				})
			}
		}
	}
	return
}

@(private = "file", require_results)
leaf_color :: proc(corners: [3]Plant_Vertex, picture: []byte, size: [2]i32, cutoff: f32) -> (color: [3]f32, share: f32) {
	tint := (corners[0].color + corners[1].color + corners[2].color) / 3
	if len(picture) == 0 {
		return tint, 1
	}
	// Points spread evenly over the triangle.
	WEIGHTS :: [?][3]f32{{.67, .165, .165}, {.165, .67, .165}, {.165, .165, .67}, {.44, .44, .12}, {.12, .44, .44}, {.44, .12, .44}}
	for w in WEIGHTS {
		uv := corners[0].uv * w[0] + corners[1].uv * w[1] + corners[2].uv * w[2]
		// The rows of the picture run downwards.
		x := clamp(i32(uv.x * f32(size.x)), 0, size.x - 1)
		y := clamp(i32((1 - uv.y) * f32(size.y)), 0, size.y - 1)
		texel := picture[(y * size.x + x) * 4:][:4]
		if f32(texel[3]) / 255 <= cutoff {
			continue
		}
		srgb := [3]f32{f32(texel[0]), f32(texel[1]), f32(texel[2])} / 255
		color += linalg.vector4_srgb_to_linear_f32({srgb.r, srgb.g, srgb.b, 1}).rgb
		share += 1
	}
	if share > 0 {
		color *= tint / share
	}
	return color, share / len(WEIGHTS)
}
