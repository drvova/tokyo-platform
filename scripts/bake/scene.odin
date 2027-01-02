#+build js

// The triangles of the station for main.odin, without sub-centimetre fittings, foliage
// cutouts and glass. This half runs in the browser, which has the fonts of the signs.
package bake

import "../../art"
import "../../model"
import "../../web"
import "core:fmt"
import "core:math/linalg"
import "core:slice"

@(private)
triangles: [dynamic]Triangle

// Those that color textures before BC encoding, as Image elements.
@(private)
sources: map[string]web.Value

@(private, rodata)
source_files := [?][2]string{
	{"asphalt_02", "surfaces/asphalt_02_diff_1k.jpg"},
	{"concrete_floor", "surfaces/concrete_floor_diff_2k.jpg"},
	{"concrete_floor_worn_001", "surfaces/concrete_floor_worn_001_diff_2k.jpg"},
	{"corrugated_iron", "surfaces/corrugated_iron_diff_1k.jpg"},
	{"bark_brown_02", "surfaces/bark_brown_02_diff_1k.jpg"},
	{"ballast", "relief/ballast.png"},
	{"wall-tiles", "relief/wall-tiles.png"},
}

@(private)
one_pixel: web.Value

main :: proc() {
	query := web.get_text(web.get(web.global, "location"), "search")
	document := web.get(web.global, "document")
	if query == "?foliage" || query == "?sprays" || query == "?scuffs" {
		picture := art.bake_scuffs() if query == "?scuffs" else art.bake_foliage(query == "?sprays")
		web.call(web.get(document, "body"), "appendChild", art.element(picture))
		return
	}
	canvas := web.ask(document, "createElement", "canvas")
	options := web.construct("Object")
	web.set(options, "willReadFrequently", true)
	one_pixel = web.keep(web.ask(canvas, "getContext", "2d", options))

	decoded := web.list()
	for file in source_files {
		image := web.construct("Image")
		web.set(image, "src", fmt.tprintf("/texture-sources/%s", file[1]))
		sources[file[0]] = web.keep(image)
		web.call(decoded, "push", web.ask(image, "decode"))
	}
	failed :: proc(_: rawptr, error: web.Value) {
		panic(web.text(error))
	}
	web.then(web.ask(web.get(web.global, "Promise"), "all", decoded), nil, proc(_: rawptr, _: web.Value) {
		art.load_photos(nil, proc(_: rawptr, _: web.Value) {
			list_triangles(web.get_text(web.get(web.global, "location"), "search") == "?future")
			download()
		}, failed)
	}, failed)
}

@(private)
download :: proc() {
	link := web.ask(web.get(web.global, "document"), "createElement", "a")
	file := web.construct("Blob", web.list(slice.to_bytes(triangles[:])))
	web.set(link, "href", web.ask(web.get(web.global, "URL"), "createObjectURL", file))
	web.set(link, "download", "triangles.bin")
	web.call(link, "click")
}

// Build the station of 2026 or 2126, without what grows under water.
@(private)
list_triangles :: proc(is_future: bool) {
	model.painter = art.PAINTER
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
			add_mesh(mesh, is_future)
		}
	}
}

@(private)
add_mesh :: proc(mesh: model.Mesh, is_future: bool) {
	m := mesh.material
	tint := [3]f64{1, 1, 1}
	if !mesh.painted {
		tint = m.tint * (1 - .52 * m.metalness)
	}
	switch texture in m.color_map {
	case model.File:
		source, ok := sources[string(texture)]
		fmt.assertf(ok, "No source of %s", texture)
		tint *= average(source)
	case model.Picture:
		tint *= average(art.element(texture.id))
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
		append(&triangles, Triangle{corners, {f32(albedo.r), f32(albedo.g), f32(albedo.b)}, f32(glow)})
	}
}

// The mean light of an image or canvas.
@(private, require_results)
average :: proc(image: web.Value) -> [3]f64 {
	web.call(one_pixel, "drawImage", image, 0, 0, 1, 1)
	rgba := web.bytes(web.get(web.ask(one_pixel, "getImageData", 0, 0, 1, 1), "data"), context.temp_allocator)
	return model.linear(model.Color(rgba[0]) << 16 | model.Color(rgba[1]) << 8 | model.Color(rgba[2]))
}
