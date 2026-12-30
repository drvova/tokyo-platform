package render

import "../art"
import "../model"
import "../web"
import "screen"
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
	texture: web.Value
	if picture, ok := m.color_map.(model.Picture); ok {
		texture = art.element(picture.id)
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
				finishes[at + i] = {f32(run.paint.roughness), f32(run.paint.metalness), f32(run.paint.glow)}
				color = {f32(c.r), f32(c.g), f32(c.b)}
			}
			at += run.vertices
		}
	}
	kind, plant := plant_kind(m)
	foliage := f64(kind) if plant || m.look == .Crown else -1.0
	tint := m.tint
	if len(colors) > 0 {
		tint = {1, 1, 1}
	}
	web.call(web.global, "uploadWebGL", body == .Train, body == .Ruins,
	         f64(uintptr(raw_data(mesh.positions))), f64(len(mesh.positions)),
	         f64(uintptr(raw_data(mesh.normals))), f64(uintptr(raw_data(colors))),
	         f64(uintptr(raw_data(mesh.uvs))), f64(uintptr(raw_data(mesh.indices))), f64(len(mesh.indices)),
	         texture, string(file), tint.r, tint.g, tint.b, m.opacity if m.transparent else 1.0, m.decal, m.roughness, m.metalness, m.glow,
	         f64(uintptr(raw_data(finishes))), m.cutoff, m.look == .Floor, m.look == .Edge, m.two_sided,
	         f64(material_wear(m, body)), !m.transparent && m.look != .River_Grass, foliage)
}

webgl_init :: proc(ready: proc(), failed: proc()) {
	r.avatar.webgl = true
	banks, erosion, scuffs := bank_texels(), art.erosion(), art.scuffs()
	defer delete(banks)
	defer delete(erosion)
	defer delete(scuffs)
	web.call(web.global, "stationWear", banks, BANK_WIDTH, BANK_LENGTH, erosion, art.EROSION_SIZE, scuffs, art.SCUFFS_SIZE)
	art.forget()
	waves := wave_texels()
	defer delete(waves)
	web.call(web.global, "stationWater", slice.to_bytes(waves), WAVE_SIZE, f64(TRACK_LEVEL), f64(HALL_LEVEL))
	gl := web.get(web.global, "avatarGL")
	web.call(gl, "flyMesh", #load("fly.bin", []byte))
	web.call(gl, "flyMesh", #load("zipper.bin", []byte))
	@(static) pending: int
	@(static) on_ready, on_failure: proc()
	pending, on_ready, on_failure = 2 * len(Era), ready, failed
	for daylight, era in daylights {
		name := "textures/sunrise.rgbe" if era == .Present else "textures/summer.rgbe"
		web.load(name, rawptr(uintptr(era)), proc(data: rawptr, file: web.Value) {
			if web.get_number(file, "byteLength") != 512 * 256 * 4 {
				on_failure()
				return
			}
			web.call(web.global, "stationSky", f64(uintptr(data)), file)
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
	for part in m.parts {
		material := m.materials[part.material]
		c := material.rest.tints[.Color]
		web.call(gl, "part", f64(part.shape), f64(material.maps[.Color]), c.x, c.y, c.z,
		         material.rest.opacity if material.veil != .None else 1.0,
		         slice.reinterpret([]byte, part.indices),
		         slice.reinterpret([]byte, arm_triangles(m, part, .Left)),
		         slice.reinterpret([]byte, arm_triangles(m, part, .Right)))
	}
}

webgl_pose :: proc(eye: [3]f64, yaw, pitch, roll, age: f64) {
	a := &r.avatar
	gl := web.get(web.global, "avatarGL")
	frame := avatar_frame(a^, .Future if age >= .5 else .Present, f32(age))
	projection := [1]matrix[4, 4]f32{frame.avatar_projection}
	web.call(gl, "begin", f64(a.pose.opacity), slice.reinterpret([]f32, projection[:]))
	if a.model == nil {
		return
	}
	if sleeves_seen(a) {
		sleeves_move(a, view_matrix(linalg.array_cast(eye, f32), f32(yaw), f32(pitch), f32(roll)))
	} else if a.pose.opacity > 0 && !a.is_sleeves {
		web.call(gl, "pose", 0.0, slice.reinterpret([]f32, a.pose.joints))
	}
}
