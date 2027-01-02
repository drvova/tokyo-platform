package render

import "../art"
import "../model"
import "../web"
import "base:runtime"
import "core:math"
import "core:slice"

// Builds the station, its ruins and the train from model/, a little for each call so that
// the page can breathe.
@(private)
Builder :: struct {
	stage:    Stage,
	step:     int,
	// Holds everything below, and what model/ keeps, until the last mesh is on the GPU.
	arena:    runtime.Arena,
	scene:    model.Scene,
	batches:  []model.Batch,
	pictures: map[model.Picture_Id]Texture_Id,
}

@(private)
Stage :: enum {
	Station,
	Station_Meshes,
	Station_Light,
	Ruins,
	Ruin_Meshes,
	Ruin_Light,
	Train,
	Train_Meshes,
	Debris,
}

// Continue building. Returns the share that is done, which is everything at one. `obstacle`
// hears about each solid that nobody can walk through.
build :: proc(train_nose: f32, obstacle: proc(model.Obstacle), webgl := false) -> f32 {
	b := &r.builder
	steps := 1
	switch b.stage {
	case .Station:
		if b.step == 0 {
			model.painter = art.PAINTER
			if .Memory in r.limits || webgl && web.get_number(web.global, "stationTextureLimit") < f64(model.atlas_size) {
				model.atlas_size = 4096
			}
			b.pictures = make(map[model.Picture_Id]Texture_Id, runtime.arena_allocator(&b.arena))
		}
		steps = build_scene(b, model.station[:])
	case .Station_Meshes:
		steps = build_meshes(b, .Station, webgl)
	case .Station_Light:
		lamps_place(model.lamps[:])
		bounces_fill(&r.bounces, .Present, webgl)
		if !webgl {
			glass_place(&r.glass, model.looking_glasses[:])
			shadows_draw(&r.shadows, .Present)
			reflect_station(.Present, train_nose)
		}
		for o in model.obstacles {
			obstacle(o)
		}
	case .Ruins:
		steps = build_scene(b, model.ruins[:])
	case .Ruin_Meshes:
		steps = build_meshes(b, .Ruins, webgl)
	case .Ruin_Light:
		bounces_fill(&r.bounces, .Future, webgl)
		if !webgl {
			shadows_draw(&r.shadows, .Future)
			reflect_station(.Future, train_nose)
		}
		b.scene = {}
	case .Train:
		steps = build_scene(b, model.train[:])
	case .Train_Meshes:
		steps = build_meshes(b, .Train, webgl)
	case .Debris:
		if !webgl {
			seed: model.Random
			ticket, size := art.paint(.Return_Ticket, &seed)
			debris_print(&r.debris, create_picture(art.element(ticket), .Bottom, u32(size.x), u32(size.y), srgb = true, mipmapped = true))
			stock_drinks(b)
		}
		// The GPU has its copies.
		art.forget()
		model.forget()
		runtime.arena_destroy(&b.arena)
		b^ = {}
		return 1
	}
	b.step += 1
	if b.step == steps {
		b.stage += Stage(1)
		b.step = 0
	}
	return (f32(b.stage) + f32(b.step) / f32(steps)) / len(Stage)
}

@(private="file")
build_scene :: proc(b: ^Builder, steps: []model.Step) -> int {
	context.allocator = runtime.arena_allocator(&b.arena)
	if b.scene.root == nil {
		b.scene.root = model.new_node()
	}
	steps[b.step](&b.scene)
	return len(steps)
}

// Hands one mesh after another to the GPU.
@(private="file")
build_meshes :: proc(b: ^Builder, body: Body, webgl: bool) -> int {
	if b.step == 0 {
		context.allocator = runtime.arena_allocator(&b.arena)
		batches, studs := model.gather(b.scene.root)
		b.batches = batches[:]
		add_studs(studs[:], body, webgl)
	}
	mesh := model.combine(b.batches[b.step])
	if body != .Train {
		bounces_add(&r.bounces, mesh, .Future if body == .Ruins else .Present)
	}
	if webgl {
		webgl_mesh(mesh, body)
		model.delete_mesh(mesh)
		return len(b.batches)
	}
	if body != .Train && !mesh.material.transparent && mesh.material.look != .River_Grass {
		cast_shadow(mesh)
	}
	add_mesh(b, &mesh, body)
	model.delete_mesh(mesh)
	return len(b.batches)
}

// What the vending machines sell, to be carried around.
@(private="file")
stock_drinks :: proc(b: ^Builder) {
	vertices: [dynamic]Drink_Vertex
	indices: [dynamic]u32
	labels: Texture_Id
	for batches, drink in model.goods {
		for batch, part in batches {
			first := u32(len(indices))
			if len(batch.parts) == 0 {
				continue
			}
			mesh := model.combine(batch)
			defer model.delete_mesh(mesh)
			base := u32(len(vertices))
			for index in mesh.indices {
				append(&indices, base + index)
			}
			// Only the lights of the machines make them glow.
			if mesh.painted {
				painted := paint_vertices(mesh)
				defer delete(painted)
				for v in painted {
					append(&vertices, Drink_Vertex{v.position, v.normal_metalness, -1, v.color_roughness})
				}
			} else {
				labels = texture_id(b, mesh.material.color_map)
				finish := [4]u16{0 ..< 3 = 65535, 3 = unorm(f32(mesh.material.roughness))}
				for position, i in mesh.positions {
					n := mesh.normals[i]
					append(&vertices, Drink_Vertex{position, {n.x, n.y, n.z, snorm(f32(mesh.material.metalness))}, mesh.uvs[i], finish})
				}
			}
			added := u32(len(indices)) - first
			switch part {
			case .Label: r.purchase.runs[drink] = {first, added}
			case .Rest:  r.purchase.runs[drink].count += added // Right after it.
			case .Cap:   r.purchase.caps[drink] = {first, added}
			}
		}
	}
	first := u32(len(indices))
	bottle_mesh(&vertices, &indices)
	r.purchase.bottle = {first, u32(len(indices)) - first}
	purchase_print(&r.purchase, vertices[:], indices[:], labels)
}

// Only the studs of the tactile paving are drawn as copies.
@(private="file")
add_studs :: proc(rows: []model.Part, body: Body, webgl: bool) {
	for row in rows {
		instances := make([]matrix[4, 4]f32, len(row.node.copies), context.temp_allocator)
		at := row.placement
		world := matrix[4, 4]f32{
			f32(at.axes[0, 0]), f32(at.axes[0, 1]), f32(at.axes[0, 2]), f32(at.origin.x),
			f32(at.axes[1, 0]), f32(at.axes[1, 1]), f32(at.axes[1, 2]), f32(at.origin.y),
			f32(at.axes[2, 0]), f32(at.axes[2, 1]), f32(at.axes[2, 2]), f32(at.origin.z),
			0, 0, 0, 1,
		}
		for &instance, i in instances {
			instance = world * row.node.copies[i]
		}
		paint := row.node.finish.(model.Paint)
		color := model.linear(paint.color)
		tint := [3]f32{f32(color.r), f32(color.g), f32(color.b)}
		if webgl {
			g := row.node.geometry
			web.call(web.global, "stationStuds", slice.reinterpret([]f32, g.positions), slice.reinterpret([]f32, g.normals),
			         slice.to_bytes(g.indices), slice.reinterpret([]f32, instances), tint[:], paint.roughness, paint.metalness, body == .Ruins)
			continue
		}
		studs_add(&r.paint, instances, tint, f32(paint.roughness), f32(paint.metalness), body)
		shadows_add(&r.shadows, row.node.geometry.positions, row.node.geometry.indices, false, instances)
	}
}

@(private="file")
cast_shadow :: proc(mesh: model.Mesh) {
	material := mesh.material
	caster := shadows_add(&r.shadows, mesh.positions, mesh.indices, material.two_sided, {1})
	if material.cutoff > 0 {
		picture := material.color_map.(model.Picture)
		rgba := art.read(picture.id)
		defer delete(rgba)
		shadows_cut_out(&r.shadows, caster, mesh.uvs, rgba, picture.size, {f32(material.cutoff), b32(material.sways)})
	} else if material.sways {
		// Opaque all over.
		shadows_cut_out(&r.shadows, caster, mesh.uvs, {255, 255, 255, 255}, {1, 1}, {-1, true})
	}
}

// Takes the arrays of the mesh, one after another. A whole station of them at once would
// be too much for phones.
@(private="file")
add_mesh :: proc(b: ^Builder, mesh: ^model.Mesh, body: Body) {
	material := mesh.material
	kind, plant := plant_kind(material)
	if !plant {
		switch {
		case material.look == .Floor || material.look == .Edge:
			return // pavings.odin draws these.
		case mesh.painted || material.colored_vertices:
			paint_add(&r.paint, paint_vertices(mesh^), take_indices(mesh), body, material.two_sided)
		case:
			textured_add(&r.textured, textured_vertices(mesh^), take_indices(mesh), textured_material(b, material, body), body)
		}
		return
	}
	color, has_color := material.color_map.(model.Picture)
	finish := Plant_Finish{
		kind      = kind,
		roughness = f32(material.roughness),
		cutoff    = f32(material.cutoff) if has_color else -1,
	}
	anisotropy := color.anisotropy if has_color else 1
	rgba := art.read(color.id) if has_color else nil
	defer delete(rgba)
	plants_add(
		&r.plants, plant_vertices(mesh^), take_indices(mesh), finish,
		texture_id(b, material.color_map), anisotropy, rgba, color.size,
	)
}

// The rest of the mesh is free after this.
@(private="file", require_results)
take_indices :: proc(mesh: ^model.Mesh) -> []u32 {
	indices := mesh.indices
	mesh.indices = nil
	model.delete_mesh(mesh^)
	mesh^ = {}
	return indices
}

@(private, require_results)
paint_vertices :: proc(mesh: model.Mesh) -> []Paint_Vertex {
	vertices := make([]Paint_Vertex, len(mesh.positions))
	for &v, i in vertices {
		v.position = mesh.positions[i]
		v.normal_metalness.xyz = mesh.normals[i]
	}
	if !mesh.painted {
		for &v, i in vertices {
			color := mesh.colors[i]
			v.normal_metalness.w = snorm(f32(mesh.material.metalness))
			v.color_roughness = {unorm(color.r), unorm(color.g), unorm(color.b), unorm(f32(mesh.material.roughness))}
			v.glow = -f32(mesh.material.scan)
		}
		return vertices
	}
	at := 0
	for run in mesh.runs {
		color := model.linear(run.paint.color)
		roughness, metalness := run.paint.roughness, run.paint.metalness
		// The light was tuned with paint in steps of a tenth.
		if run.paint.glow == 0 {
			roughness, metalness = math.round(roughness * 10) / 10, math.round(metalness * 10) / 10
		}
		finish := [4]u16{unorm(f32(color.r)), unorm(f32(color.g)), unorm(f32(color.b)), unorm(f32(roughness))}
		for &v in vertices[at:][:run.vertices] {
			v.normal_metalness.w = snorm(f32(metalness))
			v.color_roughness = finish
			v.glow = f32(run.paint.glow) if run.paint.glow > 0 else -f32(run.scan)
		}
		at += run.vertices
	}
	return vertices
}

@(private)
ROOMS :: 4096 // As many differ from each other.

@(private="file", require_results)
textured_vertices :: proc(mesh: model.Mesh) -> []Textured_Vertex {
	vertices := make([]Textured_Vertex, len(mesh.positions))
	glow := f32(mesh.material.glow) if mesh.material.glow_map != nil else 0
	for &v, i in vertices {
		v = {position = mesh.positions[i], uv = mesh.uvs[i], glow = glow}
		v.normal.xyz = mesh.normals[i]
	}
	at := 0
	for run, i in mesh.runs {
		if mesh.material.look == .Facade {
			glow = f32(i % ROOMS)
		} else if mesh.material.glow_map != nil {
			glow = f32(run.paint.glow)
		}
		for &v in vertices[at:][:run.vertices] {
			v.glow = glow
		}
		at += run.vertices
	}
	return vertices
}

@(private, require_results)
plant_vertices :: proc(mesh: model.Mesh) -> []Plant_Vertex {
	vertices := make([]Plant_Vertex, len(mesh.positions))
	for &v, i in vertices {
		v = {position = mesh.positions[i], uv = mesh.uvs[i], color = mesh.colors[i]}
		v.normal.xyz = mesh.normals[i]
	}
	return vertices
}

@(private, require_results)
material_wear :: proc(m: model.Material, body: Body) -> Wear {
	is_alive := m.organic || m.cutoff > 0 && m.two_sided
	wear := Wear.None
	if body == .Ruins && !is_alive {
		#partial switch m.look {
		case .Enamel: wear = .Ruined_Enamel
		case .Facade: wear = .Ruined_Plaster
		case:         wear = .Ruined
		}
	}
	return wear
}

@(private="file", require_results)
textured_material :: proc(b: ^Builder, m: model.Material, body: Body) -> Textured_Material {
	// A metalness map is always the roughness map too.
	is_packed := m.color_map != nil && m.roughness_map == m.color_map
	wear := material_wear(m, body)
	variant := Variant.Solid
	switch {
	case m.transparent:
		variant = .Two_Sided_Glass if m.two_sided else .Glass
	case m.look == .Steel:
		variant = .Steel
	case m.look == .Facade:
		variant = .Rooms
	case m.look == .Crown:
		variant = .Leaves
	case m.cutoff > 0:
		variant = .Cut_Out
	case m.decal:
		variant = .Decal
	}
	repeats := false
	anisotropy: i32 = 1
	switch map_ in m.color_map {
	case model.File:
		repeats, anisotropy = true, 8
	case model.Picture:
		repeats, anisotropy = map_.repeats, map_.anisotropy
	}
	return {
		finish = {
			tint             = {f32(m.tint.r), f32(m.tint.g), f32(m.tint.b)},
			opacity          = f32(m.opacity),
			roughness        = f32(m.roughness),
			metalness        = f32(m.metalness),
			normal_strength  = f32(m.relief) if m.normal_map != nil else 0,
			cutoff           = f32(m.cutoff),
			packed_roughness = 1 if is_packed else 0,
			wear             = wear,
			packed_metalness = 1 if m.metalness_map != nil else 0,
			scan             = u32(m.scan),
			depth            = f32(m.depth),
			slides           = f32(m.slides),
			cells            = {f32(m.cells.x), f32(m.cells.y)},
		},
		color      = texture_id(b, m.color_map),
		normal     = texture_id(b, m.normal_map),
		rough      = -1 if is_packed else texture_id(b, m.roughness_map),
		glow       = texture_id(b, m.glow_map),
		variant    = variant,
		repeats    = repeats,
		anisotropy = anisotropy,
	}
}

@(private="file", require_results)
texture_id :: proc(b: ^Builder, texture: model.Texture) -> Texture_Id {
	switch t in texture {
	case model.File:
		for name, asset in asset_names {
			FOLDER, EXTENSION :: "textures/", ".ktx2"
			if len(name) == len(FOLDER) + len(t) + len(EXTENSION) && name[len(FOLDER):][:len(t)] == string(t) {
				return Texture_Id(asset)
			}
		}
		panic("The model uses a texture that is not an asset")
	case model.Picture:
		id, found := b.pictures[t.id]
		if !found {
			id = create_picture(art.element(t.id), .Bottom, u32(t.size.x), u32(t.size.y), t.srgb, mipmapped = true)
			b.pictures[t.id] = id
		}
		return id
	}
	return -1
}

@(private, require_results)
unorm :: proc(x: f32) -> u16 {
	return u16(math.round(x * 65535))
}

@(private, require_results)
snorm :: proc(x: f32) -> i16 {
	return i16(math.round(x * 32767))
}
