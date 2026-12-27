#+private
package model

import "core:slice"

// A picture cut into equal tiles, for many flat panels.
Tiles :: struct {
	material:      ^Material,
	planes:        []^Geometry,
	columns, rows: int,
}

// Where a point of a tile is in the picture. A margin keeps its neighbors out.
@(private="file", require_results)
in_tile :: proc(uv: [2]f32, tile, columns, rows: int) -> [2]f32 {
	u := (f64(tile % columns) + .006 + .988 * f64(uv.x)) / f64(columns)
	v := 1 - (f64(tile / columns) + .006 + .988 * (1 - f64(uv.y))) / f64(rows)
	return {f32(u), f32(v)}
}

@(private="file", require_results)
cut_tiles :: proc(material: ^Material, columns, rows: int) -> Tiles {
	planes := make([]^Geometry, columns * rows)
	for &plane, i in planes {
		plane = plane_geometry(1, 1)
		for &uv in plane.uvs {
			uv = in_tile(uv, i, columns, rows)
		}
	}
	return {material, planes, columns, rows}
}

panel :: proc(parent: ^Node, tiles: Tiles, tile: int, x, y, z, width, height: f64, yaw := 0.0) -> ^Node {
	part := put(parent, tiles.planes[tile], tiles.material, {x, y, z}, {0, yaw, 0})
	// How far its windows are set into the wall, for one that has any.
	part.scale = {width, height, seeded({x, y, z} + parent.position, .7, 1.4)}
	return part
}

// The bays of `facade_tiles` with their windows set into the wall, in detail unless they are `far`.
// `room` in art/city.odin paints the same windows.
@(require_results)
bay_tiles :: proc(facades: Tiles, far: bool) -> Tiles {
	bays := facades
	bays.planes = slice.clone(facades.planes)
	for &bay, i in bays.planes {
		style, variant := i / facades.columns, i % facades.columns
		is_office := style == 1 || style == 3 || style == 6
		is_low := style == 4
		which: Carving
		switch {
		case variant == 7: continue // A blind wall.
		case variant == 6: which = .Far_Bathroom if far else .Bathroom
		case is_office:    which = .Far_Office if far else .Office
		case far:          which = .Far_Low_Doors if is_low else .Far_Doors
		case variant == 5: which = .Low_Shutter if is_low else .Shutter
		case:              which = .Low_Doors if is_low else .Doors
		}
		bay = new_clone(carving(which)^)
		bay.uvs = slice.clone(bay.uvs)
		for &uv in bay.uvs {
			uv = in_tile(uv, i, facades.columns, facades.rows)
		}
	}
	return bays
}

// Bays of eight kinds of buildings, one row each. The last two of a row are a small
// bathroom window and a blind wall.
@(require_results)
facade_tiles :: proc() -> Tiles {
	// The other two are drawn along with the first.
	facades := picture(.Facades)
	surfaces := picture(.Facade_Surfaces, srgb = false)
	return cut_tiles(new_material({
		color_map     = facades,
		roughness_map = surfaces,
		metalness_map = surfaces,
		roughness     = 1,
		metalness     = 1,
		glow_map      = picture(.Facade_Lights),
		glow          = .86,
		scan          = sculpt(.Trowel),
		look          = .Facade,
	}), 8, 8)
}

@(require_results)
billboard_tiles :: proc() -> Tiles {
	boards := picture(.Billboards)
	return cut_tiles(new_material({color_map = boards, glow_map = boards, glow = .19, roughness = .62, decal = true}), 2, 6)
}

@(require_results)
projecting_sign_tiles :: proc() -> Tiles {
	signs := picture(.Projecting_Signs)
	return cut_tiles(new_material({color_map = signs, glow_map = signs, glow = .42, roughness = 1, decal = true}), 12, 1)
}
