package render

import "../model"
import "../web"
import "core:math"
import "core:slice"
import "cull"
import "vendor:wgpu"

// Match water.wgsl.
@(private)
TRACK_LEVEL :: model.TRACK_WATER
@(private)
PUDDLE_LEVEL :: .008
@(private)
HALL_LEVEL :: model.HALL_WATER

@(private)
FOOTSTEPS :: 6

@(private)
Water :: struct {
	layout:    wgpu.BindGroupLayout,
	pipeline:  wgpu.RenderPipeline,
	waves:     wgpu.TextureView,
	footsteps: wgpu.Buffer,
	steps:     [FOOTSTEPS][4]f32, // What `footsteps` holds.
	next:      int, // The footstep to overwrite.
	pools:     [2][]cull.Pool, // The tracks' and the paving's.
	hall:      [1]cull.Pool, // The concourse's.
}

@(private)
water_init :: proc(w: ^Water) {
	w.layout = bind_group_layout({
		uniform_entry(0),
		depth_texture_entry(1),
		texture_entry(2, ._2D),
		texture_entry(3, ._2D),
		texture_entry(4, ._2D),
		uniform_entry(5),
		texture_entry(6, ._2DArray),
	})
	w.pipeline = create_pipeline(
		POST_SHADER + RUIN_SHADER + #load("generated/watertrace.wgsl", string) +
		#load("ripples.wgsl", string) + #load("water.wgsl", string),
		{r.frame_layout, w.layout},
		{},
		SCENE_FORMAT,
		false,
	)
	w.waves = wgpu.TextureCreateView(create_waves())
	clear_footsteps(w)
	w.footsteps = wgpu.DeviceCreateBufferWithData(r.device, &{usage = {.Uniform, .CopyDst}}, w.steps[:])
	w.pools[0] = flooded_pools()
	w.hall = {{{-5.7, -38.5}, {3.8, -16}}}
}

@(private)
clear_footsteps :: proc(w: ^Water) {
	// Long gone by the first frame.
	for &step in w.steps {
		step.z = -10
	}
}

// Set a foot on the paving of 2126 at `time`, which ripples a puddle there from then on, or
// the water in the concourse. Returns how wet it gets, up to one.
footstep :: proc(x, y, z, time: f32, webgl: bool) -> f32 {
	wet: f32
	if y < 0 {
		wet = 1 if y < HALL_LEVEL else 0
	} else {
		wet = f32(math.smoothstep(0., .21, model.puddle_margin(f64(x), f64(z))))
	}
	if wet == 0 {
		return 0
	}
	w := &r.water
	w.steps[w.next] = {x, z, time, 0}
	if webgl {
		web.call(web.global, "stationSteps", slice.reinterpret([]f32, w.steps[:]))
	} else {
		wgpu.QueueWriteBuffer(r.queue, w.footsteps, 0, &w.steps, size_of(w.steps))
	}
	w.next = (w.next + 1) % FOOTSTEPS
	return wet
}

// The tracks on both sides. Matches `wetness` in
// water.wgsl.
@(private, require_results)
flooded_pools :: proc() -> []cull.Pool {
	STEP :: 3 // Meters. Short ones fit what is in view better.
	pools := make([dynamic]cull.Pool)
	for z: f32 = -177; z < 177; z += STEP {
		edge: f32 = 4.25 if z >= -54 && z < 54 else 0 // Of the platform.
		append(&pools, cull.Pool{{-8.35, z}, {-edge, z + STEP}}, cull.Pool{{edge, z}, {8.35, z + STEP}})
	}
	return pools[:]
}

@(private)
WAVE_SIZE :: 384

// Repeating waves: their slopes in red and green, and in blue the light that they
// gather on a bed below. Rays bent by the slopes crowd together where it is bright.
@(private, require_results)
wave_texels :: proc() -> [][4]u8 {
	SIZE :: WAVE_SIZE
	slopes := make([][2]f32, SIZE * SIZE)
	defer delete(slopes)
	seed := model.Random(51512)
	for _ in 0 ..< 26 {
		angle := model.random(&seed) * 6.283
		frequency := 2 + math.pow(model.random(&seed), 1.55) * 21
		// Whole waves across the sheet, so that it repeats.
		kx := math.floor(math.cos(angle) * frequency + .5)
		kz := math.floor(math.sin(angle) * frequency + .5)
		phase := model.random(&seed) * 6.283
		weight := .33 / (1 + frequency * .025)
		for &slope, i in slopes {
			x, z := f64(i % SIZE), f64(i / SIZE)
			w := weight * math.sin((kx * x + kz * z) * 2 * math.PI / SIZE + phase)
			slope += {f32(w * kx / frequency), f32(w * kz / frequency)}
		}
	}

	at :: proc(x, z: int) -> int {
		return (x + SIZE) % SIZE + (z + SIZE) % SIZE * SIZE
	}
	light := make([]f32, SIZE * SIZE)
	defer delete(light)
	for slope, i in slopes {
		u := f64(i % SIZE) - f64(slope.x) * 6.4
		v := f64(i / SIZE) - f64(slope.y) * 6.4
		x, z := int(math.floor(u)), int(math.floor(v))
		s, t := u - f64(x), v - f64(z)
		light[at(x, z)] += f32((1 - s) * (1 - t))
		light[at(x + 1, z)] += f32(s * (1 - t))
		light[at(x, z + 1)] += f32((1 - s) * t)
		light[at(x + 1, z + 1)] += f32(s * t)
	}

	texels := make([][4]u8, SIZE * SIZE)
	for &texel, i in texels {
		x, z := i % SIZE, i / SIZE
		gathered := light[i] * 4 + light[at(x - 1, z)] + light[at(x + 1, z)] + light[at(x, z + 1)] + light[at(x, z - 1)]
		texel = {
			u8(clamp(128 + slopes[i].x * 66, 0, 255)),
			u8(clamp(128 + slopes[i].y * 66, 0, 255)),
			u8(min(255, gathered * 5.6)),
			255,
		}
	}
	return texels
}

@(private, require_results)
create_waves :: proc() -> wgpu.Texture {
	SIZE :: WAVE_SIZE
	texels := wave_texels()
	defer delete(texels)
	texture := create_texture(.RGBA8Unorm, {SIZE, SIZE, 1})
	write_texture(texture, 0, slice.to_bytes(texels), SIZE * 4, SIZE, {SIZE, SIZE, 1})
	return texture
}

@(private)
BANK_WIDTH, BANK_LENGTH :: 384, 4096

// Signed distance to the puddle edge across 8.5 by 108 meters of paving.
@(private, require_results)
bank_texels :: proc() -> []u8 {
	WIDTH, LENGTH :: BANK_WIDTH, BANK_LENGTH
	texels := make([]u8, WIDTH * LENGTH)
	for row in 0 ..< LENGTH {
		z := ((f64(row) + .5) / LENGTH - .5) * 108
		near: [dynamic; len(model.hollows)]model.Hollow
		for hollow in model.hollows {
			if model.reaches(hollow, z) {
				append(&near, hollow)
			}
		}
		for &texel, column in texels[row * WIDTH:][:WIDTH] {
			x := ((f64(column) + .5) / WIDTH - .5) * 8.5
			texel = u8(clamp(127.5 + model.puddle_margin(x, z, near[:]) * 205, 0, 255))
		}
	}
	return texels
}

@(private, require_results)
create_banks :: proc() -> (texture: wgpu.Texture, pools: []cull.Pool) {
	WIDTH, LENGTH :: BANK_WIDTH, BANK_LENGTH
	texels := bank_texels()
	defer delete(texels)
	texture = create_texture(.R8Unorm, {WIDTH, LENGTH, 1})
	write_texture(texture, 0, texels, WIDTH, LENGTH, {WIDTH, LENGTH, 1})
	DRY :: 123 // Where `wetness` in water.wgsl starts.
	return texture, cull.pools_of(texels, WIDTH, DRY, {-4.25, -54}, {4.25, 54})
}
