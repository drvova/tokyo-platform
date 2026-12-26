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
	sky.layout = bind_group_layout({texture_entry(0, ._2D), sampler_entry(1), texture_entry(2, ._2D), sampler_entry(3)})
	sky.pipeline = create_pipeline(
		STATION_SHADER + #load("singularity.wgsl", string) + #load("sky.wgsl", string),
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
		{textureView = wgpu.TextureCreateView(create_eddies())},
		{sampler = surface_sampler(.Repeat, 1)},
	})
}

// Even noise for the eclipse's clouds, stars and gas.
@(private, require_results)
create_eddies :: proc() -> wgpu.Texture {
	SIZE :: 256
	texels := make([]byte, SIZE * SIZE * 4)
	defer delete(texels)
	seed := Random(4413)
	for &texel in texels {
		texel = byte(random(&seed) * 256)
	}
	levels := full_levels(SIZE, SIZE)
	size := wgpu.Extent3D{SIZE, SIZE, 1}
	texture := create_texture(.RGBA8Unorm, size, levels, usage = {.TextureBinding, .CopyDst, .RenderAttachment})
	write_texture(texture, 0, texels, SIZE * 4, SIZE, size)
	fill_mipmaps(texture, .RGBA8Unorm, levels)
	return texture
}

// Fills whatever the pass has left empty, so it follows everything opaque.
@(private)
sky_draw :: proc(sky: ^Sky, pass: wgpu.RenderPassEncoder) {
	wgpu.RenderPassEncoderSetPipeline(pass, sky.pipeline)
	wgpu.RenderPassEncoderSetBindGroup(pass, 1, sky.bindings)
	wgpu.RenderPassEncoderDraw(pass, 3, 1, 0, 0)
}
