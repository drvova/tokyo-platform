package render

import "core:math"
import "core:math/linalg"
import "vendor:wgpu"

// Texels along each side of a face.
@(private)
CAPTURE_SIZE :: 384
@(private)
REFLECTION_SIZE :: 256
// From a mirror down to 8 texels, for full roughness.
@(private)
REFLECTION_LEVELS :: 6
// The rougher half of the levels is integrated rather than sampled.
@(private)
INTEGRATED_LEVEL :: 3
@(private)
SOURCE_LEVELS :: 9 // Down to one texel.

// Where the reflections are seen from: standing height, mid platform.
@(private)
CAPTURE_EYE :: [3]f32{2, 1.57, 8.4}
@(private)
CAPTURE_NEAR, CAPTURE_FAR :: .05, 385

// Which way the camera looks and holds its head for each layer of a cube map.
// Cube maps are mirrored along x, as reflections.wgsl explains.
@(private, rodata)
CUBE_FACES := [6]struct {
	forward, up: [3]f32,
} {
	{{-1, 0, 0}, {0, 1, 0}},
	{{1, 0, 0}, {0, 1, 0}},
	{{0, 1, 0}, {0, 0, -1}},
	{{0, -1, 0}, {0, 0, 1}},
	{{0, 0, 1}, {0, 1, 0}},
	{{0, 0, -1}, {0, 1, 0}},
}

// Capture the station as it stands, with its shadows, and reflect it in every
// later frame of `era`. The train is left out. Until this runs, nothing is reflected.
@(private)
reflect_station :: proc(era: Era, train_nose: f32) {
	capture := create_texture(SCENE_FORMAT, {CAPTURE_SIZE, CAPTURE_SIZE, 6}, usage = {.RenderAttachment, .TextureBinding})
	defer destroy_texture(capture)
	capture_faces(capture, era, train_nose)

	source := create_texture(SCENE_FORMAT, {REFLECTION_SIZE, REFLECTION_SIZE, 6}, SOURCE_LEVELS, usage = {.RenderAttachment, .TextureBinding})
	defer destroy_texture(source)

	layout := bind_group_layout({texture_entry(0, .Cube), sampler_entry(1)})
	defer wgpu.BindGroupLayoutRelease(layout)
	filter :: proc(layout: wgpu.BindGroupLayout, entry: string) -> wgpu.RenderPipeline {
		return create_pipeline(#load("generated/reflections.wgsl", string) + #load("reflections.wgsl", string), {layout}, {}, SCENE_FORMAT, false, entry)
	}
	resample := filter(layout, "resample")
	defer wgpu.RenderPipelineRelease(resample)
	sample_lobe := filter(layout, "sample_lobe")
	defer wgpu.RenderPipelineRelease(sample_lobe)
	integrate_lobe := filter(layout, "integrate_lobe")
	defer wgpu.RenderPipelineRelease(integrate_lobe)

	encoder := wgpu.DeviceCreateCommandEncoder(r.device)
	defer wgpu.CommandEncoderRelease(encoder)
	filter_level(encoder, resample, layout, capture, 0, 1, source, 0)
	for level in u32(1) ..< SOURCE_LEVELS {
		filter_level(encoder, resample, layout, source, level - 1, 1, source, level)
	}
	for level in u32(0) ..< REFLECTION_LEVELS {
		pipeline := integrate_lobe
		if level == 0 {
			pipeline = resample
		} else if level < INTEGRATED_LEVEL {
			pipeline = sample_lobe
		}
		filter_level(encoder, pipeline, layout, source, 0, SOURCE_LEVELS, r.reflections[era], level)
	}
	commands := wgpu.CommandEncoderFinish(encoder)
	defer wgpu.CommandBufferRelease(commands)
	wgpu.QueueSubmit(r.queue, {commands})
	r.mirror[era] = MIRROR
}

@(private, require_results)
capture_view :: proc(i: int) -> matrix[4, 4]f32 {
	face := CUBE_FACES[i]
	return linalg.matrix4_look_at_f32(CAPTURE_EYE, CAPTURE_EYE + face.forward, face.up)
}

@(private)
capture_faces :: proc(capture: wgpu.Texture, era: Era, train_nose: f32) {
	depth := create_texture(DEPTH_FORMAT, {CAPTURE_SIZE, CAPTURE_SIZE, 1}, usage = {.RenderAttachment})
	defer destroy_texture(depth)
	depth_view := wgpu.TextureCreateView(depth)
	defer wgpu.TextureViewRelease(depth_view)
	projection := projection_matrix(math.PI / 2, 1, CAPTURE_NEAR, CAPTURE_FAR)
	for i in 0 ..< len(CUBE_FACES) {
		color_view := face_view(capture, u32(i), 0)
		defer wgpu.TextureViewRelease(color_view)
		encoder := wgpu.DeviceCreateCommandEncoder(r.device)
		defer wgpu.CommandEncoderRelease(encoder)
		view := capture_view(i)
		draw_scene(encoder, color_view, depth_view, {
			size       = CAPTURE_SIZE,
			eye        = CAPTURE_EYE,
			view       = view,
			projection = projection,
			era        = era,
			bodies     = {.Station} if era == .Present else {.Ruins},
			train_nose = train_nose,
		})
		commands := wgpu.CommandEncoderFinish(encoder)
		defer wgpu.CommandBufferRelease(commands)
		// Faces share the frame's uniforms, so each is submitted before the next writes them.
		wgpu.QueueSubmit(r.queue, {commands})
	}
}

// Draw all six faces of one level of `target` from `levels` levels of `source`.
@(private)
filter_level :: proc(
	encoder: wgpu.CommandEncoder,
	pipeline: wgpu.RenderPipeline,
	layout: wgpu.BindGroupLayout,
	source: wgpu.Texture,
	first, levels: u32,
	target: wgpu.Texture,
	level: u32,
) {
	source_view := cube_view(source, first, levels)
	defer wgpu.TextureViewRelease(source_view)
	bindings := bind_group(layout, {{textureView = source_view}, {sampler = r.clamped}})
	defer wgpu.BindGroupRelease(bindings)
	for face in u32(0) ..< 6 {
		view := face_view(target, face, level)
		defer wgpu.TextureViewRelease(view)
		pass := wgpu.CommandEncoderBeginRenderPass(encoder, &{
			colorAttachmentCount = 1,
			colorAttachments = &wgpu.RenderPassColorAttachment{
				view       = view,
				depthSlice = wgpu.DEPTH_SLICE_UNDEFINED,
				loadOp     = .Clear,
				storeOp    = .Store,
			},
		})
		defer wgpu.RenderPassEncoderRelease(pass)
		wgpu.RenderPassEncoderSetPipeline(pass, pipeline)
		wgpu.RenderPassEncoderSetBindGroup(pass, 0, bindings)
		draw(pass, 3, 1, level * 6 + face)
		wgpu.RenderPassEncoderEnd(pass)
	}
}

@(private, require_results)
cube_view :: proc(texture: wgpu.Texture, first, levels: u32) -> wgpu.TextureView {
	return wgpu.TextureCreateView(texture, &{
		format          = SCENE_FORMAT,
		dimension       = .Cube,
		baseMipLevel    = first,
		mipLevelCount   = levels,
		arrayLayerCount = 6,
		aspect          = .All,
	})
}

@(private, require_results)
face_view :: proc(texture: wgpu.Texture, face, level: u32) -> wgpu.TextureView {
	return wgpu.TextureCreateView(texture, &{
		format          = SCENE_FORMAT,
		dimension       = ._2D,
		baseMipLevel    = level,
		mipLevelCount   = 1,
		baseArrayLayer  = face,
		arrayLayerCount = 1,
		aspect          = .All,
	})
}
