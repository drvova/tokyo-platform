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
	defer if mesh.painted {
		delete(colors)
	}
	if mesh.painted {
		colors = make([][3]f32, len(mesh.positions))
		at := 0
		for run in mesh.runs {
			c := model.linear(run.paint.color)
			for &color in colors[at:][:run.vertices] {
				color = {f32(c.r), f32(c.g), f32(c.b)}
			}
			at += run.vertices
		}
	}
	tint := m.tint
	if len(colors) > 0 {
		tint = {1, 1, 1}
	}
	web.call(web.global, "uploadWebGL", body == .Train, body == .Ruins,
	         f64(uintptr(raw_data(mesh.positions))), f64(len(mesh.positions)),
	         f64(uintptr(raw_data(mesh.normals))), f64(uintptr(raw_data(colors))),
	         f64(uintptr(raw_data(mesh.uvs))), f64(uintptr(raw_data(mesh.indices))), f64(len(mesh.indices)),
	         texture, string(file), tint.r, tint.g, tint.b, m.opacity if m.transparent else 1.0, m.decal)
}

webgl_init :: proc() {
	r.avatar.webgl = true
	gl := web.get(web.global, "avatarGL")
	web.call(gl, "flyMesh", #load("fly.bin", []byte))
	web.call(gl, "flyMesh", #load("zipper.bin", []byte))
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

webgl_pose :: proc(eye: [3]f64, yaw, pitch, roll: f64) {
	a := &r.avatar
	gl := web.get(web.global, "avatarGL")
	web.call(gl, "begin", f64(a.pose.opacity))
	if a.model == nil {
		return
	}
	if sleeves_seen(a) {
		sleeves_move(a, view_matrix(linalg.array_cast(eye, f32), f32(yaw), f32(pitch), f32(roll)))
	} else if a.pose.opacity > 0 && !a.is_sleeves {
		web.call(gl, "pose", 0.0, slice.reinterpret([]f32, a.pose.joints))
	}
}
