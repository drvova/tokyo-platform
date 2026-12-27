package render

import "vendor:wgpu"

// Match skyline.wgsl, which makes everything up.
@(private = "file")
ACROSS :: 34
@(private = "file")
CORNERS :: 12 * 30

@(private, require_results)
skyline_pipeline :: proc() -> wgpu.RenderPipeline {
	return create_pipeline(
		STATION_SHADER + #load("skyline.wgsl", string),
		{r.frame_layout}, {}, SCENE_FORMAT, true,
	)
}

@(private)
skyline_draw :: proc(pipeline: wgpu.RenderPipeline, pass: wgpu.RenderPassEncoder) {
	wgpu.RenderPassEncoderSetPipeline(pass, pipeline)
	draw(pass, ACROSS * ACROSS * CORNERS, 1)
}
