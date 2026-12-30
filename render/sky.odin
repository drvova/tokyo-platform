package render

import "../model"
import "vendor:wgpu"

@(private)
Sky :: struct {
	layout:   wgpu.BindGroupLayout,
	bindings: [Era]wgpu.BindGroup,
	pipeline: wgpu.RenderPipeline,
}

@(private)
sky_init :: proc(sky: ^Sky) {
	sky.layout = bind_group_layout({texture_entry(0, ._2D), sampler_entry(1), texture_entry(2, ._2D)})
	sky.pipeline = create_pipeline(
		STATION_SHADER + #load("singularity.wgsl", string) + #load("generated/singularity.wgsl", string) + #load("sky.wgsl", string),
		{r.frame_layout, sky.layout},
		{},
		SCENE_FORMAT,
		true,
	)
}

@(private)
sky_bind :: proc(sky: ^Sky) {
	around := wgpu.DeviceCreateSampler(r.device, &{
		addressModeU  = .Repeat,
		addressModeV  = .ClampToEdge,
		magFilter     = .Linear,
		minFilter     = .Linear,
		lodMaxClamp   = 32,
		maxAnisotropy = 1,
	})
	eddies := wgpu.TextureCreateView(create_eddies())
	for &bindings, era in sky.bindings {
		bindings = bind_group(sky.layout, {
			{textureView = r.textures[daylights[era].panorama]},
			{sampler = around},
			{textureView = eddies},
		})
	}
}

// Even noise for the eclipse's clouds, stars and gas.
@(private, require_results)
create_eddies :: proc() -> wgpu.Texture {
	texels := eddy_texels()
	defer delete(texels)
	return upload_repeating(texels, EDDY_SIZE)
}

@(private)
EDDY_SIZE :: 256

@(private, require_results)
eddy_texels :: proc() -> []byte {
	texels := make([]byte, EDDY_SIZE * EDDY_SIZE * 4)
	seed := model.Random(4413)
	for &texel in texels {
		texel = byte(model.random(&seed) * 256)
	}
	return texels
}

// Fills whatever the pass has left empty, so it follows everything opaque.
@(private)
sky_draw :: proc(sky: ^Sky, pass: wgpu.RenderPassEncoder, era: Era) {
	wgpu.RenderPassEncoderSetPipeline(pass, sky.pipeline)
	wgpu.RenderPassEncoderSetBindGroup(pass, 1, sky.bindings[era])
	draw(pass, 3, 1)
}
