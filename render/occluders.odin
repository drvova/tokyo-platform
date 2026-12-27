package render

import "cull"
import "vendor:wgpu"

// The large triangles of the station's textured surfaces, drawn before anything else and
// only for their depth. What they hide is then never shaded, in whichever order it is drawn.
// They are the actual triangles, as what shows through the gaps matters. Paint, which has
// levels of detail, does the same for itself.
@(private)
Occluders :: struct {
	pipeline: wgpu.RenderPipeline,
	corners:  [Era][dynamic][3]f32, // Three for each triangle, waiting for the first frame.
	vertices: [Era]wgpu.Buffer,
	count:    [Era]u32,
}

@(private)
occluders_init :: proc(o: ^Occluders) {
	position := wgpu.VertexAttribute{format = .Float32x3, shaderLocation = 0}
	o.pipeline = create_pipeline(
		STATION_SHADER + #load("occluders.wgsl", string),
		{r.frame_layout},
		{{stepMode = .Vertex, arrayStride = size_of([3]f32), attributeCount = 1, attributes = &position}},
		SCENE_FORMAT,
		true,
		// Farther than the same triangle in its own shader, however that rounds.
		depth_bias = -16,
		colors = false,
	)
}

// Add a mesh of the station that stands still, hides all that is behind it and is seen
// only from its front.
@(private)
occluders_add :: proc(o: ^Occluders, body: Body, vertices: []$V, indices: []u32) {
	cull.append_occluders(&o.corners[.Future if body == .Ruins else .Present], vertices, indices)
}

@(private)
occluders_draw :: proc(o: ^Occluders, pass: wgpu.RenderPassEncoder, era: Era) {
	corners := &o.corners[era]
	if o.vertices[era] == nil && len(corners) > 0 {
		o.count[era] = u32(len(corners))
		o.vertices[era] = copy_buffer({.Vertex}, corners[:])
		delete(corners^)
		corners^ = nil
	}
	if o.vertices[era] == nil {
		return
	}
	wgpu.RenderPassEncoderSetPipeline(pass, o.pipeline)
	wgpu.RenderPassEncoderSetVertexBuffer(pass, 0, o.vertices[era], 0, wgpu.BufferGetSize(o.vertices[era]))
	draw(pass, o.count[era], 1)
}
