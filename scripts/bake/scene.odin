// The triangles of the station for scripts/bake.ts, without sub-centimetre fittings,
// foliage cutouts and glass.
package bake

import "../../model"
import "base:runtime"
import "core:math/linalg"

foreign import page "page"

@(default_calling_convention = "contextless", private)
foreign page {
	// What `model.Page` needs.
	paint :: proc(name: string, seed: ^model.Random, size: ^[2]i32) -> model.Picture_Id ---
	new_sheet :: proc(width, height: i32) -> model.Picture_Id ---
	place :: proc(sheet, picture: model.Picture_Id, x, y, margin: i32) ---
	// The mean color of a canvas, or of the source of a texture.
	average_picture :: proc(picture: model.Picture_Id, rgb: ^[3]u8) ---
	average_file :: proc(name: string, rgb: ^[3]u8) ---
}

// Matches `triangles` in scripts/bake.ts.
@(private)
Triangles :: struct {
	corners:  [dynamic][3][3]f32,
	finishes: [dynamic][3][4]f32, // What each corner reflects in linear light, and how much it glows.
}

@(private)
triangles: Triangles

main :: proc() {}

// Build the station of 2026 or 2126, without what grows under water.
@(export)
bake_scene :: proc "c" (is_future: b32) -> ^Triangles {
	context = runtime.default_context()
	model.page = {paint, new_sheet, place}
	scene := model.Scene{root = model.new_node()}
	for step in model.station {
		step(&scene)
	}
	if is_future {
		for step in model.ruins {
			step(&scene)
		}
	}
	batches, _ := model.gather(scene.root)
	for batch in batches {
		mesh := model.combine(batch)
		defer model.delete_mesh(mesh)
		m := mesh.material
		if !m.transparent && m.cutoff == 0 && m.look != .Pond && m.look != .River_Grass {
			add_mesh(mesh, bool(is_future))
		}
	}
	return &triangles
}

@(private)
add_mesh :: proc(mesh: model.Mesh, is_future: bool) {
	m := mesh.material
	tint := [3]f64{1, 1, 1}
	if !mesh.painted {
		tint = m.tint * (1 - .52 * m.metalness)
	}
	rgb: [3]u8
	switch texture in m.color_map {
	case model.File:
		average_file(string(texture), &rgb)
		tint *= light(rgb)
	case model.Picture:
		average_picture(texture.id, &rgb)
		tint *= light(rgb)
	}
	// Area-average loss of reflectance to oxidation, spalling and ground cover.
	if is_future && !m.organic {
		tint *= {.71, .74, .62}
	}
	// The probes were tuned with paint and signs that all glow alike.
	glow := 0.0
	if m.glow_map != nil {
		glow = 1 if len(mesh.runs) > 0 else m.glow
	}

	// The paint or sign of each vertex.
	runs := make([]int, len(mesh.positions))
	defer delete(runs)
	at := 0
	for run, i in mesh.runs {
		for &index in runs[at:][:run.vertices] {
			index = i
		}
		at += run.vertices
	}
	for i := 0; i < len(mesh.indices); i += 3 {
		first := mesh.indices[i]
		albedo := tint
		if mesh.painted {
			paint := mesh.runs[runs[first]].paint
			albedo *= model.linear(paint.color) * (1 - .052 * paint.metalness)
			glow = 1 if paint.glow > 0 else 0
		} else if m.colored_vertices {
			color := mesh.colors[first]
			albedo *= {f64(color.r), f64(color.g), f64(color.b)}
		}
		corners: [3][3]f32
		for &corner, j in corners {
			corner = mesh.positions[mesh.indices[i + j]]
		}
		across := linalg.cross(corners[1] - corners[0], corners[2] - corners[0])
		if linalg.length2(across) < (.0000003 if glow > 0 else .000016) {
			continue
		}
		append(&triangles.corners, corners)
		finish := [4]f32{f32(albedo.r), f32(albedo.g), f32(albedo.b), f32(glow)}
		append(&triangles.finishes, [3][4]f32{finish, finish, finish})
	}
}

@(private, require_results)
light :: proc(rgb: [3]u8) -> [3]f64 {
	return model.linear(model.Color(rgb.r) << 16 | model.Color(rgb.g) << 8 | model.Color(rgb.b))
}
