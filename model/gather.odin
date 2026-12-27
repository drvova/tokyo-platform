package model

import "core:math/linalg"
import "core:slice"

// Many parts as one mesh, in world coordinates.
Mesh :: struct {
	material:  Material, // Only `colored_vertices`, `two_sided` and what paint has if `painted`.
	painted:   bool,
	positions: [][3]f32,
	normals:   [][3]i16,
	uvs:       [][2]f32, // Nil without a picture.
	colors:    [][3]f32, // Of `colored_vertices`.
	runs:      []Run,    // Of paint and glowing signs.
	indices:   []u32,
}

// The next `vertices` with one paint, or on a sign with its `glow` alone.
Run :: struct {
	vertices: int,
	paint:    Paint,
	scan:     Scan,
}

// Parts that become one mesh.
Batch :: struct {
	material: ^Material, // Nil for paint.
	sheet:    Maybe(Picture), // Replaces the material's own pictures.
	parts:    [dynamic]Part,
}

Part :: struct {
	node:      ^Node,
	placement: Placement,
}

@(private="file")
Batch_Key :: struct {
	kind:                       enum {Material, Sign, Paint, Glowing_Paint},
	material:                   ^Material,
	sheet:                      Picture_Id,
	look:                       Look,
	two_sided, decal, glows:    bool,
	roughness, metalness:       f64,
	tint:                       [3]f64,
}

// Sort everything visible under `root` into as few batches as its materials allow, in the order that it
// was built. Nodes with `copies` are left out and returned as they are.
@(require_results)
gather :: proc(root: ^Node) -> (batches: [dynamic]Batch, copied: [dynamic]Part) {
	parts := make([dynamic]Part, context.temp_allocator)
	collect(root, Placement{axes = 1}, &parts)

	// A picture can only move to a sheet if nothing repeats it.
	movable := make(map[Picture_Id]bool, context.temp_allocator)
	pictures := make([dynamic]Picture, context.temp_allocator)
	for part in parts {
		material := part.node.finish.(^Material) or_continue
		picture := sign_picture(material) or_continue
		if picture.id not_in movable {
			movable[picture.id] = true
			append(&pictures, picture)
		}
		if !stays_inside(part.node.geometry) {
			movable[picture.id] = false
		}
	}
	kept := 0
	for picture in pictures {
		if movable[picture.id] {
			pictures[kept] = picture
			kept += 1
		}
	}
	pack(pictures[:kept])

	found := make(map[Batch_Key]int, context.temp_allocator)
	for part in parts {
		if part.node.copies != nil {
			append(&copied, part)
			continue
		}
		key: Batch_Key
		sheet: Maybe(Picture)
		material: ^Material
		switch finish in part.node.finish {
		case Paint:
			key.kind = .Glowing_Paint if finish.glow > 0 else .Paint
		case ^Material:
			picture, is_sign := sign_picture(finish)
			if is_sign && movable[picture.id] {
				material = finish
				sheet = slots[picture.id].sheet
				key = {
					kind      = .Sign,
					sheet     = slots[picture.id].sheet.id,
					look      = finish.look,
					two_sided = finish.two_sided,
					decal     = finish.decal,
					glows     = finish.glow_map != nil,
					roughness = finish.roughness,
					metalness = finish.metalness,
					tint      = finish.tint,
				}
			} else {
				material = finish
				key.material = finish
			}
		}
		if key not_in found {
			found[key] = len(batches)
			append(&batches, Batch{material = material, sheet = sheet})
		}
		append(&batches[found[key]].parts, part)
	}
	return
}

@(private="file")
collect :: proc(node: ^Node, outer: Placement, parts: ^[dynamic]Part) {
	if node.hidden {
		return
	}
	at := within(outer, placement(node))
	if node.geometry != nil {
		append(parts, Part{node, at})
	}
	for child in node.children {
		collect(child, at, parts)
	}
}

// The picture of an opaque sign without any other texture.
@(private="file", require_results)
sign_picture :: proc(m: ^Material) -> (picture: Picture, ok: bool) {
	picture = m.color_map.(Picture) or_return
	fits := max(picture.size.x, picture.size.y) + 2 * ATLAS_MARGIN <= i32(atlas_size)
	has_others := m.normal_map != nil || m.roughness_map != nil || m.metalness_map != nil
	return picture, fits && !has_others && !m.transparent && m.cutoff == 0 && !m.colored_vertices && !m.organic
}

@(private="file", require_results)
stays_inside :: proc(geometry: ^Geometry) -> bool {
	for uv in geometry.uvs {
		if min(uv.x, uv.y) < -.001 || max(uv.x, uv.y) > 1.001 {
			return false
		}
	}
	return len(geometry.uvs) > 0
}

// Copy the parts of a batch into one mesh. Free it with `delete_mesh`.
@(require_results)
combine :: proc(batch: Batch) -> (mesh: Mesh) {
	vertices, corners: int
	for part in batch.parts {
		g := part.node.geometry
		vertices += len(g.positions)
		corners += len(g.indices) if g.indices != nil else len(g.positions)
	}
	mesh.painted = batch.material == nil
	if !mesh.painted {
		mesh.material = batch.material^
		mesh.uvs = make([][2]f32, vertices)
		if sheet, ok := batch.sheet.?; ok {
			mesh.material.color_map = sheet
			mesh.material.glow_map = sheet if batch.material.glow_map != nil else nil
		}
	}
	is_run := mesh.painted || batch.sheet != nil
	mesh.positions = make([][3]f32, vertices)
	mesh.normals = make([][3]i16, vertices)
	mesh.indices = make([]u32, corners)
	if mesh.material.colored_vertices {
		mesh.colors = make([][3]f32, vertices)
		slice.fill(mesh.colors, 1)
	}
	if is_run {
		mesh.runs = make([]Run, len(batch.parts))
	}
	base, corner := 0, 0
	for part, i in batch.parts {
		g := part.node.geometry
		axes := part.placement.axes
		flips := linalg.determinant(axes) < 0
		normal_axes := linalg.adjugate(axes)
		normal_axes = linalg.transpose(normal_axes)
		if flips {
			normal_axes *= -1
		}
		for position, j in g.positions {
			mesh.positions[base + j] = narrow(axes * widen(position) + part.placement.origin)
			normal := linalg.normalize0(normal_axes * widen(g.normals[j])) * 32767
			mesh.normals[base + j] = {i16(nearest(normal.x)), i16(nearest(normal.y)), i16(nearest(normal.z))}
		}
		if g.colors != nil && mesh.colors != nil {
			copy(mesh.colors[base:], g.colors)
		}
		if mesh.uvs != nil && batch.sheet == nil {
			copy(mesh.uvs[base:], g.uvs)
		}
		if is_run {
			mesh.runs[i].vertices = len(g.positions)
			switch finish in part.node.finish {
			case Paint:
				mesh.runs[i].paint = finish
				mesh.runs[i].scan = scan_of(finish, part.placement.origin)
			case ^Material:
				mesh.runs[i].paint.glow = finish.glow
				if picture, ok := finish.color_map.(Picture); ok {
					slot := slots[picture.id]
					size := [2]f64{f64(slot.sheet.size.x), f64(slot.sheet.size.y)}
					for uv, j in g.uvs {
						u, v := clamp(f64(uv.x), 0, 1), clamp(f64(uv.y), 0, 1)
						mesh.uvs[base + j] = {
							f32((f64(slot.x) + u * f64(slot.width)) / size.x),
							f32((size.y - f64(slot.y + slot.height) + v * f64(slot.height)) / size.y),
						}
					}
				}
			}
		}
		count := len(g.indices) if g.indices != nil else len(g.positions)
		for j in 0 ..< count {
			// Mirrored parts turn inside out.
			k := j
			if flips && j % 3 != 0 {
				k = j + (1 if j % 3 == 1 else -1)
			}
			mesh.indices[corner + j] = u32(base) + (g.indices[k] if g.indices != nil else u32(k))
		}
		base += len(g.positions)
		corner += count
	}
	return
}

delete_mesh :: proc(mesh: Mesh) {
	delete(mesh.positions)
	delete(mesh.normals)
	delete(mesh.uvs)
	delete(mesh.colors)
	delete(mesh.runs)
	delete(mesh.indices)
}
