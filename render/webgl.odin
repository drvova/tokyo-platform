package render

import "../art"
import "../model"
import "../web"
import "screen"
import "ktx2"
import "cull"
import "core:math"
import "core:math/linalg"
import "core:slice"

// WebGL copies the buffers synchronously before the builder releases the mesh.
@(private)
webgl_mesh :: proc(mesh: model.Mesh, body: Body) {
	if len(mesh.indices) == 0 {
		return
	}
	m := mesh.material
	file, _ := m.color_map.(model.File)
	normal, _ := m.normal_map.(model.File)
	texture: web.Value
	anisotropy: i32 = 1
	srgb, repeats := true, true
	if picture, ok := m.color_map.(model.Picture); ok {
		texture = art.element(picture.id)
		anisotropy = picture.anisotropy
		srgb, repeats = picture.srgb, picture.repeats
	}
	colors := mesh.colors
	finishes: [][3]f32
	defer if mesh.painted {
		delete(colors)
		delete(finishes)
	}
	if mesh.painted {
		colors = make([][3]f32, len(mesh.positions))
		finishes = make([][3]f32, len(mesh.positions))
		at := 0
		for run in mesh.runs {
			c := model.linear(run.paint.color)
			for &color, i in colors[at:][:run.vertices] {
				finishes[at + i] = {f32(run.paint.roughness), f32(run.paint.metalness), f32(run.paint.glow) if run.paint.glow > 0 else -f32(run.scan)}
				color = {f32(c.r), f32(c.g), f32(c.b)}
			}
			at += run.vertices
		}
	}
	kind, plant := plant_kind(m)
	if plant {
		color, mapped := m.color_map.(model.Picture)
		rgba := art.read(color.id) if mapped else nil
		defer delete(rgba)
		vertices := plant_vertices(mesh)
		defer delete(vertices)
		// chop reorders the shared index slice before upload.
		chunks := cull.chop(vertices, mesh.indices, .3, can_turn_away = false)
		cells, far := plants_fill(vertices, mesh.indices, chunks, rgba, color.size, f32(m.cutoff) if mapped else -1)
		defer delete(cells)
		append(&webgl_plants, WebGL_Plants{chunks, far[:]})
		web.call(web.global, "stationLeaves", slice.to_bytes(cells[:]))
	}
	foliage := f64(kind) if plant || m.look == .Crown else -1.0
	tint := m.tint
	if len(colors) > 0 {
		tint = {1, 1, 1}
	}
	web.call(web.global, "uploadWebGL", body == .Train, body == .Ruins,
	         f64(uintptr(raw_data(mesh.positions))), f64(len(mesh.positions)),
	         f64(uintptr(raw_data(mesh.normals))), f64(uintptr(raw_data(colors))),
	         f64(uintptr(raw_data(mesh.uvs))), f64(uintptr(raw_data(mesh.indices))), f64(len(mesh.indices)),
	         texture, string(file), tint.r, tint.g, tint.b, m.opacity if m.transparent else 1.0, m.decal, m.roughness, m.metalness, m.glow if m.glow > 0 else -f64(m.scan),
	         f64(uintptr(raw_data(finishes))), m.cutoff, m.look == .Floor, m.look == .Edge, m.two_sided,
	         f64(material_wear(m, body)), !m.transparent && m.look != .River_Grass, foliage,
	         string(normal), m.relief, m.look == .Steel, m.look == .Crown && !plant, f64(anisotropy), srgb, repeats)
}

@(private)
WebGL_Plants :: struct {
	near, far: []cull.Chunk,
}

@(private)
webgl_plants: [dynamic]WebGL_Plants

// Each pair addresses either triangle indices or distant leaf instances.
@(private)
webgl_ranges :: proc(view: cull.View, chunks: []cull.Chunk) -> []f32 {
	runs := make([dynamic]f32, 0, len(chunks) * 2, context.temp_allocator)
	at := 0
	for {
		first, count := cull.next_run(view, chunks, &at) or_break
		append(&runs, f32(first), f32(count))
	}
	return runs[:]
}

webgl_init :: proc(ready: proc(), failed: proc()) {
	r.avatar.webgl = true
	r.bounces.enabled = true
	r.feet, r.wake = FAR_BELOW, FAR_BELOW
	capture := CAPTURE_EYE
	web.call(web.global, "stationRadiance", slice.to_bytes(dfg[:]), f64(DFG_SIZE), capture[:], f64(REFLECTION_SIZE),
	         f64(REFLECTION_LEVELS), f64(CAPTURE_SIZE), f64(INTEGRATED_LEVEL), f64(MIRROR))
	banks, erosion, scuffs := bank_texels(), art.erosion(), art.scuffs()
	defer delete(banks)
	defer delete(erosion)
	defer delete(scuffs)
	web.call(web.global, "stationWear", banks, BANK_WIDTH, BANK_LENGTH, erosion, art.EROSION_SIZE, scuffs, art.SCUFFS_SIZE)
	art.forget()
	eddies := eddy_texels()
	defer delete(eddies)
	web.call(web.global, "stationEddies", eddies, EDDY_SIZE)
	waves := wave_texels()
	defer delete(waves)
	clear_footsteps(&r.water)
	web.call(web.global, "stationWater", slice.to_bytes(waves), WAVE_SIZE, f64(TRACK_LEVEL), f64(HALL_LEVEL),
	         f64(TRACK_MIRROR), f64(PUDDLE_MIRROR), slice.reinterpret([]f32, r.water.steps[:]))
	gl := web.get(web.global, "avatarGL")
	web.call(gl, "flyMesh", #load("fly.bin", []byte))
	web.call(gl, "flyMesh", #load("zipper.bin", []byte))
	@(static) pending: int
	@(static) on_ready, on_failure: proc()
	pending, on_ready, on_failure = 2 * len(Era) + 2, ready, failed
	web.call(web.global, "stationProjection", slice.reinterpret([]f32, jitters[:]), f64(NEAR), f64(FAR))
	if web.ask_bool(web.global, "stationBPTC") {
		// Each pair shares an array texture and its native mip chain.
		maps := [?]Asset{.Asphalt, .Mud, .Moss, .Rust}
		pending += len(maps)
		for asset, layer in maps {
			web.load(asset_names[asset], rawptr(uintptr(layer)), proc(data: rawptr, file: web.Value) {
				bytes := web.bytes(file)
				defer delete(bytes)
				source, err := ktx2.read(bytes)
				if err != .None {
					web.warn("Invalid terrain map", file)
					on_failure()
					return
				}
				defer ktx2.destroy(source)
				if source.format != .BC7_sRGB || source.layers != 1 {
					on_failure()
					return
				}
				for blocks, i in source.levels {
					web.call(web.global, "stationTerrain", f64(uintptr(data)), f64(i), f64(len(source.levels)),
					         f64(ktx2.mip_extent(source.width, i)), f64(ktx2.mip_extent(source.height, i)), blocks)
				}
				pending -= 1
				if pending == 0 {
					on_ready()
				}
			}, proc(_: rawptr, error: web.Value) {
				web.warn("Cannot load terrain map", error)
				on_failure()
			})
		}
	}
	for asset in ([?]Asset{.Scans, .Tiles}) {
		web.load(asset_names[asset], rawptr(uintptr(asset)), proc(data: rawptr, file: web.Value) {
			bytes := web.bytes(file)
			defer delete(bytes)
			source, err := ktx2.read(bytes)
			if err != .None || source.format != .BC5_Unorm {
				web.warn("Invalid relief map", file)
				on_failure()
				return
			}
			defer ktx2.destroy(source)
			web.call(web.global, "stationRelief", Asset(uintptr(data)) == .Scans, source.levels[0],
			         f64(source.width), f64(source.height), f64(source.layers))
			pending -= 1
			if pending == 0 {
				on_ready()
			}
		}, proc(_: rawptr, error: web.Value) {
			web.warn("Cannot load relief map", error)
			on_failure()
		})
	}
	for daylight, era in daylights {
		name := asset_names[daylight.panorama]
		if !web.ask_bool(web.global, "stationBPTC") {
			name = "textures/sunrise.rgbe" if era == .Present else "textures/summer.rgbe"
		}
		web.load(name, rawptr(uintptr(era)), proc(data: rawptr, file: web.Value) {
			if web.ask_bool(web.global, "stationBPTC") {
				bytes := web.bytes(file)
				defer delete(bytes)
				source, err := ktx2.read(bytes)
				if err != .None {
					web.warn("Invalid sky texture", file)
					on_failure()
					return
				}
				defer ktx2.destroy(source)
				if source.format != .BC6H_Float || source.layers != 1 {
					on_failure()
					return
				}
				web.call(web.global, "stationSky", f64(uintptr(data)), source.levels[0],
				         f64(source.width), f64(source.height))
			} else if web.get_number(file, "byteLength") == 512 * 256 * 4 {
				web.call(web.global, "stationSky", f64(uintptr(data)), file)
			} else {
				on_failure()
				return
			}
			pending -= 1
			if pending == 0 {
				on_ready()
			}
		}, proc(_: rawptr, error: web.Value) {
			web.warn("Cannot load sky", error)
			on_failure()
		})
		web.load(asset_names[daylight.probes], rawptr(uintptr(era)), proc(data: rawptr, file: web.Value) {
			era := Era(uintptr(data))
			d := daylights[era]
			sun := linalg.normalize(d.direction)
			projection := [1]matrix[4, 4]f32{sun_projection_matrix(era)}
			night := NIGHT_FOG_COLOR
			if int(web.get_number(file, "byteLength")) != int(PROBES.width * PROBES.height * PROBES.depthOrArrayLayers * 8) {
				on_failure()
				return
			}
			web.call(web.global, "stationLight", f64(era), file, slice.reinterpret([]f32, projection[:]),
			         sun[:], d.power[:], d.fog_color[:], f64(d.fog_density), d.fog_glow[:], f64(1 / d.fog_height),
			         night[:], NIGHT_FOG_DENSITY)
			pending -= 1
			if pending == 0 {
				on_ready()
			}
		}, proc(_: rawptr, error: web.Value) {
			web.warn("Cannot load station lighting", error)
			on_failure()
		})
	}
}

webgl_fit :: proc(fit: screen.Fit) {
	r.target.size = linalg.array_cast(fit.size, f32)
	r.fov = f32(fit.fov * math.PI / 180)
}

@(private)
webgl_avatar :: proc(a: ^Avatar, images: web.Value) {
	gl := web.get(web.global, "avatarGL")
	m := a.model
	web.call(gl, "reset", images)
	if a.is_sample {
		fit_shorts(&r.plumbing.fly, m)
	}
	a.surfaces = make([]Avatar_Surface, len(m.shapes))
	for shape, i in m.shapes {
		a.surfaces[i].weights = make([]f64, len(shape.morphs))
		web.call(gl, "shape", slice.reinterpret([]byte, shape.vertices), slice.reinterpret([]byte, shape.skinning))
	}
	for material in m.materials {
		maps: [len(material.maps)]f32
		for image, slot in material.maps {
			maps[int(slot)] = f32(image)
		}
		if material.is_unlit {
			maps[2] = maps[0]
		}
		web.call(gl, "material", maps[:], f64(material.wrap), f64(material.outline), material.is_two_sided,
		         material.veil != .Sheer || material.cutoff > 0)
	}
	for part in m.parts {
		web.call(gl, "part", f64(part.shape), f64(part.material),
		         slice.reinterpret([]byte, part.indices),
		         slice.reinterpret([]byte, arm_triangles(m, part, .Left)),
		         slice.reinterpret([]byte, arm_triangles(m, part, .Right)))
	}
}

webgl_pose :: proc(eye: [3]f64, yaw, pitch, roll, age: f64) {
	if age >= .5 {
		view := cull.View{eye = linalg.array_cast(eye, f32), tolerance = 2 * math.tan(r.fov / 2) / r.target.size.y, floor = min(f32)}
		for plants, i in webgl_plants {
			web.call(web.global, "stationRanges", f64(i), webgl_ranges(view, plants.near), webgl_ranges(view, plants.far))
		}
	}
	a := &r.avatar
	gl := web.get(web.global, "avatarGL")
	frame := avatar_frame(a^, .Future if age >= .5 else .Present, f32(age))
	projection := [1]matrix[4, 4]f32{frame.avatar_projection}
	web.call(gl, "begin", f64(a.pose.opacity), slice.reinterpret([]f32, projection[:]),
	         frame.avatar_key[:], f64(frame.avatar_fill), r.feet[:], r.wake[:], frame.eyes[:], frame.neck[:])
	if a.model == nil {
		return
	}
	numbers := make([]Toon, len(a.model.materials), context.temp_allocator)
	for m, i in a.model.materials {
		numbers[i] = toon_numbers(m)
	}
	web.call(gl, "toons", slice.reinterpret([]f32, numbers))
	if sleeves_seen(a) {
		sleeves_move(a, view_matrix(linalg.array_cast(eye, f32), f32(yaw), f32(pitch), f32(roll)))
	} else if a.pose.opacity > 0 && !a.is_sleeves {
		web.call(gl, "pose", 0.0, slice.reinterpret([]f32, a.pose.joints))
	}
}
