package render

import "core:math"
import "core:slice"
import "cull"
import "vendor:wgpu"

// Match src/waterline.ts and water.wgsl.
@(private)
TRACK_LEVEL :: -.5
@(private)
PUDDLE_LEVEL :: .008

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
		POST_SHADER + RUIN_SHADER + #load("ripples.wgsl", string) + #load("water.wgsl", string),
		{r.frame_layout, w.layout},
		{},
		SCENE_FORMAT,
		false,
	)
	w.waves = wgpu.TextureCreateView(create_waves())
	// Long gone by the first frame.
	for &step in w.steps {
		step.z = -10
	}
	w.footsteps = wgpu.DeviceCreateBufferWithData(r.device, &{usage = {.Uniform, .CopyDst}}, w.steps[:])
	w.pools[0] = flooded_pools()
}

// Ripple the puddle at `x` and `z` from `time` on.
@(export)
render_footstep :: proc "c" (x, z, time: f32) {
	w := &r.water
	w.steps[w.next] = {x, z, time, 0}
	wgpu.QueueWriteBuffer(r.queue, w.footsteps, 0, &w.steps, size_of(w.steps))
	w.next = (w.next + 1) % FOOTSTEPS
}

// The tracks on both sides, and the stairwell between the platforms. Matches `wetness` in
// water.wgsl.
@(private, require_results)
flooded_pools :: proc() -> []cull.Pool {
	STEP :: 3 // Meters. Short ones fit what is in view better.
	pools := make([dynamic]cull.Pool)
	append(&pools, cull.Pool{{-.96, -19.5}, {.96, -12}})
	for z: f32 = -177; z < 177; z += STEP {
		edge: f32 = 4.25 if z >= -54 && z < 54 else 0 // Of the platform.
		append(&pools, cull.Pool{{-8.35, z}, {-edge, z + STEP}}, cull.Pool{{edge, z}, {8.35, z + STEP}})
	}
	return pools[:]
}

// Repeating waves: their slopes in red and green, and in blue the light that they
// gather on a bed below. Rays bent by the slopes crowd together where it is bright.
@(private, require_results)
create_waves :: proc() -> wgpu.Texture {
	SIZE :: 384
	slopes := make([][2]f32, SIZE * SIZE)
	defer delete(slopes)
	seed := Random(51512)
	for _ in 0 ..< 26 {
		angle := random(&seed) * 6.283
		frequency := 2 + math.pow(random(&seed), 1.55) * 21
		// Whole waves across the sheet, so that it repeats.
		kx := math.floor(math.cos(angle) * frequency + .5)
		kz := math.floor(math.sin(angle) * frequency + .5)
		phase := random(&seed) * 6.283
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
	defer delete(texels)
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
	texture := create_texture(.RGBA8Unorm, {SIZE, SIZE, 1})
	write_texture(texture, 0, slice.to_bytes(texels), SIZE * 4, SIZE, {SIZE, SIZE, 1})
	return texture
}

// A hollow in the paving, an ellipse sheared along the platform.
@(private)
Puddle :: struct {
	x, z, radius, squeeze, lean: f64,
}

// How far each point of the paving is inside a puddle, from 8.5 m by 108 m. Matches
// `waterMargin` in src/waterline.ts, whose shapes the page's plants grow around. Also
// returns where they are.
@(private, require_results)
create_banks :: proc() -> (texture: wgpu.Texture, pools: []cull.Pool) {
	WIDTH, LENGTH :: 384, 4096
	puddles: [dynamic; 128]Puddle
	hollow :: proc(puddles: ^[dynamic; $N]Puddle, x, z, radius, length, lean: f64) {
		append(puddles, Puddle{x, z, radius, radius / length, lean})
	}
	for side in ([2]f64{-1, 1}) {
		for i in -8 ..= 8 {
			if i == 0 || i == 1 {
				continue
			}
			phase := f64(i) * 4.41 + side * 2.5
			z := f64(i) * 6.32 + math.sin(phase) * .87 + (1.14 if side < 0 else 0)
			x := side * (2.13 + .54 * math.sin(phase * 1.62))
			hollow(&puddles, x, z, .75 + .26 * math.cos(phase * 1.41), 1.63 + .48 * math.sin(phase), .2 * math.cos(phase))
			hollow(&puddles, x - .67 * side, z + .82, .34, .83, -.31)
			hollow(&puddles, x + .44 * side, z - 2.41, .34, .44, .17)
		}
	}
	hollow(&puddles, 2.08, 5.24, 1.06, 2.14, -.14)
	hollow(&puddles, 1.29, 6.31, .47, .55, .11)
	hollow(&puddles, 2.53, 9.17, .61, .68, 0)
	hollow(&puddles, 1.78, .1, .72, 1.17, .23)
	hollow(&puddles, 2.64, -.43, .33, .58, .09)
	hollow(&puddles, -2.17, 6.44, 1.02, 1.72, .32)
	hollow(&puddles, -2.76, 8.34, .57, .47, .02)
	hollow(&puddles, -1.45, 3.55, .38, .51, 0)
	hollow(&puddles, -2.53, .15, .91, 1.92, -.25)

	texels := make([]u8, WIDTH * LENGTH)
	defer delete(texels)
	for row in 0 ..< LENGTH {
		z := ((f64(row) + .5) / LENGTH - .5) * 108
		near: [dynamic; 128]Puddle
		for p in puddles {
			// Farther than this, a puddle is less than the shallowest margin.
			if abs(z - p.z) <= (p.radius + .7) / p.squeeze + 1 {
				append(&near, p)
			}
		}
		for &texel, column in texels[row * WIDTH:][:WIDTH] {
			x := ((f64(column) + .5) / WIDTH - .5) * 8.5
			texel = u8(clamp(127.5 + puddle_margin(near[:], x, z) * 205, 0, 255))
		}
	}
	texture = create_texture(.R8Unorm, {WIDTH, LENGTH, 1})
	write_texture(texture, 0, texels, WIDTH, LENGTH, {WIDTH, LENGTH, 1})
	DRY :: 123 // Where `wetness` in water.wgsl starts.
	return texture, cull.pools_of(texels, WIDTH, DRY, {-4.25, -54}, {4.25, 54})
}

@(private, require_results)
puddle_margin :: proc(puddles: []Puddle, x, z: f64) -> f64 {
	sin, cos := math.sin_f64, math.cos_f64
	shore := -.66
	for p in puddles {
		dx := x - p.x - (z - p.z) * p.lean
		dz := (z - p.z) * p.squeeze
		shore = max(shore, p.radius - math.sqrt(dx * dx + dz * dz))
	}
	if abs(shore) < .56 {
		shore += .123 * sin(z * 4.34 + x * 3.2) + .081 * cos(x * 11.53 - z * 6.48) +
			.046 * sin(z * 13.7 + sin(x * 17.9) * 2.6) + .033 * cos(x * 29.4 + z * 24.6)
	}
	// Not over the curb, the ends of the platform or the stairs.
	return min(shore, 3.98 - abs(x), 53.57 - abs(z), max(abs(x) - 1.19, z + 11.81, -19.93 - z))
}
