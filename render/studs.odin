package render

import "core:math"
import "cull"
import "vendor:wgpu"

// The studs of the tactile paving, some 9000 on each side of the platform. From a
// few meters away each is smaller than a pixel, and has fewer sides.

// A stretch of up to a thousand studs.
@(private)
Stud_Row :: struct {
	vertices, instances: wgpu.Buffer, // The vertices of every level, one after another.
	copies:              u32,
	bounds:              cull.Bounds,
	body:                Body,
}

// How many sides a stud has, and from which size on: heights of the canvas for each
// meter across, or for each 1080 rows on a larger canvas.
@(private, rodata)
STUD_LEVELS := [?]struct {
	sides: int,
	size:  f32,
}{{10, .23}, {6, .077}, {4, 0}}

@(private)
STUD_TOP, STUD_BOTTOM, STUD_HEIGHT :: .0105, .013, .0055

// Each side takes two vertices around the wall, one around the top, and three triangles.
@(private, require_results)
create_stud_indices :: proc() -> wgpu.Buffer {
	indices := stud_indices()
	defer delete(indices)
	return wgpu.DeviceCreateBufferWithData(r.device, &{usage = {.Index}}, indices[:])
}

@(private, require_results)
stud_indices :: proc() -> [dynamic]u16 {
	indices := make([dynamic]u16)
	first: u16
	for level in STUD_LEVELS {
		sides := u16(level.sides)
		for i in 0 ..< sides {
			next := (i + 1) % sides
			at, after := first + i * 3, first + next * 3
			append(&indices, at, at + 1, after + 1, at, after + 1, after)
			if i >= 1 && i < sides - 1 {
				append(&indices, first + 2, at + 2, after + 2)
			}
		}
		first += sides * 3
	}
	// Writes take whole words.
	if len(indices) % 2 == 1 {
		append(&indices, 0)
	}
	return indices
}

// Add a row of studs, which stand on their `instances`, to every later frame with `body`
// in it. They are left out of what the water reflects.
@(private)
studs_add :: proc(paint: ^Paint, instances: []matrix[4, 4]f32, tint: [3]f32, roughness, metalness: f32, body: Body) {
	vertices := stud_vertices(tint, roughness, metalness)
	defer delete(vertices)
	append(&paint.studs, Stud_Row{
		vertices  = wgpu.DeviceCreateBufferWithData(r.device, &{usage = {.Vertex}}, vertices[:]),
		instances = copy_buffer({.Vertex}, instances),
		copies    = u32(len(instances)),
		bounds    = stud_bounds(instances),
		body      = body,
	})
}

@(private, require_results)
stud_bounds :: proc(instances: []matrix[4, 4]f32) -> cull.Bounds {
	bounds := cull.NOWHERE
	for m in instances {
		bounds = cull.include(bounds, m[3].xyz - STUD_BOTTOM)
		bounds = cull.include(bounds, m[3].xyz + STUD_BOTTOM)
	}
	return bounds
}

@(private, require_results)
stud_vertices :: proc(tint: [3]f32, roughness, metalness: f32) -> [dynamic]Paint_Vertex {
	vertices := make([dynamic]Paint_Vertex)
	color := [4]u16{unorm(tint.r), unorm(tint.g), unorm(tint.b), unorm(roughness)}
	SLOPE :: (STUD_BOTTOM - STUD_TOP) / STUD_HEIGHT
	scale := 1 / math.sqrt(f32(1 + SLOPE * SLOPE))
	for level in STUD_LEVELS {
		for i in 0 ..< level.sides {
			s, c := math.sincos(2 * math.PI * f32(i) / f32(level.sides))
			wall := [4]i16{snorm(s * scale), snorm(SLOPE * scale), snorm(c * scale), snorm(metalness)}
			top := [3]f32{s * STUD_TOP, STUD_HEIGHT / 2., c * STUD_TOP}
			append(
				&vertices,
				Paint_Vertex{position = top, normal_metalness = wall, color_roughness = color},
				Paint_Vertex{
					position         = {s * STUD_BOTTOM, -STUD_HEIGHT / 2., c * STUD_BOTTOM},
					normal_metalness = wall,
					color_roughness  = color,
				},
				Paint_Vertex{position = top, normal_metalness = {0, 32767, 0, wall.w}, color_roughness = color},
			)
		}
	}
	return vertices
}

@(private, require_results)
stud_range :: proc(bounds: cull.Bounds, eye: [3]f32, vertical, height: f32) -> (first, count: u32) {
	size := vertical * max(1, height / 1080) / cull.distance_to(bounds, eye)
	for level in STUD_LEVELS {
		count = u32(level.sides * 9 - 6)
		if size > level.size {
			break
		}
		first += count
	}
	return
}

@(private)
studs_draw :: proc(paint: ^Paint, pass: wgpu.RenderPassEncoder, views: Views, scene: Scene) {
	wgpu.RenderPassEncoderSetPipeline(pass, paint.stud_pipeline)
	wgpu.RenderPassEncoderSetBindGroup(pass, 1, paint.bindings)
	wgpu.RenderPassEncoderSetIndexBuffer(pass, paint.stud_indices, .Uint16, 0, wgpu.BufferGetSize(paint.stud_indices))
	for row in paint.studs {
		view := views[row.body].? or_continue
		if !cull.sees(view, row.bounds) {
			continue
		}
		first, count := stud_range(row.bounds, scene.eye, scene.projection[1, 1], scene.size.y)
		wgpu.RenderPassEncoderSetBindGroup(pass, 0, r.frame_bindings[row.body])
		wgpu.RenderPassEncoderSetVertexBuffer(pass, 0, row.vertices, 0, wgpu.BufferGetSize(row.vertices))
		wgpu.RenderPassEncoderSetVertexBuffer(pass, 1, row.instances, 0, wgpu.BufferGetSize(row.instances))
		draw_indexed(pass, count, row.copies, first)
	}
}
