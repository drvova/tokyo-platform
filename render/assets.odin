package render

import "core:math/bits"
import "core:slice"
import "vendor:wgpu"

import "ktx2"

@(private)
Asset :: enum i32 {
	Concrete,
	Concrete_Normal,
	Worn_Concrete,
	Worn_Concrete_Normal,
	Asphalt,
	Asphalt_Normal,
	Corrugated_Iron,
	Bark,
	Bark_Normal,
	Bark_Depth,
	Ballast,
	Ballast_Normal,
	Ballast_Depth,
	Rust,
	Moss,
	Mud,
	Marks,
	Paper_Normal,
	Scans,
	Tiles,
	Wall_Tiles,
	Wall_Tiles_Normal,
	Wall_Tiles_Depth,
	Sunrise,
	Summer,
	Daylight, // Probes.
	Afterlight, // Likewise, in 2126.
}

@(private, rodata)
asset_names := [Asset]string {
	.Concrete               = "textures/concrete_floor.ktx2",
	.Concrete_Normal        = "textures/concrete_floor-normal.ktx2",
	.Worn_Concrete          = "textures/concrete_floor_worn_001.ktx2",
	.Worn_Concrete_Normal   = "textures/concrete_floor_worn_001-normal.ktx2",
	.Asphalt                = "textures/asphalt_02.ktx2",
	.Asphalt_Normal         = "textures/asphalt_02-normal.ktx2",
	.Corrugated_Iron        = "textures/corrugated_iron.ktx2",
	.Bark                   = "textures/bark_brown_02.ktx2",
	.Bark_Normal            = "textures/bark_brown_02-normal.ktx2",
	.Bark_Depth             = "textures/bark_brown_02-depth.ktx2",
	.Ballast                = "textures/ballast.ktx2",
	.Ballast_Normal         = "textures/ballast-normal.ktx2",
	.Ballast_Depth          = "textures/ballast-depth.ktx2",
	.Rust                   = "textures/rusty_metal_04.ktx2",
	.Moss                   = "textures/concrete_moss.ktx2",
	.Mud                    = "textures/brown_mud_03.ktx2",
	.Marks                  = "textures/marks.ktx2",
	.Paper_Normal           = "textures/paper-normal.ktx2",
	.Scans                  = "textures/scans.ktx2",
	.Tiles                  = "textures/tiles.ktx2",
	.Wall_Tiles             = "textures/wall-tiles.ktx2",
	.Wall_Tiles_Normal      = "textures/wall-tiles-normal.ktx2",
	.Wall_Tiles_Depth       = "textures/wall-tiles-depth.ktx2",
	.Sunrise                = "textures/sunrise.ktx2",
	.Summer                 = "textures/summer.ktx2",
	.Daylight               = "daylight.bin",
	.Afterlight             = "afterlight.bin",
}

// Six directions side by side along x, half-float RGBA.
@(private)
PROBES :: wgpu.Extent3D{32 * 6, 12, 224}

@(private, require_results)
upload_asset :: proc(asset: Asset, file: []byte) -> (texture: wgpu.Texture, ok: bool) {
	switch asset {
	case .Concrete ..= .Summer:
		source, err := ktx2.read(file)
		if err != .None {
			return nil, false
		}
		defer ktx2.destroy(source)
		return upload_blocks(source), true
	case .Daylight, .Afterlight:
		row := PROBES.width * 8
		if len(file) != int(row * PROBES.height * PROBES.depthOrArrayLayers) {
			return nil, false
		}
		texture = create_texture(.RGBA16Float, PROBES, dimension = ._3D)
		write_texture(texture, 0, file, row, PROBES.height, PROBES)
		return texture, true
	}
	return nil, false
}

@(private, require_results)
upload_blocks :: proc(source: ktx2.Texture) -> wgpu.Texture {
	if .Blocks in r.limits || !wgpu.DeviceHasFeature(r.device, .TextureCompressionBC) {
		return upload_decoded(source)
	}
	format: wgpu.TextureFormat
	switch source.format {
	case .BC5_Unorm:  format = .BC5RGUnorm
	case .BC6H_Float: format = .BC6HRGBUfloat
	case .BC7_sRGB:   format = .BC7RGBAUnormSrgb
	}
	texture := create_texture(format, {source.width, source.height, source.layers}, u32(len(source.levels)))
	for level, i in source.levels {
		columns := ktx2.blocks(ktx2.mip_extent(source.width, i))
		rows := ktx2.blocks(ktx2.mip_extent(source.height, i))
		write_texture(texture, u32(i), level, columns * ktx2.BLOCK_BYTES, rows, {columns * 4, rows * 4, source.layers})
	}
	return texture
}

// A square of RGBA rows, with mipmaps.
@(private, require_results)
upload_repeating :: proc(texels: []byte, size: u32) -> wgpu.Texture {
	levels := full_levels(size, size)
	extent := wgpu.Extent3D{size, size, 1}
	texture := create_texture(.RGBA8Unorm, extent, levels, usage = {.TextureBinding, .CopyDst, .RenderAttachment})
	write_texture(texture, 0, texels, size * 4, size, extent)
	fill_mipmaps(texture, .RGBA8Unorm, levels)
	return texture
}

// Canvas rows arrive top first. Both renderers sample the bottom row at v = 0.
@(private, require_results)
canvas_channel :: proc(rgba: []byte, width, height, channel: int) -> []u8 {
	pixels := slice.reinterpret([][4]u8, rgba)
	level := make([]u8, width * height)
	for &texel, i in level {
		x, y := i % width, i / width
		texel = pixels[(height - 1 - y) * width + x][channel]
	}
	return level
}

@(private, require_results)
upload_channel :: proc(rgba: []byte, width, height, channel: int) -> wgpu.Texture {
	level := canvas_channel(rgba, width, height, channel)
	defer delete(level)
	levels := u32(bits.log2(uint(max(width, height)))) + 1
	texture := create_texture(.R8Unorm, {u32(width), u32(height), 1}, levels)
	w, h := width, height
	for i in 0 ..< levels {
		write_texture(texture, i, level[:w * h], u32(w), u32(h), {u32(w), u32(h), 1})
		// Average into the front of the same memory, which is always behind the reads.
		half_w, half_h := max(1, w / 2), max(1, h / 2)
		for y in 0 ..< half_h {
			top, bottom := y * 2 * w, min(y * 2 + 1, h - 1) * w
			for x in 0 ..< half_w {
				left, right := x * 2, min(x * 2 + 1, w - 1)
				sum := u32(level[top + left]) + u32(level[top + right]) + u32(level[bottom + left]) + u32(level[bottom + right])
				level[y * half_w + x] = u8((sum + 2) / 4)
			}
		}
		w, h = half_w, half_h
	}
	return texture
}
