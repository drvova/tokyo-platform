package render

import "../restroom"
import "core:math/linalg"
import "vendor:wgpu"

// The water that runs in the toilets.
@(private)
Plumbing :: struct {
	fly:      Fly,
	pipeline: wgpu.RenderPipeline,
	bindings: wgpu.BindGroup,
	waters:   wgpu.Buffer, // `count` of them.
	count:    u32,
}

// As in plumbing.wgsl.
@(private="file")
Shape :: enum u32 {
	Jet, // Falls from `at` by `size.y`, `size.x` thick.
	Pool, // Around `at`, `size.x` across and `size.z` out of the wall to each side.
	Bowl, // From the rim around `at`, as wide as a pool, down by `size.y`.
	Sheet, // Down a wall from the middle of its upper edge at `at`, `size.x` to each side and `size.y` high.
}

// In the space of its fixture, as `restroom.place` has it.
@(private="file")
Water :: struct {
	shape:    Shape,
	at, size: [3]f64,
}

// Matches `Water` in plumbing.wgsl.
@(private="file")
Water_Frame :: struct {
	at:    [3]f32, // In the station.
	shape: Shape,
	size:  [3]f32,
	flow:  f32, // Signed as the fixture faces along X.
}

@(private="file")
MOST_WATERS :: 4 * len(restroom.fixtures)

// The parts in scripts/fittings.mjs that it runs from and into.
@(private="file", rodata)
waters := [restroom.Kind][4]Water{
	.Tap = {
		{.Jet, {0, .958, .17}, {.0095, .216, 0}},
		{.Pool, {0, .743, .19}, {.085, 0, .07}},
		{}, {},
	},
	.Toilet = {
		{.Bowl, {0, .378, .43}, {.133, .13, .178}},
		{.Pool, {0, .247, .426}, {.079, 0, .106}},
		{.Jet, {0, .87, .095}, {.006, .068, 0}},
		{.Pool, {0, .803, .086}, {.1, 0, .037}},
	},
	.Urinal = {
		{.Sheet, {0, 1.02, .072}, {.125, .56, 0}},
		{.Sheet, {0, .5, .083}, {.1, .23, 0}},
		{.Pool, {0, .272, .18}, {.1, 0, .075}},
		{},
	},
}

@(private)
plumbing_init :: proc(p: ^Plumbing) {
	fly_init(&p.fly)
	SIZE :: MOST_WATERS * size_of(Water_Frame)
	layout := bind_group_layout({uniform_entry(0)})
	p.waters = wgpu.DeviceCreateBuffer(r.device, &{usage = {.Uniform, .CopyDst}, size = SIZE})
	p.bindings = bind_group(layout, {{buffer = p.waters, size = SIZE}})
	p.pipeline = create_pipeline(
		STATION_SHADER + #load("plumbing.wgsl", string),
		{r.frame_layout, layout}, {}, SCENE_FORMAT, true,
		cull = .None, blend = .Over,
	)
}

// Show how much water runs at each of the fixtures from the next frame on.
run_water :: proc(flows: restroom.Flows) {
	frames: [dynamic; MOST_WATERS]Water_Frame
	for f, i in restroom.fixtures {
		if flows[i] == 0 {
			continue
		}
		for water in waters[f.kind] {
			if water.size == 0 {
				continue
			}
			append(&frames, Water_Frame{
				at    = linalg.to_f32(restroom.place(f, water.at)),
				shape = water.shape,
				size  = linalg.to_f32(water.size),
				flow  = f32(flows[i] * restroom.out_of(f)),
			})
		}
	}
	p := &r.plumbing
	p.count = u32(len(frames))
	if p.count > 0 {
		wgpu.QueueWriteBuffer(r.queue, p.waters, 0, &frames[0], uint(len(frames) * size_of(Water_Frame)))
	}
}

@(private)
plumbing_draw :: proc(p: Plumbing, pass: wgpu.RenderPassEncoder) {
	CORNERS :: 24 * 6 * 6 // As in plumbing.wgsl.
	if p.count == 0 {
		return
	}
	wgpu.RenderPassEncoderSetPipeline(pass, p.pipeline)
	wgpu.RenderPassEncoderSetBindGroup(pass, 1, p.bindings)
	draw(pass, CORNERS, p.count)
}
