package render

import "core:math/linalg"
import "core:slice"
import "vendor:wgpu"

@(private)
BLOOM_LEVELS :: 5

@(private)
POST_SHADER :: STATION_SHADER + #load("generated/resolve.wgsl", string) + #load("post.wgsl", string)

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
	age:                           f32,
	opacity:                       f32,
	head_motion:                   matrix[4, 4]f32,
	head:                          [3]f32,
	bounces:                       b32,
	drink_motion:                  matrix[4, 4]f32,
	drink:                         [3]f32,
	drink_radius:                  f32,
}
#assert(size_of(Post_Frame) == 432)

// What the camera sees, and what has moved.
@(private)
Shot :: struct {
	view, projection:                matrix[4, 4]f32,
	jitter:                          [2]f32, // Added to the projection when drawing.
	time, walking, train_speed, age: f32,
}

// Passes between the drawn scene and the display.
@(private)
Post :: struct {
	frame:                                                     wgpu.Buffer,
	color_format:                                              wgpu.TextureFormat, // Of the images without alpha.
	depth_layout, antialias_layout, bloom_layout, film_layout: wgpu.BindGroupLayout,
	crossing_layout, fade_layout:                              wgpu.BindGroupLayout,
	occlusion, shafts, antialias, bright, soften, film:        wgpu.RenderPipeline,
	still, crossing, backdrop, fade, fade_still:               wgpu.RenderPipeline,
	meter:                                                     wgpu.RenderPipeline,
	exposure:                                                  Image, // One texel, which `meter` adapts.
	drawn:                                                     u32, // Frames so far.
	time:                                                      f32, // Of the last frame.
	previous:                                                  matrix[4, 4]f32, // As in `Post_Frame`.
}

@(private)
Image :: struct {
	texture: wgpu.Texture,
	view:    wgpu.TextureView,
}

// The images that the camera can film.
@(private)
Reel :: enum {
	Dry, // As drawn.
	Flooded,
	History_0,
	History_1,
}

// Everything the size of the canvas or a fraction of it.
@(private)
Target :: struct {
	size:                                   [2]f32,
	color, depth, occlusion, shafts, bloom: Image,
	lit:                                    Image, // With the light of bounces.odin. Nil without.
	bounces:                                [2]Image, // Written in turn.
	latest_bounces:                         int,
	flooded:                                Image, // With the distance to the surface in alpha.
	history:                                [2]Image, // Written in turn.
	latest:                                 int, // The history written last.
	remembered:                             Maybe(Era), // What the history shows.
	mirrors:                                Mirrors,
	// Filmed without the avatar, while it fades. Before that, what is behind a bottle.
	backdrop:                               Image,
	stills:                                 [Era]Image, // Of both years, while one turns into the other.
	bloom_levels:                           [BLOOM_LEVELS]wgpu.TextureView, // Nil past the smallest.
	depth_bindings:                         wgpu.BindGroup,
	water_bindings:                         wgpu.BindGroup,
	crossing_bindings, fade_bindings:       wgpu.BindGroup,
	behind_bindings:                        wgpu.BindGroup, // For `bottle_draw`.
	bounces_bindings:                       [Era][2]wgpu.BindGroup, // Reading those.
	relight_bindings:                       [2]wgpu.BindGroup,
	antialias_bindings:                     [Era][2]wgpu.BindGroup, // Reading that history.
	meter_bindings:                         [Era]wgpu.BindGroup,
	bright_bindings:                        [Reel]wgpu.BindGroup,
	soften_bindings:                        [BLOOM_LEVELS - 1]wgpu.BindGroup, // Reading that level.
	film_bindings:                          [Reel]wgpu.BindGroup,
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
		{binding = 6, visibility = {.Vertex}, texture = {sampleType = .Float, viewDimension = ._2D}},
	})

	p.crossing_layout = bind_group_layout({
		uniform_entry(0),
		depth_texture_entry(1),
		texture_entry(2, ._2D),
		texture_entry(3, ._2D),
	})
	p.fade_layout = bind_group_layout({uniform_entry(0), depth_texture_entry(1), texture_entry(2, ._2D)})

	OCCLUSION :: POST_SHADER + #load("occlusion.wgsl", string)
	SHAFTS :: POST_SHADER + #load("shafts.wgsl", string)
	ANTIALIAS :: POST_SHADER + #load("generated/temporal.wgsl", string) + #load("antialias.wgsl", string)
	BLOOM :: #load("generated/bloom.wgsl", string) + #load("bloom.wgsl", string)
	FILM :: POST_SHADER + #load("generated/film.wgsl", string) + #load("film.wgsl", string)
	CROSSING :: POST_SHADER + #load("crossing.wgsl", string)
	FADE :: POST_SHADER + #load("fade.wgsl", string)
	p.occlusion = create_pipeline(OCCLUSION, {r.frame_layout, p.depth_layout}, {}, .RG16Float, false)
	p.meter = create_pipeline(POST_SHADER + #load("generated/meter.wgsl", string) + #load("meter.wgsl", string), {r.frame_layout, p.fade_layout}, {}, SCENE_FORMAT, false, blend = .Fade)
	p.exposure = create_image(SCENE_FORMAT, 1, 1, copied = {.CopyDst})
	ones := [4]f16{1, 1, 1, 1}
	write_texture(p.exposure.texture, 0, slice.to_bytes(ones[:]), size_of(ones), 1, {1, 1, 1})
	p.shafts = create_pipeline(SHAFTS, {r.frame_layout, p.depth_layout}, {}, .RGBA16Float, false)
	p.antialias = create_pipeline(ANTIALIAS, {r.frame_layout, p.antialias_layout}, {}, p.color_format, false)
	p.bright = create_pipeline(BLOOM, {p.bloom_layout}, {}, p.color_format, false, "bright")
	p.soften = create_pipeline(BLOOM, {p.bloom_layout}, {}, p.color_format, false, "again")
	p.film = create_pipeline(FILM, {r.frame_layout, p.film_layout}, {}, DISPLAY_FORMAT, false, vertex = "expose")
	p.still = create_pipeline(FILM, {r.frame_layout, p.film_layout}, {}, SCENE_FORMAT, false, "still", vertex = "expose")
	p.crossing = create_pipeline(CROSSING, {r.frame_layout, p.crossing_layout}, {}, DISPLAY_FORMAT, false)
	p.backdrop = create_pipeline(FILM, {r.frame_layout, p.film_layout}, {}, SCENE_FORMAT, false, vertex = "expose")
	p.fade = create_pipeline(FADE, {r.frame_layout, p.fade_layout}, {}, DISPLAY_FORMAT, false, blend = .Fade)
	p.fade_still = create_pipeline(FADE, {r.frame_layout, p.fade_layout}, {}, SCENE_FORMAT, false, blend = .Fade)
}

@(private, require_results)
create_image :: proc(format: wgpu.TextureFormat, width, height: u32, levels: u32 = 1, copied: wgpu.TextureUsageFlags = {}) -> (image: Image) {
	image.texture = create_texture(format, {width, height, 1}, levels, usage = {.RenderAttachment, .TextureBinding} + copied)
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
	t.color = create_image(SCENE_FORMAT, width, height, copied = {.CopySrc})
	t.depth = create_image(DEPTH_FORMAT, width, height)
	t.occlusion = create_image(.RG16Float, (width + 1) / 2, (height + 1) / 2)
	t.shafts = create_image(.RGBA16Float, (width + 3) / 4, (height + 3) / 4)
	if r.bounces.enabled {
		t.lit = create_image(SCENE_FORMAT, width, height)
		for &image in t.bounces {
			image = create_image(SCENE_FORMAT, (width + 1) / 2, (height + 1) / 2)
		}
	}
	t.flooded = create_image(SCENE_FORMAT, width, height)
	t.backdrop = create_image(SCENE_FORMAT, width, height, copied = {.CopyDst})
	t.mirrors = mirrors_create(width, height)
	for &history in t.history {
		history = create_image(p.color_format, width, height)
	}
	for &still in t.stills {
		still = create_image(SCENE_FORMAT, width, height)
	}
	half := [2]u32{max(width / 2, 1), max(height / 2, 1)}
	levels := min(full_levels(half.x, half.y), BLOOM_LEVELS)
	t.bloom = create_image(p.color_format, half.x, half.y, levels)
	for &view, level in t.bloom_levels[:levels] {
		view = level_view(t.bloom.texture, p.color_format, u32(level))
	}

	uniform := wgpu.BindGroupEntry{buffer = p.frame, size = size_of(Post_Frame)}
	depth := wgpu.BindGroupEntry{textureView = t.depth.view}
	dry := t.color.view
	if r.bounces.enabled {
		dry = t.lit.view
		for image, i in t.bounces {
			t.relight_bindings[i] = bind_group(p.antialias_layout, {uniform, depth, {textureView = t.color.view}, {textureView = image.view}})
			for &bindings, era in t.bounces_bindings {
				bindings[i] = bind_group(r.bounces.layout, {
					uniform,
					depth,
					{textureView = t.color.view},
					{textureView = image.view},
					{textureView = r.bounces.views[era]},
				})
			}
		}
	}
	t.depth_bindings = bind_group(p.depth_layout, {uniform, depth})
	t.water_bindings = bind_group(r.water.layout, {
		uniform,
		depth,
		{textureView = dry},
		{textureView = t.occlusion.view},
		{textureView = r.water.waves},
		{buffer = r.water.footsteps, size = wgpu.BufferGetSize(r.water.footsteps)},
		{textureView = t.mirrors.all},
	})
	t.crossing_bindings = bind_group(p.crossing_layout, {
		uniform,
		depth,
		{textureView = t.stills[.Present].view},
		{textureView = t.stills[.Future].view},
	})
	t.behind_bindings = bind_group(r.purchase.behind_layout, {{textureView = t.backdrop.view}})
	t.fade_bindings = bind_group(p.fade_layout, {uniform, depth, {textureView = t.backdrop.view}})
	for &bindings, era in t.meter_bindings {
		bindings = bind_group(p.fade_layout, {uniform, depth, {textureView = dry if era == .Present else t.flooded.view}})
	}
	for &bindings, era in t.antialias_bindings {
		for history, i in t.history {
			bindings[i] = bind_group(p.antialias_layout, {
				uniform,
				depth,
				{textureView = dry if era == .Present else t.flooded.view},
				{textureView = history.view},
			})
		}
	}
	for view, reel in ([Reel]wgpu.TextureView{.Dry = dry, .Flooded = t.flooded.view, .History_0 = t.history[0].view, .History_1 = t.history[1].view}) {
		t.bright_bindings[reel] = bind_group(p.bloom_layout, {{textureView = view}, {sampler = r.clamped}})
		t.film_bindings[reel] = bind_group(p.film_layout, {
			uniform,
			depth,
			{textureView = view},
			{textureView = t.occlusion.view},
			{textureView = t.shafts.view},
			{textureView = t.bloom.view},
			{textureView = p.exposure.view},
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
	release(t.depth_bindings, t.water_bindings, t.crossing_bindings, t.fade_bindings, t.behind_bindings)
	release(..t.soften_bindings[:])
	release(t.meter_bindings[.Present], t.meter_bindings[.Future])
	for bindings in t.antialias_bindings {
		release(bindings[0], bindings[1])
	}
	for bindings in t.bounces_bindings {
		release(bindings[0], bindings[1])
	}
	release(..t.relight_bindings[:])
	for reel in Reel {
		release(t.bright_bindings[reel], t.film_bindings[reel])
	}
	for view in t.bloom_levels {
		if view != nil {
			wgpu.TextureViewRelease(view)
		}
	}
	mirrors_destroy(t.mirrors)
	for image in ([?]Image{
		t.color, t.depth, t.occlusion, t.shafts, t.bloom, t.flooded, t.backdrop, t.lit, t.bounces[0], t.bounces[1],
		t.history[0], t.history[1], t.stills[.Present], t.stills[.Future],
	}) {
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

// Show `era` as drawn in `t`, on top of the frames before it.
@(private)
post_draw :: proc(p: ^Post, t: ^Target, encoder: wgpu.CommandEncoder, display: wgpu.TextureView, era: Era, shot: Shot) {
	is_first := t.remembered != era
	write_post_frame(p, era, shot, is_first)
	light_air(p, t, encoder, era)
	fullscreen(encoder, p.exposure.view, p.meter, {frame_bindings(era), t.meter_bindings[era]}, .Load)
	past := t.latest
	t.latest = 1 - past
	fullscreen(encoder, t.history[t.latest].view, p.antialias, {frame_bindings(era), t.antialias_bindings[era][past]})
	film(p, t, encoder, display, p.film, era, .History_0 if t.latest == 0 else .History_1)
	t.remembered = era
}

// Keep `era` as drawn in `t` for `post_cross`. It is not antialiased.
@(private)
post_still :: proc(p: ^Post, t: ^Target, encoder: wgpu.CommandEncoder, era: Era, shot: Shot) {
	write_post_frame(p, era, shot, true)
	light_air(p, t, encoder, era)
	film(p, t, encoder, t.stills[era].view, p.still, era, .Dry if era == .Present else .Flooded)
	t.remembered = nil
}

// Film `era` as drawn in `t`, before the avatar joins it.
@(private)
post_backdrop :: proc(p: ^Post, t: ^Target, encoder: wgpu.CommandEncoder, era: Era, shot: Shot) {
	write_post_frame(p, era, shot, true)
	light_air(p, t, encoder, era)
	pipeline := p.backdrop if shot.age == 0 || shot.age == 1 else p.still
	film(p, t, encoder, t.backdrop.view, pipeline, era, .Dry if era == .Present else .Flooded)
}

// Cover the avatar on `target` with the backdrop, as far as it is transparent.
@(private)
post_fade :: proc(p: ^Post, t: ^Target, encoder: wgpu.CommandEncoder, target: wgpu.TextureView, format: wgpu.TextureFormat, era: Era) {
	pipeline := p.fade if format == DISPLAY_FORMAT else p.fade_still
	fullscreen(encoder, target, pipeline, {frame_bindings(era), t.fade_bindings}, .Load)
}

// Show one year turning into the other, from stills of both.
@(private)
post_cross :: proc(p: ^Post, t: ^Target, encoder: wgpu.CommandEncoder, display: wgpu.TextureView) {
	fullscreen(encoder, display, p.crossing, {frame_bindings(.Future), t.crossing_bindings})
}

// Finish a frame, however it was shown.
@(private)
post_advance :: proc(p: ^Post, shot: Shot) {
	if shot.age == 0 || shot.age == 1 {
		p.drawn += 1
	}
	p.time = shot.time
	p.previous = shot.projection * shot.view
}

@(private)
write_post_frame :: proc(p: ^Post, era: Era, shot: Shot, is_first: bool) {
	camera := linalg.inverse(shot.view)
	current := shot.projection * shot.view
	sun := (shot.view * [4]f32{expand_values(linalg.normalize(daylights[era].direction)), 0}).xyz
	extent := [2]f32{1 / shot.projection[0, 0], 1 / shot.projection[1, 1]}
	wgpu.QueueWriteBuffer(r.queue, p.frame, 0, &Post_Frame{
		camera            = camera,
		previous          = p.previous,
		view_to_sun       = TO_TEXTURE * sun_projection_matrix(era) * camera,
		sun_direction     = sun,
		time              = shot.time,
		sun_place         = {
			sun.x / (-sun.z * extent.x) * .5 + .5,
			sun.y / (-sun.z * extent.y) * .5 + .5,
			-sun.z,
		},
		elapsed           = shot.time - p.time,
		half_extent       = extent,
		depth_to_nearness = {1, shot.projection[2, 2]} / shot.projection[2, 3],
		jitter            = shot.jitter,
		walking           = shot.walking,
		train_speed       = shot.train_speed,
		is_first          = b32(is_first),
		is_moving         = current != p.previous || (era == .Present && shot.train_speed != 0) || r.purchase.middle != NO_DRINK,
		age               = shot.age,
		opacity           = r.avatar.pose.opacity,
		head_motion       = r.avatar.pose.head_motion,
		head              = r.avatar.pose.head,
		bounces           = b32(r.bounces.enabled),
		drink_motion      = r.purchase.motion,
		drink             = r.purchase.middle,
		drink_radius      = r.purchase.radius,
	}, size_of(Post_Frame))
}

// The light nearby, what the depth alone decides, and the water.
@(private)
light_air :: proc(p: ^Post, t: ^Target, encoder: wgpu.CommandEncoder, era: Era) {
	frame := frame_bindings(era)
	if r.bounces.enabled {
		past := t.latest_bounces
		t.latest_bounces = 1 - past
		fullscreen(encoder, t.bounces[t.latest_bounces].view, r.bounces.gather, {frame, t.bounces_bindings[era][past]})
		fullscreen(encoder, t.lit.view, r.bounces.relight, {frame, t.relight_bindings[t.latest_bounces]})
	}
	fullscreen(encoder, t.occlusion.view, p.occlusion, {frame, t.depth_bindings})
	fullscreen(encoder, t.shafts.view, p.shafts, {frame, t.depth_bindings})
	if era == .Future {
		fullscreen(encoder, t.flooded.view, r.water.pipeline, {frame, t.water_bindings})
	}
}

// Film `reel` through `pipeline`, with its bloom.
@(private)
film :: proc(
	p: ^Post,
	t: ^Target,
	encoder: wgpu.CommandEncoder,
	target: wgpu.TextureView,
	pipeline: wgpu.RenderPipeline,
	era: Era,
	reel: Reel,
) {
	fullscreen(encoder, t.bloom_levels[0], p.bright, {t.bright_bindings[reel]})
	for source, i in t.soften_bindings {
		if source != nil {
			fullscreen(encoder, t.bloom_levels[i + 1], p.soften, {source})
		}
	}
	fullscreen(encoder, target, pipeline, {frame_bindings(era), t.film_bindings[reel]})
}

// Cover `target` with one triangle.
@(private)
fullscreen :: proc(
	encoder: wgpu.CommandEncoder,
	target: wgpu.TextureView,
	pipeline: wgpu.RenderPipeline,
	groups: []wgpu.BindGroup,
	load := wgpu.LoadOp.Clear,
) {
	pass := wgpu.CommandEncoderBeginRenderPass(encoder, &{
		colorAttachmentCount = 1,
		colorAttachments = &wgpu.RenderPassColorAttachment{
			view       = target,
			depthSlice = wgpu.DEPTH_SLICE_UNDEFINED,
			loadOp     = load,
			storeOp    = .Store,
		},
	})
	defer wgpu.RenderPassEncoderRelease(pass)
	wgpu.RenderPassEncoderSetPipeline(pass, pipeline)
	for group, i in groups {
		wgpu.RenderPassEncoderSetBindGroup(pass, u32(i), group)
	}
	draw(pass, 3, 1)
	wgpu.RenderPassEncoderEnd(pass)
}
