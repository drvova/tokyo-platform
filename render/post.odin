package render

import "core:math/linalg"
import "vendor:wgpu"

@(private)
BLOOM_LEVELS :: 5

@(private)
POST_SHADER :: STATION_SHADER + #load("post.wgsl", string)

// Matches `Post` in post.wgsl.
@(private)
Post_Frame :: struct {
	camera, previous, view_to_sun: matrix[4, 4]f32,
	sun_direction:                 [3]f32,
	time:                          f32,
	sun_place:                     [3]f32,
	elapsed:                       f32,
	half_extent:                   [2]f32,
	depth_to_nearness:             [2]f32,
	jitter:                        [2]f32,
	walking:                       f32,
	train_speed:                   f32,
	is_first, is_moving:           b32,
	_:                             [2]f32,
}
#assert(size_of(Post_Frame) == 272)

// Passes between the drawn scene and the display.
@(private)
Post :: struct {
	frame:                                                     wgpu.Buffer,
	color_format:                                              wgpu.TextureFormat, // Of the images without alpha.
	depth_layout, antialias_layout, bloom_layout, film_layout: wgpu.BindGroupLayout,
	occlusion, shafts, antialias, bright, soften, film:        wgpu.RenderPipeline,
	drawn:                                                     u32, // Frames so far.
	time:                                                      f32, // Of the last frame.
	previous:                                                  matrix[4, 4]f32, // As in `Post_Frame`.
}

@(private)
Image :: struct {
	texture: wgpu.Texture,
	view:    wgpu.TextureView,
}

// Everything the size of the canvas or a fraction of it.
@(private)
Target :: struct {
	size:                                   [2]f32,
	color, depth, occlusion, shafts, bloom: Image,
	history:                                [2]Image, // Written in turn.
	latest:                                 int, // The history written last.
	is_new:                                 bool, // No frame has been drawn.
	bloom_levels:                           [BLOOM_LEVELS]wgpu.TextureView, // Nil past the smallest.
	depth_bindings:                         wgpu.BindGroup,
	antialias_bindings:                     [2]wgpu.BindGroup, // Reading that history.
	bright_bindings:                        [2]wgpu.BindGroup, // Likewise.
	soften_bindings:                        [BLOOM_LEVELS - 1]wgpu.BindGroup, // Reading that level.
	film_bindings:                          [2]wgpu.BindGroup, // Reading that history.
}

// Offsets within a pixel, from the Halton sequence in bases 2 and 3.
@(private, rodata)
jitters := [8][2]f32 {
	{0, 1. / 6},
	{1. / 4, -1. / 6},
	{-1. / 4, 7. / 18},
	{3. / 8, 1. / 18},
	{-1. / 8, -5. / 18},
	{1. / 8, 5. / 18},
	{-3. / 8, -1. / 18},
	{7. / 16, -7. / 18},
}

@(private)
post_init :: proc(p: ^Post) {
	p.frame = wgpu.DeviceCreateBuffer(r.device, &{usage = {.Uniform, .CopyDst}, size = size_of(Post_Frame)})
	p.color_format = .RG11B10Ufloat if wgpu.DeviceHasFeature(r.device, .RG11B10UfloatRenderable) else SCENE_FORMAT

	p.depth_layout = bind_group_layout({uniform_entry(0), depth_texture_entry(1)})
	p.antialias_layout = bind_group_layout({
		uniform_entry(0),
		depth_texture_entry(1),
		texture_entry(2, ._2D),
		texture_entry(3, ._2D),
	})
	p.bloom_layout = bind_group_layout({texture_entry(0, ._2D), sampler_entry(1)})
	p.film_layout = bind_group_layout({
		uniform_entry(0),
		depth_texture_entry(1),
		texture_entry(2, ._2D),
		texture_entry(3, ._2D),
		texture_entry(4, ._2D),
		texture_entry(5, ._2D),
	})

	OCCLUSION :: POST_SHADER + #load("occlusion.wgsl", string)
	SHAFTS :: POST_SHADER + #load("shafts.wgsl", string)
	ANTIALIAS :: POST_SHADER + #load("antialias.wgsl", string)
	BLOOM :: #load("bloom.wgsl", string)
	FILM :: POST_SHADER + #load("film.wgsl", string)
	p.occlusion = create_pipeline(OCCLUSION, {r.frame_layout, p.depth_layout}, {}, .RG16Float, false)
	p.shafts = create_pipeline(SHAFTS, {r.frame_layout, p.depth_layout}, {}, .RGBA16Float, false)
	p.antialias = create_pipeline(ANTIALIAS, {r.frame_layout, p.antialias_layout}, {}, p.color_format, false)
	p.bright = create_pipeline(BLOOM, {p.bloom_layout}, {}, p.color_format, false, "bright")
	p.soften = create_pipeline(BLOOM, {p.bloom_layout}, {}, p.color_format, false, "again")
	p.film = create_pipeline(FILM, {r.frame_layout, p.film_layout}, {}, DISPLAY_FORMAT, false)
}

@(private, require_results)
create_image :: proc(format: wgpu.TextureFormat, width, height: u32, levels: u32 = 1) -> (image: Image) {
	image.texture = create_texture(format, {width, height, 1}, levels, usage = {.RenderAttachment, .TextureBinding})
	image.view = wgpu.TextureCreateView(image.texture)
	return
}

@(private)
destroy_image :: proc(image: Image) {
	wgpu.TextureViewRelease(image.view)
	destroy_texture(image.texture)
}

@(private, require_results)
target_create :: proc(p: ^Post, width, height: u32) -> (t: Target) {
	t.size = {f32(width), f32(height)}
	t.is_new = true
	t.color = create_image(SCENE_FORMAT, width, height)
	t.depth = create_image(DEPTH_FORMAT, width, height)
	t.occlusion = create_image(.RG16Float, (width + 1) / 2, (height + 1) / 2)
	t.shafts = create_image(.RGBA16Float, (width + 3) / 4, (height + 3) / 4)
	for &history in t.history {
		history = create_image(p.color_format, width, height)
	}
	half := [2]u32{max(width / 2, 1), max(height / 2, 1)}
	levels := min(full_levels(half.x, half.y), BLOOM_LEVELS)
	t.bloom = create_image(p.color_format, half.x, half.y, levels)
	for &view, level in t.bloom_levels[:levels] {
		view = level_view(t.bloom.texture, p.color_format, u32(level))
	}

	uniform := wgpu.BindGroupEntry{buffer = p.frame, size = size_of(Post_Frame)}
	depth := wgpu.BindGroupEntry{textureView = t.depth.view}
	t.depth_bindings = bind_group(p.depth_layout, {uniform, depth})
	for history, i in t.history {
		t.antialias_bindings[i] = bind_group(p.antialias_layout, {
			uniform,
			depth,
			{textureView = t.color.view},
			{textureView = history.view},
		})
		t.bright_bindings[i] = bind_group(p.bloom_layout, {{textureView = history.view}, {sampler = r.clamped}})
		t.film_bindings[i] = bind_group(p.film_layout, {
			uniform,
			depth,
			{textureView = history.view},
			{textureView = t.occlusion.view},
			{textureView = t.shafts.view},
			{textureView = t.bloom.view},
		})
	}
	for view, level in t.bloom_levels[:levels - 1] {
		t.soften_bindings[level] = bind_group(p.bloom_layout, {{textureView = view}, {sampler = r.clamped}})
	}
	return
}

@(private)
target_destroy :: proc(t: ^Target) {
	release :: proc(groups: ..wgpu.BindGroup) {
		for group in groups {
			if group != nil {
				wgpu.BindGroupRelease(group)
			}
		}
	}
	release(t.depth_bindings)
	release(..t.antialias_bindings[:])
	release(..t.bright_bindings[:])
	release(..t.soften_bindings[:])
	release(..t.film_bindings[:])
	for view in t.bloom_levels {
		if view != nil {
			wgpu.TextureViewRelease(view)
		}
	}
	for image in ([?]Image{t.color, t.depth, t.occlusion, t.shafts, t.bloom, t.history[0], t.history[1]}) {
		if image.texture != nil {
			destroy_image(image)
		}
	}
}

// How far to shift the next frame in clip space.
@(private, require_results)
post_jitter :: proc(p: ^Post, t: ^Target) -> [2]f32 {
	return jitters[p.drawn % len(jitters)] * 2 / t.size
}

// Show the scene in `t`, which was drawn from `view` with `projection` shifted by
// `jitter`.
@(private)
post_draw :: proc(
	p: ^Post,
	t: ^Target,
	encoder: wgpu.CommandEncoder,
	display: wgpu.TextureView,
	view, projection: matrix[4, 4]f32,
	jitter: [2]f32,
	time, walking, train_speed: f32,
) {
	camera := linalg.inverse(view)
	current := projection * view
	sun := (view * [4]f32{expand_values(linalg.normalize(SUN_DIRECTION)), 0}).xyz
	// The shadow map's rows run downwards.
	to_texture := matrix[4, 4]f32{
		.5, 0, 0, .5,
		0, -.5, 0, .5,
		0, 0, 1, 0,
		0, 0, 0, 1,
	}
	extent := [2]f32{1 / projection[0, 0], 1 / projection[1, 1]}
	wgpu.QueueWriteBuffer(r.queue, p.frame, 0, &Post_Frame{
		camera            = camera,
		previous          = p.previous,
		view_to_sun       = to_texture * sun_projection_matrix() * camera,
		sun_direction     = sun,
		time              = time,
		sun_place         = {
			sun.x / (-sun.z * extent.x) * .5 + .5,
			sun.y / (-sun.z * extent.y) * .5 + .5,
			-sun.z,
		},
		elapsed           = time - p.time,
		half_extent       = extent,
		depth_to_nearness = {1, projection[2, 2]} / projection[2, 3],
		jitter            = jitter,
		walking           = walking,
		train_speed       = train_speed,
		is_first          = b32(t.is_new),
		is_moving         = current != p.previous || train_speed != 0,
	}, size_of(Post_Frame))

	past := t.latest
	t.latest = 1 - past
	frame := r.frame_bindings[.Station]
	fullscreen(encoder, t.occlusion.view, p.occlusion, {frame, t.depth_bindings})
	fullscreen(encoder, t.shafts.view, p.shafts, {frame, t.depth_bindings})
	fullscreen(encoder, t.history[t.latest].view, p.antialias, {frame, t.antialias_bindings[past]})
	fullscreen(encoder, t.bloom_levels[0], p.bright, {t.bright_bindings[t.latest]})
	for source, i in t.soften_bindings {
		if source != nil {
			fullscreen(encoder, t.bloom_levels[i + 1], p.soften, {source})
		}
	}
	fullscreen(encoder, display, p.film, {frame, t.film_bindings[t.latest]})

	t.is_new = false
	p.drawn += 1
	p.time = time
	p.previous = current
}

// Cover `target` with one triangle.
@(private)
fullscreen :: proc(
	encoder: wgpu.CommandEncoder,
	target: wgpu.TextureView,
	pipeline: wgpu.RenderPipeline,
	groups: []wgpu.BindGroup,
) {
	pass := wgpu.CommandEncoderBeginRenderPass(encoder, &{
		colorAttachmentCount = 1,
		colorAttachments = &wgpu.RenderPassColorAttachment{
			view       = target,
			depthSlice = wgpu.DEPTH_SLICE_UNDEFINED,
			loadOp     = .Clear,
			storeOp    = .Store,
		},
	})
	defer wgpu.RenderPassEncoderRelease(pass)
	wgpu.RenderPassEncoderSetPipeline(pass, pipeline)
	for group, i in groups {
		wgpu.RenderPassEncoderSetBindGroup(pass, u32(i), group)
	}
	wgpu.RenderPassEncoderDraw(pass, 3, 1, 0, 0)
	wgpu.RenderPassEncoderEnd(pass)
}
