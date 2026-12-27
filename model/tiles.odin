#+private
package model

// A picture cut into equal tiles, for many flat panels.
Tiles :: struct {
	material: ^Material,
	planes:   []^Geometry,
}

@(private="file", require_results)
cut_tiles :: proc(material: ^Material, columns, rows: int) -> Tiles {
	planes := make([]^Geometry, columns * rows)
	for &plane, i in planes {
		plane = plane_geometry(1, 1)
		for &uv in plane.uvs {
			u := (f64(i % columns) + .006 + .988 * f64(uv.x)) / f64(columns)
			v := 1 - (f64(i / columns) + .006 + .988 * (1 - f64(uv.y))) / f64(rows)
			uv = {f32(u), f32(v)}
		}
	}
	return {material, planes}
}

panel :: proc(parent: ^Node, tiles: Tiles, tile: int, x, y, z, width, height: f64, yaw := 0.0) {
	part := put(parent, tiles.planes[tile], tiles.material, {x, y, z}, {0, yaw, 0})
	part.scale = {width, height, 1}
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
		depth         = .16,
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
