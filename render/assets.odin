package render

import "core:slice"
import "vendor:wgpu"

import "ktx2"

@(private)
Asset :: enum i32 {
	Floor_Color,
	Floor_Normal,
	Asphalt,
	Scuffs,
	Probes,
}

@(private, rodata)
asset_names := [Asset]string {
	.Floor_Color  = "textures/concrete_floor.ktx2",
	.Floor_Normal = "textures/concrete_floor-normal.ktx2",
	.Asphalt      = "textures/asphalt_02.ktx2",
	.Scuffs       = "scuffs",
	.Probes       = "daylight.bin",
}

@(private)
SCUFFS_SIZE   :: 2048
@(private)
SCUFFS_LEVELS :: 12

// Six directions side by side along x, half-float RGBA.
@(private)
PROBES :: wgpu.Extent3D{32 * 6, 12, 224}

@(private, require_results)
upload_asset :: proc(asset: Asset, file: []byte) -> (texture: wgpu.Texture, ok: bool) {
	switch asset {
	case .Floor_Color, .Floor_Normal, .Asphalt:
		source, err := ktx2.read(file)
		if err != .None {
			return nil, false
		}
		defer ktx2.destroy(source)
		return upload_blocks(source), true
	case .Scuffs:
		if len(file) != SCUFFS_SIZE * SCUFFS_SIZE * 4 {
			return nil, false
		}
		return upload_scuffs(file), true
	case .Probes:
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
	format: wgpu.TextureFormat
	switch source.format {
	case .BC5_Unorm:  format = .BC5RGUnorm
	case .BC6H_Float: format = .BC6HRGBUfloat
	case .BC7_sRGB:   format = .BC7RGBAUnormSrgb
	}
	texture := create_texture(format, {source.width, source.height, 1}, u32(len(source.levels)))
	for level, i in source.levels {
		columns := ktx2.blocks(ktx2.mip_extent(source.width, i))
		rows := ktx2.blocks(ktx2.mip_extent(source.height, i))
		write_texture(texture, u32(i), level, columns * ktx2.BLOCK_BYTES, rows, {columns * 4, rows * 4, 1})
	}
	return texture
}

// Only red is sampled. Rows arrive top first and are stored bottom first.
@(private, require_results)
upload_scuffs :: proc(rgba: []byte) -> wgpu.Texture {
	pixels := slice.reinterpret([][4]u8, rgba)
	size := SCUFFS_SIZE
	level := make([]u8, size * size)
	defer delete(level)
	for &texel, i in level {
		x, y := i % size, i / size
		texel = pixels[(size - 1 - y) * size + x].r
	}
	texture := create_texture(.R8Unorm, {SCUFFS_SIZE, SCUFFS_SIZE, 1}, SCUFFS_LEVELS)
	for i in u32(0) ..< SCUFFS_LEVELS {
		write_texture(texture, i, level[:size * size], u32(size), u32(size), {u32(size), u32(size), 1})
		// Average into the front of the same memory, which is always behind the reads.
		half := size / 2
		for y in 0 ..< half {
			for x in 0 ..< half {
				at := y * 2 * size + x * 2
				sum := u32(level[at]) + u32(level[at + 1]) + u32(level[at + size]) + u32(level[at + size + 1])
				level[y * half + x] = u8((sum + 2) / 4)
			}
		}
		size = half
	}
	return texture
}
