#+build !js
package ktx2

import "core:testing"

@(private = "file")
BALLAST := #load("../../public/textures/ballast.ktx2")

@(test)
reads_every_mip :: proc(t: ^testing.T) {
	texture, err := read(BALLAST)
	defer destroy(texture)
	testing.expect_value(t, err, Error.None)
	testing.expect_value(t, texture.format, Format.BC7_sRGB)
	testing.expect_value(t, texture.width, 1024)
	testing.expect_value(t, texture.height, 1024)
	testing.expect_value(t, len(texture.levels), 11)
	testing.expect_value(t, len(texture.levels[0]), 1024 * 1024)
	testing.expect_value(t, len(texture.levels[10]), BLOCK_BYTES)
}

@(test)
rejects_a_truncated_file :: proc(t: ^testing.T) {
	for size in ([?]int{0, 40, 100, 400, len(BALLAST) / 2}) {
		_, err := read(BALLAST[:size])
		testing.expect_value(t, err, Error.Corrupt)
	}
}
