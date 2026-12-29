package render

import "../model"
import "../stairs"
import "core:math"
import "core:math/linalg"
import "cull"
import "vendor:wgpu"

// The mirrors on the walls of the toilets. The one in view shows the scene, drawn again as seen
// from behind it.
@(private)
Glass :: struct {
	pipeline: wgpu.RenderPipeline,
	layout:   wgpu.BindGroupLayout,
	corners:  wgpu.Buffer, // `Pane` of the one that is shown.
	image:    wgpu.BindGroup, // What it shows. Nil while none is in view.
	placed:   [dynamic; 4]Placed_Glass, // Set by `glass_place`.
}

@(private)
Placed_Glass :: struct {
	pane: Pane,
	side: f32, // Where along X its front is.
}

// Matches `Pane` in glass.wgsl. All of it lies across X.
@(private)
Pane :: struct {
	low:  [3]f32,
	_:    f32,
	high: [3]f32,
	_:    f32,
}

@(private)
glass_init :: proc(g: ^Glass) {
	g.layout = bind_group_layout({uniform_entry(0), texture_entry(1, ._2D)})
	g.corners = wgpu.DeviceCreateBuffer(r.device, &{usage = {.Uniform, .CopyDst}, size = size_of(Pane)})
	g.pipeline = create_pipeline(
		STATION_SHADER + #load("glass.wgsl", string),
		{r.frame_layout, g.layout}, {}, SCENE_FORMAT, true,
		cull = .None,
	)
}

// The model is gone once the station is loaded.
@(private)
glass_place :: proc(g: ^Glass, glasses: []model.Looking_Glass) {
	clear(&g.placed)
	for glass in glasses {
		half := [3]f64{0, glass.size.y, glass.size.x} / 2
		pane := Pane{low = linalg.to_f32(glass.middle - half), high = linalg.to_f32(glass.middle + half)}
		assert(append(&g.placed, Placed_Glass{pane, f32(glass.side)}) == 1, "Too many mirrors")
	}
}

@(private, require_results)
glass_bind :: proc(g: Glass, image: wgpu.TextureView) -> wgpu.BindGroup {
	return bind_group(g.layout, {{buffer = g.corners, size = size_of(Pane)}, {textureView = image}})
}

// Whether `eye` looks at the front of `pane` from its room, or from the concourse in at the doorway.
@(private="file", require_results)
is_open_to :: proc(pane: Pane, side: f32, eye: [3]f32) -> bool {
	POINTS :: 8 // Closer together than the doorway is wide.
	if (eye.x - pane.low.x) * side <= 0 || eye.y > stairs.CEILING {
		return false
	}
	if eye.z > stairs.BOTTOM {
		return stairs.is_beside({f64(eye.x), f64(eye.z)}) && eye.x * pane.low.x > 0
	}
	doorway := linalg.to_f32(model.TOILET_DOORWAY)
	for i in 0 ..= POINTS {
		z := math.lerp(pane.low.z, pane.high.z, f32(i) / POINTS)
		x := math.lerp(eye.x, pane.low.x, (stairs.BOTTOM - eye.z) / (z - eye.z)) * math.sign(pane.low.x)
		if x > doorway[0] && x < doorway[1] {
			return true
		}
	}
	return false
}

// Draw what the mirror in view shows of `scene`, if there is one, only as far as it is seen.
// `projection` is without jitter. This also draws the avatar's shadow if it `needs_cast`.
@(private)
glass_reflect :: proc(g: ^Glass, m: Mirrors, scene: Scene, projection: matrix[4, 4]f32, needs_cast: ^bool) {
	FLIP_X :: matrix[4, 4]f32{
		-1, 0, 0, 0,
		0, 1, 0, 0,
		0, 0, 1, 0,
		0, 0, 0, 1,
	}
	g.image = nil
	for glass in g.placed {
		pane, side := glass.pane, glass.side
		x := pane.low.x
		if !is_open_to(pane, side, scene.eye) {
			continue
		}
		behind := scene
		behind.size = m.size
		behind.projection = projection
		behind.eye.x = 2 * x - scene.eye.x
		// Mirrored twice, so that front faces stay in front.
		behind.view = FLIP_X * scene.view * linalg.matrix4_translate_f32({2 * x, 0, 0}) * FLIP_X
		behind.cut = [4]f32{side, 0, 0, side * x}
		corners := [?][3]f32{pane.low, {x, pane.low.y, pane.high.z}, {x, pane.high.y, pane.low.z}, pane.high}
		behind.area = cull.outline(corners[:], projection * behind.view, behind.size) or_continue
		// Those who look into it see themselves, even in first person.
		if scene.avatar != .Absent && !r.avatar.is_sleeves {
			behind.avatar = .Seen
		}
		wgpu.QueueWriteBuffer(r.queue, g.corners, 0, &pane, size_of(pane))
		// They share the uniforms, so each is submitted before the next writes them.
		encoder := wgpu.DeviceCreateCommandEncoder(r.device)
		defer wgpu.CommandEncoderRelease(encoder)
		if needs_cast^ {
			avatar_cast(&r.avatar, encoder)
			needs_cast^ = false
		}
		draw_scene(encoder, m.levels[1], m.depth.view, behind)
		commands := wgpu.CommandEncoderFinish(encoder)
		defer wgpu.CommandBufferRelease(commands)
		wgpu.QueueSubmit(r.queue, {commands})
		g.image = m.glass
		return // Nobody sees into both rooms at once.
	}
}

@(private)
glass_draw :: proc(g: ^Glass, pass: wgpu.RenderPassEncoder) {
	if g.image == nil {
		return
	}
	wgpu.RenderPassEncoderSetPipeline(pass, g.pipeline)
	wgpu.RenderPassEncoderSetBindGroup(pass, 1, g.image)
	draw(pass, 6, 1)
}
