package render

import "../model"
import "../stairs"
import "core:math"
import "vendor:wgpu"

// Dust over the platform in 2026, and pollen in 2126. dust.wgsl moves it.
@(private)
Dust :: struct {
	pipeline: wgpu.RenderPipeline,
	specks:   wgpu.Buffer,
}

@(private)
SPECKS :: 2300
// In the concourse, where the lamps show it.
@(private)
SPECKS_BELOW :: 700

@(private)
dust_init :: proc(d: ^Dust) {
	d.pipeline = create_pipeline(
		STATION_SHADER + #load("dust.wgsl", string),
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

	seed := model.Random(4338)
	specks := make([][3]f32, SPECKS + SPECKS_BELOW)
	for &speck in specks[:SPECKS] {
		speck.x = f32(model.random(&seed) * 9 - 4.5)
		speck.y = f32(model.random(&seed) * 3.4 + .13)
		speck.z = f32(model.random(&seed) * 108 - 54)
	}
	for &speck in specks[SPECKS:] {
		speck.x = f32(model.random(&seed) * 6.8 - 3.4)
		speck.y = f32(math.lerp(stairs.FLOOR + .15, stairs.CEILING - .25, model.random(&seed)))
		speck.z = f32(stairs.BOTTOM - .3 - model.random(&seed) * 16)
	}
	d.specks = upload_buffer({.Vertex}, specks)
}

@(private)
dust_draw :: proc(d: Dust, pass: wgpu.RenderPassEncoder) {
	wgpu.RenderPassEncoderSetPipeline(pass, d.pipeline)
	wgpu.RenderPassEncoderSetVertexBuffer(pass, 0, d.specks, 0, wgpu.BufferGetSize(d.specks))
	draw(pass, 6, SPECKS + SPECKS_BELOW)
}
