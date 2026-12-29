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
	runs:      []Run,    // Of paint, glowing signs and the bays of buildings.
	indices:   []u32,
}

// The next `vertices` with one paint, on a sign with its `glow` alone, or of one bay.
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
	return picture, fits && !has_others && !m.transparent && m.cutoff == 0 && m.slides == 0 && !m.colored_vertices && !m.organic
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

@(private="file", require_results)
sides :: proc(axes: matrix[3, 3]f64) -> [3]f64 {
	return {linalg.length(axes[0]), linalg.length(axes[1]), linalg.length(axes[2])}
}

// How many meters of the edges of a box are cut off, where one comes near enough to see it.
@(private="file", require_results)
bevel_of :: proc(part: Part) -> f64 {
	MOST, LEAST_SIDE :: .009, .035
	at := part.placement.origin
	if part.node.geometry.shape != .Box || abs(at.x) > 12 || abs(at.z) > 75 {
		return 0
	}
	material, is_material := part.node.finish.(^Material)
	if is_material && (material.decal || material.transparent) {
		return 0
	}
	size := sides(part.placement.axes)
	least := min(size.x, size.y, size.z)
	return min(MOST, .14 * least) if least > LEAST_SIDE else 0
}

// The triangles of a box whose sides end before its edges: the sides, a strip along each edge and
// one at each corner. The normals stay those of the sides, so that the strips look round.
@(private="file")
bevel_corners: [dynamic; 36 + 12 * 6 + 8 * 3]u32

@(private="file")
list_bevel_corners :: proc(box: ^Geometry) {
	// The corner of a side of the box, by where it is and the axis that the side faces.
	find :: proc(box: ^Geometry, signs: [3]f32, axis: int) -> u32 {
		for position, i in box.positions {
			if position == signs / 2 && box.normals[i][axis] == signs[axis] {
				return u32(i)
			}
		}
		panic("Not a box")
	}
	append(&bevel_corners, ..box.indices)
	SIGNS :: [2]f32{-1, 1}
	for axis in 0 ..< 3 {
		u, v := (axis + 1) % 3, (axis + 2) % 3
		for u_sign in SIGNS {
			for v_sign in SIGNS {
				from, to: [3]f32
				from[axis], from[u], from[v] = -1, u_sign, v_sign
				to[axis], to[u], to[v] = 1, u_sign, v_sign
				a, b, c, d := find(box, from, u), find(box, to, u), find(box, to, v), find(box, from, v)
				if u_sign == v_sign {
					a, b, c, d = b, a, d, c
				}
				append(&bevel_corners, a, b, c, a, c, d)
			}
		}
	}
	for x in SIGNS {
		for y in SIGNS {
			for z in SIGNS {
				a, b, c := find(box, {x, y, z}, 0), find(box, {x, y, z}, 1), find(box, {x, y, z}, 2)
				if x * y * z < 0 {
					b, c = c, b
				}
				append(&bevel_corners, a, b, c)
			}
		}
	}
}

// Copy the parts of a batch into one mesh. Free it with `delete_mesh`.
@(require_results)
combine :: proc(batch: Batch) -> (mesh: Mesh) {
	vertices, corners: int
	for part in batch.parts {
		g := part.node.geometry
		if g.shape == .Box && len(bevel_corners) == 0 {
			list_bevel_corners(g)
		}
		vertices += len(g.positions)
		if bevel_of(part) > 0 {
			corners += len(bevel_corners)
		} else {
			corners += len(g.indices) if g.indices != nil else len(g.positions)
		}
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
	is_run := mesh.painted || batch.sheet != nil || mesh.material.look == .Facade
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
		bevel := bevel_of(part)
		inset: [3]f64
		if bevel > 0 {
			inset = 2 * bevel / sides(axes)
		}
		for position, j in g.positions {
			at := widen(position)
			for &x, axis in at {
				if g.normals[j][axis] == 0 {
					x *= 1 - inset[axis]
				}
			}
			mesh.positions[base + j] = narrow(axes * at + part.placement.origin)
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
				if picture, ok := finish.color_map.(Picture); ok && batch.sheet != nil {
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
		indices := bevel_corners[:] if bevel > 0 else g.indices
		count := len(indices) if indices != nil else len(g.positions)
		for j in 0 ..< count {
			// Mirrored parts turn inside out.
			k := j
			if flips && j % 3 != 0 {
				k = j + (1 if j % 3 == 1 else -1)
			}
			mesh.indices[corner + j] = u32(base) + (indices[k] if indices != nil else u32(k))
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
