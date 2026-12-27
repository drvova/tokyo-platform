// Reads the KTX2 textures written by scripts/textures.py: one 2D image, or
// several of a size, with mipmaps in 4x4 blocks of 16 bytes, each level a Zstandard frame.
package ktx2

import "core:slice"

import "../zstd"

Format :: enum u32 {
	BC5_Unorm  = 141,
	BC6H_Float = 143,
	BC7_sRGB   = 146,
}

Error :: enum {
	None,
	Corrupt,
	Unsupported,
}

Texture :: struct {
	format:        Format,
	width, height: u32,
	layers:        u32,
	// Largest first, in one allocation starting at `levels[0]`. Each has every layer.
	levels:        [][]byte,
}

@(private)
Header :: struct #packed {
	identifier:        [12]u8,
	format:            u32le,
	type_size:         u32le,
	width, height:     u32le,
	depth:             u32le,
	layers:            u32le,
	faces:             u32le,
	levels:            u32le,
	supercompression:  u32le,
	descriptors:       [4]u32le,
	supercompression_data: [2]u64le,
}

@(private)
Level :: struct #packed {
	offset, length, uncompressed: u64le,
}

@(private)
ZSTANDARD :: 2

@(private, rodata)
IDENTIFIER := [12]u8{0xAB, 'K', 'T', 'X', ' ', '2', '0', 0xBB, '\r', '\n', 0x1A, '\n'}

BLOCK_BYTES :: 16

@(require_results)
blocks :: proc "contextless" (texels: u32) -> u32 {
	return (texels + 3) / 4
}

// Extent of mip `level` along an axis of `texels`.
@(require_results)
mip_extent :: proc "contextless" (texels: u32, level: int) -> u32 {
	return max(1, texels >> uint(level))
}

@(require_results)
read :: proc(file: []byte, allocator := context.allocator) -> (texture: Texture, err: Error) {
	if len(file) < size_of(Header) {
		return {}, .Corrupt
	}
	header := (^Header)(raw_data(file))^
	if header.identifier != IDENTIFIER {
		return {}, .Corrupt
	}
	format := Format(header.format)
	switch format {
	case .BC5_Unorm, .BC6H_Float, .BC7_sRGB:
	case:
		return {}, .Unsupported
	}
	if header.supercompression != ZSTANDARD || header.depth != 0 || header.layers > 256 || header.faces != 1 {
		return {}, .Unsupported
	}
	count := int(header.levels)
	index_end := size_of(Header) + count * size_of(Level)
	if count < 1 || count > 16 || header.width - 1 >= 1 << 15 || header.height - 1 >= 1 << 15 || index_end > len(file) {
		return {}, .Corrupt
	}
	index := slice.reinterpret([]Level, file[size_of(Header):index_end])

	texture = {format = format, width = u32(header.width), height = u32(header.height), layers = max(1, u32(header.layers))}
	total := 0
	for level, i in index {
		size := level_size(texture, i)
		if u64(level.uncompressed) != u64(size) {
			return {}, .Corrupt
		}
		total += size
	}
	data := make([]byte, total, allocator)
	texture.levels = make([][]byte, count, allocator)
	rest := data
	defer if err != .None {
		delete(data, allocator)
		delete(texture.levels, allocator)
		texture = {}
	}
	for level, i in index {
		size := level_size(texture, i)
		texture.levels[i] = rest[:size]
		rest = rest[size:]
		start, length := u64(level.offset), u64(level.length)
		if start > u64(len(file)) || length > u64(len(file)) - start {
			return texture, .Corrupt
		}
		written, problem := zstd.decode(texture.levels[i], file[start:][:length], allocator)
		if problem != .None || written != size {
			return texture, .Corrupt
		}
	}
	return
}

destroy :: proc(texture: Texture, allocator := context.allocator) {
	if len(texture.levels) > 0 {
		free(raw_data(texture.levels[0]), allocator)
	}
	delete(texture.levels, allocator)
}

@(private, require_results)
level_size :: proc "contextless" (t: Texture, level: int) -> int {
	return int(blocks(mip_extent(t.width, level)) * blocks(mip_extent(t.height, level)) * t.layers * BLOCK_BYTES)
}
