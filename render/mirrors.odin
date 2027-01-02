package render

import "core:math"
import "core:math/linalg"
import "cull"
import "vendor:wgpu"

// The scene of 2126 as the water sees it from below, for water.wgsl to reflect.
@(private)
Mirrors :: struct {
	// The tracks or, from below the platform, the concourse. Then the paving or, from there, what a
	// mirror on the wall shows.
	image:         wgpu.Texture,
	all:           wgpu.TextureView,
	levels:        [2]wgpu.TextureView,
	depth:         Image,
	glass:         wgpu.BindGroup, // For the mirror on the wall to show it.
	size, puddles: [2]f32, // Of the image, and of what the paving takes up of it.
}

// Share of the canvas along each side.
@(private)
TRACK_MIRROR  :: .75
@(private)
PUDDLE_MIRROR :: .54

@(private)
FLIP :: matrix[4, 4]f32{
	1, 0, 0, 0,
	0, -1, 0, 0,
	0, 0, 1, 0,
	0, 0, 0, 1,
}

@(private, require_results)
mirrors_create :: proc(width, height: u32) -> (m: Mirrors) {
	scaled :: proc(width, height: u32, share: f64) -> [2]f32 {
		return {f32(math.ceil(f64(width) * share)), f32(math.ceil(f64(height) * share))}
	}
	m.size = scaled(width, height, TRACK_MIRROR)
	m.puddles = scaled(width, height, PUDDLE_MIRROR)
	columns, rows := u32(m.size.x), u32(m.size.y)
	m.image = create_texture(SCENE_FORMAT, {columns, rows, len(m.levels)}, usage = {.RenderAttachment, .TextureBinding})
	m.all = wgpu.TextureCreateView(m.image, &{
		format          = SCENE_FORMAT,
		dimension       = ._2DArray,
		mipLevelCount   = 1,
		arrayLayerCount = len(m.levels),
		aspect          = .All,
	})
	for &level, i in m.levels {
		level = face_view(m.image, u32(i), 0)
	}
	m.depth = create_image(DEPTH_FORMAT, columns, rows)
	m.glass = glass_bind(r.glass, m.levels[1])
	return
}

@(private)
mirrors_destroy :: proc(m: Mirrors) {
	if m.image == nil {
		return
	}
	wgpu.BindGroupRelease(m.glass)
	for level in m.levels {
		wgpu.TextureViewRelease(level)
	}
	wgpu.TextureViewRelease(m.all)
	destroy_texture(m.image)
	destroy_image(m.depth)
}

@(private, require_results)
mirror_view :: proc(view: matrix[4, 4]f32, level: f32) -> matrix[4, 4]f32 {
	return FLIP * view * linalg.matrix4_translate_f32({0, 2 * level, 0}) * FLIP
}

// Draw `scene` for each level of water in view, only as far as the water can reflect it.
// The first also draws the avatar's shadow if it `needs_cast`.
@(private)
mirrors_draw :: proc(m: Mirrors, scene: Scene, needs_cast: ^bool) {
	levels := [?]f32{TRACK_LEVEL, PUDDLE_LEVEL}
	sizes := [?][2]f32{m.size, m.puddles}
	steepest := [?]f32{cull.STEEPEST_FLOOD, cull.STEEPEST_PUDDLE}
	w := &r.water
	pools := w.pools
	is_down := scene.eye.y < 0 // Nobody sees the tracks from there. Matches water.wgsl.
	if is_down {
		levels[0], steepest[0], pools[0] = HALL_LEVEL, cull.STEEPEST_PUDDLE, w.hall[:]
	}
	for level, i in levels {
		if is_down && i > 0 {
			break
		}
		below := scene
		below.size = sizes[i]
		below.eye.y = 2 * level - scene.eye.y
		// Upside down twice, so that front faces stay in front.
		below.view = mirror_view(scene.view, level)
		below.cut = [4]f32{0, 1, 0, level}
		below.area = cull.footprint(
			pools[i],
			level, steepest[i],
			w.steps[:] if level != TRACK_LEVEL else nil,
			scene.time,
			below.projection * below.view, below.projection,
			below.eye,
			below.size,
		) or_continue
		// They share the uniforms, so each is submitted before the next writes them.
		encoder := wgpu.DeviceCreateCommandEncoder(r.device)
		defer wgpu.CommandEncoderRelease(encoder)
		if needs_cast^ {
			avatar_cast(&r.avatar, encoder)
			needs_cast^ = false
		}
		draw_scene(encoder, m.levels[i], m.depth.view, below)
		commands := wgpu.CommandEncoderFinish(encoder)
		defer wgpu.CommandBufferRelease(commands)
		wgpu.QueueSubmit(r.queue, {commands})
	}
}

// Whether the water reflects the station drawn again from below in every later frame,
// or, as at the start, what is on the screen.
use_mirrors :: proc(enabled: bool) {
	r.uses_mirrors = enabled
}
