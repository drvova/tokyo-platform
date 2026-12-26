package render

import "core:math"
import "core:math/linalg"
import "vendor:wgpu"

// Shoals over the flooded tracks, and leaves falling through the holes in the roof.
@(private)
Drifters :: struct {
	fish, leaves: Flock,
	swimmers:     [dynamic; MOST_FISH]Fish,
	falls:        [dynamic; MOST_LEAVES]Fall,
}

@(private)
MOST_FISH   :: 128
@(private)
MOST_LEAVES :: 256

@(private)
Flock :: struct {
	pipeline:                     wgpu.RenderPipeline,
	vertices, indices, instances: wgpu.Buffer,
	count:                        u32,
}

@(private)
Drifter_Vertex :: struct {
	position, normal: [3]f32,
	shade:            [3]f32, // Times the tint.
}

@(private)
Drifter :: struct {
	pose: matrix[4, 4]f32,
	tint: [3]f32,
}

// A fish follows a long ellipse between the banks.
@(private)
Fish :: struct {
	center, radius:          [2]f32, // In x and z.
	rate, phase, depth, size: f32,
	tint:                    [3]f32,
}

@(private)
Fall :: struct {
	start:                    [2]f32, // In x and z.
	phase, speed, span, size: f32,
	tint:                     [3]f32,
}

@(private, rodata)
shoals := [?]struct {
	center: [2]f32,
	length: f32,
	count:  int,
} {
	{{5.95, 4.9}, 3.15, 17},
	{{6.16, -6.65}, 3.34, 13},
	{{-5.9, 3.18}, 3.23, 22},
	{{-6.08, 15}, 5, 15},
	{{6.19, 23}, 4.33, 9},
	{{5.96, -32}, 5.2, 16},
	{{-5.96, 34}, 3.69, 16},
}

// Side of the platform, then the ends of the hole along it. Matches `roofGaps` in
// src/roofDecay.ts.
@(private, rodata)
roof_gaps := [?][3]f64 {
	{1, -44, -32}, {1, -25, -15}, {1, -12, 10.8}, {1, 14, 24}, {1, 29, 45},
	{-1, -39, -33}, {-1, -30, -21}, {-1, -8, 6}, {-1, 9, 16}, {-1, 23, 36}, {-1, 42, 50},
}

@(private, rodata)
leaf_tints := [?]u32{0x927733, 0x899022, 0xaa5b17, 0x5e771d, 0xb4903a}

@(private)
drifters_init :: proc(d: ^Drifters) {
	seed := Random(903761)
	for shoal, i in shoals {
		school := f32(i)
		for j in 0 ..< shoal.count {
			fish := Fish{
				center = shoal.center,
				rate   = (.137 + .017 * school) * (-1 if i % 2 == 1 else 1),
				phase  = school * 2 + f32(j) * .037 + f32(random(&seed)) * .56,
				size   = .398,
				tint   = linear_color(0xee7226),
			}
			fish.radius.x = .47 + f32(random(&seed)) * .775
			fish.radius.y = shoal.length * (.72 + f32(random(&seed)) * .49)
			fish.depth = .136 + .316 * f32(random(&seed))
			// Each shoal follows a large bright one.
			if j > 0 {
				fish.size = .129 + .16 * f32(random(&seed))
				fish.tint = linear_color(0x53847a if random(&seed) < .18 else 0x142e2e)
			}
			append(&d.swimmers, fish)
		}
	}
	seed = 7884
	for gap in roof_gaps {
		side, from, to := gap[0], gap[1], gap[2]
		for _ in 0 ..< int(math.ceil((to - from) * 1.37)) {
			fall: Fall
			fall.start.x = f32(side * (2.58 + 1.29 * random(&seed)))
			fall.start.y = f32(from + .5 + (to - from - 1) * random(&seed))
			fall.phase = f32(random(&seed))
			fall.speed = f32(.056 + random(&seed) * .116)
			fall.span = f32(.82 + random(&seed) * 2.67)
			fall.size = f32(.38 + random(&seed) * .57)
			fall.tint = linear_color(leaf_tints[len(d.falls) % len(leaf_tints)])
			append(&d.falls, fall)
		}
	}

	leaf := [?]Drifter_Vertex {
		{position = {0, 0, -.051}},
		{position = {-.015, .003, -.023}},
		{position = {.015, .004, -.023}},
		{position = {-.021, .009, .004}},
		{position = {0, 0, .004}},
		{position = {.021, .008, .004}},
		{position = {-.013, .01, .026}},
		{position = {.012, .008, .026}},
		{position = {0, .018, .042}},
	}
	leaf_indices := [?]u16{0, 1, 4, 0, 4, 2, 1, 3, 4, 2, 4, 5, 3, 6, 4, 4, 7, 5, 6, 8, 4, 4, 8, 7}
	d.leaves = flock_create(leaf[:], leaf_indices[:], "leaf", len(d.falls))
	vertices, indices := fish_shape()
	d.fish = flock_create(vertices[:], indices[:], "fish", len(d.swimmers))
}

// Rings from the snout, at z = .5, back to the tail, and then the fins.
@(private, require_results)
fish_shape :: proc() -> (vertices: [dynamic; 6 * 10 + 5 * 4]Drifter_Vertex, indices: [dynamic; 5 * 10 * 6 + 5 * 6]u16) {
	SIDES :: 10
	rings := [?][2]f32{{.5, .014}, {.44, .071}, {.28, .093}, {.052, .088}, {-.16, .053}, {-.314, .022}}
	for ring, i in rings {
		for side in 0 ..< SIDES {
			angle := f32(side) * math.PI * .2
			append(&vertices, Drifter_Vertex{
				position = {ring[1] * math.cos(angle), 1.13 * ring[1] * math.sin(angle), ring[0]},
				shade    = .76 - .37 * math.sin(angle), // Pale below.
			})
			if i > 0 {
				j := u16(i * SIDES + side)
				k := u16(i * SIDES + (side + 1) % SIDES)
				append(&indices, j, j - SIDES, k, k, j - SIDES, k - SIDES)
			}
		}
	}
	fin :: proc(vertices: ^[dynamic; $V]Drifter_Vertex, indices: ^[dynamic; $I]u16, corners: [4][3]f32) {
		first := u16(len(vertices))
		for corner in corners {
			append(vertices, Drifter_Vertex{position = corner, shade = {.51, .54, .58}})
		}
		append(indices, first, first + 1, first + 2, first, first + 2, first + 3)
	}
	for side in ([2]f32{-1, 1}) {
		fin(&vertices, &indices, {{0, 0, -.29}, {.09 * side, .025 * side, -.54}, {.035 * side, 0, -.48}, {0, 0, -.444}})
		fin(&vertices, &indices, {{.07 * side, 0, .245}, {.169 * side, -.024, .059}, {.134 * side, -.031, .04}, {.05 * side, 0, .106}})
	}
	fin(&vertices, &indices, {{0, .058, .17}, {0, .157, .021}, {0, .077, -.119}, {0, .041, -.161}})
	return
}

// Gives `vertices` smooth normals. `kind` names the entry points in drifters.wgsl.
@(private, require_results)
flock_create :: proc(vertices: []Drifter_Vertex, indices: []u16, $kind: string, count: int) -> (f: Flock) {
	for i := 0; i < len(indices); i += 3 {
		a, b, c := &vertices[indices[i]], &vertices[indices[i + 1]], &vertices[indices[i + 2]]
		area := linalg.cross(b.position - a.position, c.position - a.position)
		a.normal += area
		b.normal += area
		c.normal += area
	}
	for &v in vertices {
		v.normal = linalg.normalize(v.normal)
	}
	shape := [?]wgpu.VertexAttribute {
		{format = .Float32x3, offset = u64(offset_of(Drifter_Vertex, position)), shaderLocation = 0},
		{format = .Float32x3, offset = u64(offset_of(Drifter_Vertex, normal)), shaderLocation = 5},
		{format = .Float32x3, offset = u64(offset_of(Drifter_Vertex, shade)), shaderLocation = 6},
	}
	each := [?]wgpu.VertexAttribute {
		instance_attributes[0], instance_attributes[1], instance_attributes[2], instance_attributes[3],
		{format = .Float32x3, offset = u64(offset_of(Drifter, tint)), shaderLocation = 7},
	}
	f.pipeline = create_pipeline(
		STATION_SHADER + #load("leaves.wgsl", string) + #load("instance.wgsl", string) + #load("drifters.wgsl", string),
		{r.frame_layout},
		{
			{stepMode = .Vertex, arrayStride = size_of(Drifter_Vertex), attributeCount = len(shape), attributes = raw_data(&shape)},
			{stepMode = .Instance, arrayStride = size_of(Drifter), attributeCount = len(each), attributes = raw_data(&each)},
		},
		SCENE_FORMAT,
		true,
		kind + "_surface",
		cull = .None,
		vertex = kind,
	)
	f.vertices = wgpu.DeviceCreateBufferWithData(r.device, &{usage = {.Vertex}}, vertices)
	f.indices = wgpu.DeviceCreateBufferWithData(r.device, &{usage = {.Index}}, indices)
	f.instances = wgpu.DeviceCreateBuffer(r.device, &{usage = {.Vertex, .CopyDst}, size = u64(count * size_of(Drifter))})
	f.count = u32(len(indices))
	return
}

@(private)
fish_draw :: proc(d: ^Drifters, pass: wgpu.RenderPassEncoder, time: f32) {
	fish: [MOST_FISH]Drifter
	for f, i in d.swimmers {
		fish[i] = {fish_pose(f, f32(i), time), f.tint}
	}
	flock_draw(d.fish, pass, fish[:len(d.swimmers)])
}

@(private)
leaves_draw :: proc(d: ^Drifters, pass: wgpu.RenderPassEncoder, time: f32) {
	leaves: [MOST_LEAVES]Drifter
	for f, i in d.falls {
		leaves[i] = {fall_pose(f, time), f.tint}
	}
	flock_draw(d.leaves, pass, leaves[:len(d.falls)])
}

@(private)
flock_draw :: proc(f: Flock, pass: wgpu.RenderPassEncoder, instances: []Drifter) {
	wgpu.QueueWriteBuffer(r.queue, f.instances, 0, raw_data(instances), uint(len(instances) * size_of(Drifter)))
	wgpu.RenderPassEncoderSetPipeline(pass, f.pipeline)
	wgpu.RenderPassEncoderSetVertexBuffer(pass, 0, f.vertices, 0, wgpu.BufferGetSize(f.vertices))
	wgpu.RenderPassEncoderSetVertexBuffer(pass, 1, f.instances, 0, wgpu.BufferGetSize(f.instances))
	wgpu.RenderPassEncoderSetIndexBuffer(pass, f.indices, .Uint16, 0, wgpu.BufferGetSize(f.indices))
	wgpu.RenderPassEncoderDrawIndexed(pass, f.count, u32(len(instances)), 0, 0, 0)
}

@(private, require_results)
fish_pose :: proc(f: Fish, index, time: f32) -> matrix[4, 4]f32 {
	a := f.rate * time + f.phase + .093 * math.sin(time * .81 + f.phase)
	ahead := math.sign(f.rate)
	at := [3]f32 {
		f.center.x + f.radius.x * math.sin(a),
		TRACK_LEVEL - f.depth + .047 * math.cos(.92 * time + index),
		f.center.y + f.radius.y * math.cos(a),
	}
	heading := math.atan2(ahead * f.radius.x * math.cos(a), -ahead * f.radius.y * math.sin(a)) + .048 * math.sin(7 * time + index)
	return linalg.matrix4_translate(at) * linalg.matrix4_rotate(heading, [3]f32{0, 1, 0}) * linalg.matrix4_scale(f.size)
}

@(private, require_results)
fall_pose :: proc(f: Fall, time: f32) -> matrix[4, 4]f32 {
	fallen := math.mod(f.phase + f.speed * time, 1)
	a := fallen * 37 + f.phase * 100
	gust := math.sin(1.48 * time + f.start.y * .21)
	at := [3]f32 {
		f.start.x - math.sign(f.start.x) * f.span * fallen + .35 * math.cos(a * .76) + gust * .34,
		(1 - fallen) * 5.2 - .16 + .11 * math.cos(a * 1.29),
		f.start.y + .5 * math.sin(a * .81) - .76 * fallen,
	}
	return linalg.matrix4_translate(at) *
		linalg.matrix4_rotate(a * 1.22, [3]f32{1, 0, 0}) *
		linalg.matrix4_rotate(.58 * a, [3]f32{0, 1, 0}) *
		linalg.matrix4_rotate(math.sin(a) * 1.37 + gust, [3]f32{0, 0, 1}) *
		linalg.matrix4_scale(f.size)
}
