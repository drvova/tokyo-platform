package render

import "vendor:wgpu"

@(private)
Sky :: struct {
	layout:   wgpu.BindGroupLayout,
	bindings: wgpu.BindGroup,
	pipeline: wgpu.RenderPipeline,
}

@(private)
sky_init :: proc(sky: ^Sky) {
	sky.layout = bind_group_layout({texture_entry(0, ._2D), sampler_entry(1)})
	sky.pipeline = create_pipeline(
		#load("station.wgsl", string) + #load("sky.wgsl", string),
		{r.frame_layout, sky.layout},
		{},
		SCENE_FORMAT,
		true,
	)
}

@(private)
sky_bind :: proc(sky: ^Sky) {
	sky.bindings = bind_group(sky.layout, {
		{textureView = r.textures[.Sky]},
		{sampler = wgpu.DeviceCreateSampler(r.device, &{
			addressModeU  = .Repeat,
			addressModeV  = .ClampToEdge,
			magFilter     = .Linear,
			minFilter     = .Linear,
			lodMaxClamp   = 32,
			maxAnisotropy = 1,
		})},
	})
}

// Fills whatever the pass has left empty, so it follows everything opaque.
@(private)
sky_draw :: proc(sky: ^Sky, pass: wgpu.RenderPassEncoder) {
	wgpu.RenderPassEncoderSetPipeline(pass, sky.pipeline)
	wgpu.RenderPassEncoderSetBindGroup(pass, 1, sky.bindings)
	wgpu.RenderPassEncoderDraw(pass, 3, 1, 0, 0)
}
