#+build wasm32
package reader

import libc "vendor:libc-shim"

// Odin dev-2026-12's wasm strncpy overwrites byte zero when the source
// fills the destination. cgltf copies length-delimited JSON tokens this way.
// The station links this bounded, zero-padding implementation via --wrap.
@(require, linkage="strong", link_name="__wrap_strncpy")
copy_string :: proc "c" (dst, src: [^]byte, count: uint) -> [^]byte {
	i: uint
	for ; i < count && src[i] != 0; i += 1 {
		dst[i] = src[i]
	}
	for ; i < count; i += 1 {
		dst[i] = 0
	}
	return dst
}

// cgltf treats a null allocation for an empty array as out of memory.
// Keep the shim's allocator so the default cgltf free function matches.
@(private)
allocate_gltf :: proc "c" (_: rawptr, size: uint) -> rawptr {
	return libc.malloc(max(size, 1))
}
