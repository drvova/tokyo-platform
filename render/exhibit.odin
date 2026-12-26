package render

import "../shapes"
import "core:math/linalg"
import "vendor:wgpu"

// The splats or the mesh that the visitor has put into the station. shapes/ has their math.
@(private)
Exhibit :: struct {
	splat_pipeline, solid_pipeline: wgpu.RenderPipeline,
	mesh_pipeline:                  wgpu.RenderPipeline,
	splat_layout:                   wgpu.BindGroupLayout,
	splats:                         []shapes.Splat, // Kept for sorting.
	sorter:                         shapes.Sorter,
	sorted_for:                     [3]f32, // The way it was seen in, or zero before the first time.
	bindings:                       wgpu.BindGroup,
	low, high:                      [3]f32, // Around the splats, but above the floor.
	points, order:                  wgpu.Buffer, // The splats or vertices, and their order or indices.
	count:                          u32, // Of the splats or indices.
}

@(private)
exhibit_init :: proc(e: ^Exhibit) {
	e.splat_layout = bind_group_layout({{visibility = {.Vertex}, buffer = {type = .ReadOnlyStorage}}})
	SOURCE :: STATION_SHADER + #load("../shapes/generated/kernels.wgsl", string) + #load("exhibit.wgsl", string)
	order := wgpu.VertexBufferLayout{
		stepMode       = .Instance,
		arrayStride    = size_of(u32),
		attributeCount = 1,
		attributes     = &wgpu.VertexAttribute{format = .Uint32},
	}
	e.splat_pipeline = create_pipeline(
		SOURCE,
		{r.frame_layout, e.splat_layout},
		{order},
		SCENE_FORMAT,
		true,
		vertex = "splat_of_exhibit",
		fragment = "splat_fragment_of_exhibit",
		cull = .None,
		blend = .Over,
	)
	e.solid_pipeline = create_pipeline(
		SOURCE,
		{r.frame_layout, e.splat_layout},
		{order},
		SCENE_FORMAT,
		true,
		vertex = "solid_splat_of_exhibit",
		fragment = "solid_fragment_of_exhibit",
		cull = .None,
		colors = false,
	)
	attributes := [?]wgpu.VertexAttribute{
		{format = .Float32x3, offset = u64(offset_of(shapes.Vertex, position)), shaderLocation = 0},
		{format = .Uint32, offset = u64(offset_of(shapes.Vertex, color)), shaderLocation = 1},
		{format = .Float32x3, offset = u64(offset_of(shapes.Vertex, normal)), shaderLocation = 2},
	}
	e.mesh_pipeline = create_pipeline(
		SOURCE,
		{r.frame_layout},
		{{
			stepMode       = .Vertex,
			arrayStride    = size_of(shapes.Vertex),
			attributeCount = len(attributes),
			attributes     = raw_data(attributes[:]),
		}},
		SCENE_FORMAT,
		true,
		vertex = "mesh_of_exhibit",
		fragment = "mesh_fragment_of_exhibit",
		cull = .None, // Files do not agree on which side is the front.
	)
}

// Put `shape` into the station instead of the one before. Takes over its memory.
show_shape :: proc(shape: shapes.Shape) {
	e := &r.exhibit
	exhibit_clear(e)
	if len(shape.splats) > 0 {
		e.splats = shape.splats
		e.sorter = shapes.sorter_make(len(e.splats))
		e.points = copy_buffer({.Storage}, e.splats)
		e.order = wgpu.DeviceCreateBuffer(r.device, &{usage = {.Vertex, .CopyDst}, size = u64(len(e.splats) * size_of(u32))})
		e.bindings = bind_group(e.splat_layout, {{buffer = e.points, size = wgpu.BufferGetSize(e.points)}})
		e.count = u32(len(e.splats))
		// The outermost hundredth is farther out than what was measured.
		MARGIN :: 0.15
		e.low, e.high = shape.low - {MARGIN, -0.02, MARGIN}, shape.high + MARGIN
	} else {
		e.count = u32(len(shape.indices))
		e.points = upload_buffer({.Vertex}, shape.vertices)
		e.order = upload_buffer({.Index}, shape.indices)
	}
}

@(private="file")
exhibit_clear :: proc(e: ^Exhibit) {
	if e.count == 0 {
		return
	}
	wgpu.BufferRelease(e.points)
	wgpu.BufferRelease(e.order)
	if e.bindings != nil {
		wgpu.BindGroupRelease(e.bindings)
		e.bindings = nil
	}
	delete(e.splats)
	e.splats = nil
	shapes.sorter_destroy(&e.sorter)
	e.sorted_for = 0
	e.low, e.high = 0, 0
	e.count = 0
}

// With the opaque meshes.
@(private)
exhibit_draw_mesh :: proc(e: ^Exhibit, pass: wgpu.RenderPassEncoder) {
	if e.count == 0 || e.splats != nil {
		return
	}
	wgpu.RenderPassEncoderSetPipeline(pass, e.mesh_pipeline)
	wgpu.RenderPassEncoderSetVertexBuffer(pass, 0, e.points, 0, wgpu.BufferGetSize(e.points))
	wgpu.RenderPassEncoderSetIndexBuffer(pass, e.order, .Uint32, 0, wgpu.BufferGetSize(e.order))
	draw_indexed(pass, e.count, 1)
}

// Over everything opaque. A reflection has the order of the picture that shows it.
@(private)
exhibit_draw_splats :: proc(e: ^Exhibit, pass: wgpu.RenderPassEncoder, view: matrix[4, 4]f32, is_reflected: bool) {
	if e.splats == nil {
		return
	}
	// The order holds until the view has turned by about a degree.
	SAME_VIEW :: 0.9998
	forward := -[3]f32{view[2, 0], view[2, 1], view[2, 2]}
	if e.sorted_for == 0 || !is_reflected && linalg.dot(forward, e.sorted_for) < SAME_VIEW {
		shapes.sort_far_first(&e.sorter, e.splats, forward)
		wgpu.QueueWriteBuffer(r.queue, e.order, 0, raw_data(e.sorter.order), uint(len(e.sorter.order) * size_of(u32)))
		e.sorted_for = forward
	}
	wgpu.RenderPassEncoderSetPipeline(pass, e.splat_pipeline)
	wgpu.RenderPassEncoderSetBindGroup(pass, 1, e.bindings)
	wgpu.RenderPassEncoderSetVertexBuffer(pass, 0, e.order, 0, wgpu.BufferGetSize(e.order))
	draw(pass, 6, e.count)
	// They blend without depth, but what follows shades and blurs the picture by it.
	wgpu.RenderPassEncoderSetPipeline(pass, e.solid_pipeline)
	draw(pass, 6, e.count)
}
