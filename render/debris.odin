package render

import "base:runtime"
import "vendor:wgpu"

// Seconds after the crossing between which anything floats. DEBRIS_END follows
// COLLAPSE in eclipse.wgsl.
@(private)
DEBRIS_START :: .46
@(private)
DEBRIS_END   :: 12.25 + 1.44

@(private)
TICKETS        :: 216
@(private)
TICKET_CORNERS :: 10 * 2 * 6 // Match COLUMNS and ROWS in tickets.wgsl.
@(private)
EMBERS         :: 12000

@(private)
Debris :: struct {
	ticket_layout:                   wgpu.BindGroupLayout,
	ticket_bindings:                 wgpu.BindGroup, // Set by `render_debris`.
	ticket_pipeline, ember_pipeline: wgpu.RenderPipeline,
	tickets, embers:                 wgpu.Buffer,
}

@(private)
debris_init :: proc(d: ^Debris) {
	d.ticket_layout = bind_group_layout({texture_entry(0, ._2D), sampler_entry(1)})
	d.ticket_pipeline = create_pipeline(
		STATION_SHADER + #load("tickets.wgsl", string),
		{r.frame_layout, d.ticket_layout},
		{{
			stepMode       = .Instance,
			arrayStride    = size_of([4]f32),
			attributeCount = 1,
			attributes     = &wgpu.VertexAttribute{format = .Float32x4},
		}},
		SCENE_FORMAT,
		true,
		cull = .None,
	)
	d.ember_pipeline = create_pipeline(
		STATION_SHADER + #load("embers.wgsl", string),
		{r.frame_layout},
		{{
			stepMode       = .Instance,
			arrayStride    = size_of([3]f32),
			attributeCount = 1,
			attributes     = &wgpu.VertexAttribute{format = .Float32x3},
		}},
		SCENE_FORMAT,
		true,
		blend = .Add,
	)

	seed := Random(172446)
	tickets := make([][4]f32, TICKETS)
	for &ticket, i in tickets {
		side: f64 = 1 if i % 2 == 1 else -1
		ticket.x = f32(side * (1.39 + 1.83 * random(&seed)))
		ticket.y = f32(f64(i) * .5 - 52.5 + random(&seed))
		ticket.z = f32(random(&seed))
		ticket.w = f32(random(&seed))
	}
	tickets[0] = {2.38, 9.46, .78, .95}
	d.tickets = upload_buffer({.Vertex}, tickets)

	seed = 516
	embers := make([][3]f32, EMBERS)
	for &ember in embers {
		ember.x = f32(random(&seed) * 21 - 10.5)
		ember.y = f32(random(&seed))
		ember.z = f32(random(&seed) * 122 - 59)
	}
	d.embers = upload_buffer({.Vertex}, embers)
}

@(private, require_results)
debris_floats :: proc(d: ^Debris) -> bool {
	return d.ticket_bindings != nil && r.eclipse.seconds > DEBRIS_START && r.eclipse.seconds < DEBRIS_END
}

@(private)
tickets_draw :: proc(d: ^Debris, pass: wgpu.RenderPassEncoder) {
	wgpu.RenderPassEncoderSetPipeline(pass, d.ticket_pipeline)
	wgpu.RenderPassEncoderSetBindGroup(pass, 1, d.ticket_bindings)
	wgpu.RenderPassEncoderSetVertexBuffer(pass, 0, d.tickets, 0, wgpu.BufferGetSize(d.tickets))
	wgpu.RenderPassEncoderDraw(pass, TICKET_CORNERS, TICKETS, 0, 0)
}

@(private)
embers_draw :: proc(d: ^Debris, pass: wgpu.RenderPassEncoder) {
	wgpu.RenderPassEncoderSetPipeline(pass, d.ember_pipeline)
	wgpu.RenderPassEncoderSetVertexBuffer(pass, 0, d.embers, 0, wgpu.BufferGetSize(d.embers))
	wgpu.RenderPassEncoderDraw(pass, 6, EMBERS, 0, 0)
}

// Let tickets printed with `print`, and embers, float during the eclipse.
@(export)
render_debris :: proc "c" (print: Texture_Id) {
	context = runtime.default_context()
	r.debris.ticket_bindings = bind_group(r.debris.ticket_layout, {
		{textureView = texture_view(print)},
		{sampler = surface_sampler(.ClampToEdge, 4)},
	})
}
