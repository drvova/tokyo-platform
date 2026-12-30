package render

import "core:math"
import "core:slice"
import "../web"
import "vendor:wgpu"
import "vrm"

@(private)
FLY_POSE :: #load("fly_pose.wgsl", string)

@(private)
Shorts_Vertex :: struct {
	position: [3]f32,
	side:     f32,
	normal:   [3]f32,
	uv:       [2]f32,
}

@(private)
shorts_init :: proc(f: ^Fly, layout: wgpu.BindGroupLayout) {
	attributes := [?]wgpu.VertexAttribute{
		{format = .Float32x4, shaderLocation = 0},
		{format = .Float32x3, shaderLocation = 1, offset = 16},
		{format = .Float32x2, shaderLocation = 2, offset = 28},
	}
	buffers := [?]wgpu.VertexBufferLayout{{
		stepMode       = .Vertex,
		arrayStride    = size_of(Shorts_Vertex),
		attributeCount = len(attributes),
		attributes     = raw_data(&attributes),
	}}
	a := &r.avatar
	f.shorts_pipeline = create_pipeline(
		AVATAR_SHADER + FLY_POSE + #load("shorts.wgsl", string),
		{a.frame_layout, a.joint_layout, a.toon_layout, layout},
		buffers[:], SCENE_FORMAT, true, "surface", vertex = "shorts", cull = .None,
	)
}

// AvatarSample_L packs all clothing into one primitive. These are the belt,
// pouch, thigh strap, shorts and leg panels in its Body mesh. Only the stock
// full-body file has this topology. Leave other avatars on the Baku garment.
@(private)
fit_shorts :: proc(f: ^Fly, m: ^vrm.Model) {
	CLOTH :: 5
	for part in m.parts {
		if part.material != CLOTH {
			continue
		}
		shape := m.shapes[part.shape]
		output := make([dynamic]Shorts_Vertex, context.temp_allocator)
		for i := 0; i < len(part.indices); i += 3 {
			// Each triangle belongs to a single connected garment component.
			first := part.indices[i]
			harness := first >= 9854 && first <= 10138
			trousers := first >= 10145 && first <= 11598
			if !harness && !trousers {
				continue
			}
			triangle: [3]Shorts_Vertex
			for &v, j in triangle {
				index := part.indices[i + j]
				vertex := shape.vertices[index]
				v = {vertex.position, 0, vertex.normal, shape.skinning[index].uv}
			}
			// Duplicate centreline vertices and cut the crossing belt faces,
			// interpolating their original normals and texture coordinates.
			for side in ([?]f32{-1, 1}) {
				poly: [dynamic; 4]Shorts_Vertex
				a := triangle[2]
				for b in triangle {
					if a.position.x * b.position.x < 0 {
						t := a.position.x / (a.position.x - b.position.x)
						append(&poly, Shorts_Vertex{
							math.lerp(a.position, b.position, t), side,
							math.lerp(a.normal, b.normal, t), math.lerp(a.uv, b.uv, t),
						})
					}
					if b.position.x * side >= 0 {
						v := b
						v.side = side
						append(&poly, v)
					}
					a = b
				}
				for j in 2 ..< len(poly) {
					append(&output, poly[0], poly[j - 1], poly[j])
				}
			}
		}
		if len(output) > 0 {
			if r.avatar.webgl {
				web.call(web.get(web.global, "avatarGL"), "garment", slice.reinterpret([]byte, output[:]), f64(m.materials[part.material].maps[.Color]))
			} else {
				f.shorts = copy_buffer({.Vertex}, output[:])
			}
			f.material = part.material
		}
		return
	}
}
