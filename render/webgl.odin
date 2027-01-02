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
	rough, _ := m.roughness_map.(model.File)
	texture, facade_surface, facade_lights: web.Value
	if m.look == .Facade {
		facade_surface = art.element(m.roughness_map.(model.Picture).id)
		// The ruined city keeps the room layout after switch_off removes its lights.
		if lights, ok := m.glow_map.(model.Picture); ok {
			facade_lights = art.element(lights.id)
		}
	}
	anisotropy: i32 = 1
	srgb, repeats := true, true
	if picture, ok := m.color_map.(model.Picture); ok {
		texture = art.element(picture.id)
		anisotropy = picture.anisotropy
		srgb, repeats = picture.srgb, picture.repeats
	}
	colors := mesh.colors
	finishes: [][3]f32
	kind, plant := plant_kind(m)
	painted := !plant && (mesh.painted || m.colored_vertices)
	indices := mesh.indices
	defer if painted {
		delete(indices)
		delete(colors)
	}
	defer if finishes != nil {
		delete(finishes)
	}
	if painted {
		// Apply the same paint quantization as the WebGPU vertex buffer.
		vertices := paint_vertices(mesh)
		defer delete(vertices)
		chunks, sorted := paint_clusters(vertices, mesh.indices, body, m.two_sided)
		indices = sorted
		webgl_detail(body, chunks, nil, nil)
		colors = make([][3]f32, len(vertices))
		finishes = make([][3]f32, len(vertices))
		for v, i in vertices {
			colors[i] = linalg.array_cast(v.color_roughness.xyz, f32) / 65535
			finishes[i] = {f32(v.color_roughness.w) / 65535, f32(v.normal_metalness.w) / 32767, v.glow}
		}
	} else if (m.look == .Facade || m.glow_map != nil) && len(mesh.runs) > 0 {
		// The same vertex channel carries room numbers or sign brightness.
		finishes = make([][3]f32, len(mesh.positions))
		at := 0
		for run, i in mesh.runs {
		glow := f32(i % ROOMS) if m.look == .Facade else f32(run.paint.glow)
			for &finish in finishes[at:][:run.vertices] {
				finish = {f32(m.roughness), f32(m.metalness), glow}
			}
			at += run.vertices
		}
	}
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
		webgl_detail(body, chunks, far[:], slice.to_bytes(cells[:]))
	}
	foliage := f64(kind) if plant || m.look == .Crown else -1.0
	tint := m.tint
	if len(colors) > 0 {
		tint = {1, 1, 1}
	}
	web.call(web.global, "uploadWebGL", body == .Train, body == .Ruins,
	         f64(uintptr(raw_data(mesh.positions))), f64(len(mesh.positions)),
	         f64(uintptr(raw_data(mesh.normals))), f64(uintptr(raw_data(colors))),
	         f64(uintptr(raw_data(mesh.uvs))), f64(uintptr(raw_data(indices))), f64(len(indices)),
	         texture, string(file), tint.r, tint.g, tint.b, m.opacity if m.transparent else 1.0, m.decal, m.roughness, m.metalness, m.glow if m.glow > 0 else -f64(m.scan),
	         f64(uintptr(raw_data(finishes))), m.cutoff, m.look == .Floor, m.look == .Edge, m.two_sided,
	         f64(material_wear(m, body)), !m.transparent && m.look != .River_Grass, foliage,
	         string(normal), m.relief, m.look == .Steel, m.look == .Crown && !plant, f64(anisotropy), srgb, repeats, painted, f64(m.slides), m.transparent, facade_surface, facade_lights, f64(m.scan),
	         string(rough), m.depth, m.cells.x, m.cells.y, m.sways)
}

@(private)
WebGL_Detail :: struct {
	body:      Body,
	near, far: []cull.Chunk,
}

@(private)
webgl_details: [dynamic]WebGL_Detail

@(private)
webgl_detail :: proc(body: Body, near, far: []cull.Chunk, cells: []byte) {
	append(&webgl_details, WebGL_Detail{body, near, far})
	// All cube faces share a fixed eye. Static shadows always use the finest triangles.
	capture := cull.View{eye = CAPTURE_EYE, tolerance = 2.0 / CAPTURE_SIZE, floor = min(f32)}
	shadow := cull.View{floor = min(f32)}
	web.call(web.global, "stationDetail", cells, webgl_ranges(capture, near), webgl_ranges(capture, far),
	         webgl_ranges(shadow, near))
}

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

@(private)
webgl_rows: [dynamic]cull.Bounds

// The original cylinder casts the shadow. The color pass uses the same packed
// wall and top vertices and distance thresholds as the WebGPU stud pipeline.
@(private)
webgl_studs :: proc(g: ^model.Geometry, instances: []matrix[4, 4]f32, tint: [3]f32, rough, metal: f32, body: Body) {
	bounds := stud_bounds(instances)
	append(&webgl_rows, bounds)
	vertices := stud_vertices(tint, rough, metal)
	defer delete(vertices)
	first, count := stud_range(bounds, CAPTURE_EYE, 1, CAPTURE_SIZE)
	v := vertices[0]
	color := linalg.array_cast(v.color_roughness, f32) / 65535
	web.call(web.global, "stationStuds", slice.reinterpret([]f32, g.positions), slice.to_bytes(g.indices),
	         slice.reinterpret([]f32, instances), slice.to_bytes(vertices[:]), f64(size_of(Paint_Vertex)),
	         color[:], f64(v.normal_metalness.w) / 32767, body == .Ruins, f64(first), f64(count))
}

@(private)
webgl_flock :: proc(kind: string, vertices: []Drifter_Vertex, indices: []u16, count: int) {
	web.call(web.global, "stationFlock", kind, slice.to_bytes(vertices), slice.to_bytes(indices), f64(count),
	         f64(size_of(Drifter_Vertex)), f64(size_of(Drifter)), f64(offset_of(Drifter, tint)))
}

@(private)
webgl_drifters :: proc(time: f32) {
	fish: [MOST_FISH]Drifter
	leaves: [MOST_LEAVES]Drifter
	web.call(web.global, "stationDrifters", slice.to_bytes(fish_instances(&r.drifters, fish[:], time)),
	         slice.to_bytes(leaf_instances(&r.drifters, leaves[:], time)))
}

webgl_init :: proc(ready: proc(), failed: proc()) {
	r.avatar.webgl = true
	indices := stud_indices()
	defer delete(indices)
	web.call(web.global, "stationStudIndices", slice.to_bytes(indices[:]))
	drifters_init(&r.drifters, webgl = true)
	webgl_drifters(0)
	r.bounces.enabled = true
	r.feet, r.wake = FAR_BELOW, FAR_BELOW
	capture := CAPTURE_EYE
	faces: [len(CUBE_FACES)]matrix[4, 4]f32
	for &face, i in faces {
		face = capture_view(i)
	}
	web.call(web.global, "stationRadiance", slice.to_bytes(dfg[:]), f64(DFG_SIZE), capture[:], f64(REFLECTION_SIZE),
	         f64(REFLECTION_LEVELS), f64(CAPTURE_SIZE), f64(INTEGRATED_LEVEL), f64(MIRROR),
	         slice.reinterpret([]f32, faces[:]), f64(CAPTURE_NEAR), f64(CAPTURE_FAR))
	banks, erosion, scuffs := bank_texels(), art.erosion(), art.scuffs()
	defer delete(banks)
	defer delete(erosion)
	defer delete(scuffs)
	marks := canvas_channel(scuffs, art.SCUFFS_SIZE, art.SCUFFS_SIZE, 0)
	defer delete(marks)
	web.call(web.global, "stationWear", banks, BANK_WIDTH, BANK_LENGTH, erosion, art.EROSION_SIZE, marks, art.SCUFFS_SIZE)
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
		// The first four layers form two terrain arrays. Asphalt is also used on its own.
		@(static, rodata) maps := [?]Asset{
			.Asphalt, .Mud, .Moss, .Rust, .Concrete, .Concrete_Normal, .Worn_Concrete, .Worn_Concrete_Normal,
			.Marks, .Bark, .Bark_Normal, .Bark_Depth, .Ballast, .Ballast_Normal, .Ballast_Depth,
			.Wall_Tiles, .Wall_Tiles_Normal, .Wall_Tiles_Depth, .Paper_Normal, .Asphalt_Normal, .Corrugated_Iron,
		}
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
				index := int(uintptr(data))
				path := asset_names[maps[index]]
				name := path[len("textures/"):len(path) - len(".ktx2")]
				channels := maps[index] in bit_set[Asset]{
					.Concrete_Normal, .Worn_Concrete_Normal, .Bark_Normal, .Bark_Depth, .Ballast_Normal,
					.Ballast_Depth, .Wall_Tiles_Normal, .Wall_Tiles_Depth, .Paper_Normal, .Asphalt_Normal,
				}
				expected := ktx2.Format.BC5_Unorm if channels else ktx2.Format.BC7_sRGB
				if source.format != expected || source.layers != 1 {
					web.warn("Unexpected terrain format", file)
					on_failure()
					return
				}
				for blocks, i in source.levels {
					web.call(web.global, "stationTerrain", name, channels, f64(index), f64(i), f64(len(source.levels)),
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
			for blocks, level in source.levels {
				web.call(web.global, "stationRelief", Asset(uintptr(data)) == .Scans, blocks,
				         f64(ktx2.mip_extent(source.width, level)), f64(ktx2.mip_extent(source.height, level)),
				         f64(source.layers), f64(level), f64(len(source.levels)))
			}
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
	projection := projection_matrix(r.fov, r.target.size.x / r.target.size.y, NEAR, FAR)
	web.call(web.global, "resizeWebGL", f64(fit.size.x), f64(fit.size.y), f64(projection[0, 0]), f64(projection[1, 1]))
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

// Detail depends on the eye and resolution of the pass that draws it.
@(private)
webgl_detail_view :: proc(name: string, eye: [3]f32, level: f32, scale: f64, vertical: f32, future: bool, nose: f32 = 0) {
	height := f32(math.ceil(f64(r.target.size.y) * scale))
	view := cull.View{eye = eye, tolerance = 2 / (vertical * height), floor = level}
	if level != min(f32) {
		view.eye.y = 2 * level - eye.y
	}
	for mesh, i in webgl_details {
		if (mesh.body == .Ruins) != future {
			continue
		}
		local := cull.moved(view, {model.TRAIN_X, 0, nose}) if mesh.body == .Train else view
		web.call(web.global, "stationRanges", f64(i), name, webgl_ranges(local, mesh.near), webgl_ranges(local, mesh.far))
	}
}

webgl_pose :: proc(eye: [3]f64, yaw, pitch, roll, age, time, nose: f64, mirrors: bool) -> [80]f32 {
	position := linalg.array_cast(eye, f32)
	camera := view_matrix(position, f32(yaw), f32(pitch), f32(roll))
	// Use the same inverse and unjittered clip transform as write_post_frame.
	lens := projection_matrix(r.fov, r.target.size.x / r.target.size.y, NEAR, FAR)
	transforms := [5]matrix[4, 4]f32{camera, linalg.inverse(camera), lens * camera, {}, {}}
	vertical := lens[1, 1]
	ranges := make([][2]f32, len(webgl_rows), context.temp_allocator)
	for bounds, i in webgl_rows {
		first, count := stud_range(bounds, position, vertical, r.target.size.y)
		ranges[i] = {f32(first), f32(count)}
	}
	web.call(web.global, "stationStudRanges", slice.reinterpret([]f32, ranges))
	webgl_detail_view("main", position, min(f32), 1, vertical, age >= .5, f32(nose))
	if age >= .5 {
		webgl_drifters(f32(time))
		if mirrors {
			level := HALL_LEVEL if eye.y < 0 else TRACK_LEVEL
			transforms[3] = mirror_view(camera, f32(level))
			webgl_detail_view("mirror", position, f32(level), TRACK_MIRROR, vertical, true)
			if eye.y >= 0 {
				transforms[4] = mirror_view(camera, PUDDLE_LEVEL)
				webgl_detail_view("puddles", position, PUDDLE_LEVEL, PUDDLE_MIRROR, vertical, true)
			}
		}
	}
	a := &r.avatar
	gl := web.get(web.global, "avatarGL")
	frame := avatar_frame(a^, .Future if age >= .5 else .Present, f32(age))
	projection := [1]matrix[4, 4]f32{frame.avatar_projection}
	web.call(gl, "begin", f64(a.pose.opacity), slice.reinterpret([]f32, projection[:]),
	         frame.avatar_key[:], f64(frame.avatar_fill), r.feet[:], r.wake[:], frame.eyes[:], frame.neck[:])
	if a.model == nil {
		return transmute([80]f32)transforms
	}
	numbers := make([]Toon, len(a.model.materials), context.temp_allocator)
	for m, i in a.model.materials {
		numbers[i] = toon_numbers(m)
	}
	web.call(gl, "toons", slice.reinterpret([]f32, numbers))
	if sleeves_seen(a) {
		sleeves_move(a, camera)
	} else if a.pose.opacity > 0 && !a.is_sleeves {
		web.call(gl, "pose", 0.0, slice.reinterpret([]f32, a.pose.joints))
	}
	return transmute([80]f32)transforms
}
