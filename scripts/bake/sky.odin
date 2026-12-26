package bake

import "core:bytes"
import "core:math"
import "core:strconv"
import "core:strings"

// A panorama of radiance, with the zenith in the first row.
Sky :: struct {
	size:   [2]int,
	texels: [][3]f32,
}

// Read a Radiance file with run-length encoded rows from the top, as those in
// texture-sources/ are.
@(require_results)
sky_read :: proc(file: []byte) -> (sky: Sky, ok: bool) {
	end := bytes.index(file, transmute([]byte)string("\n\n"))
	if end < 0 || !strings.has_prefix(string(file), "#?") {
		return
	}
	strings.contains(string(file[:end]), "\nFORMAT=32-bit_rle_rgbe") or_return
	data := file[end + 2:]
	end = bytes.index_byte(data, '\n')
	if end < 0 {
		return
	}
	words := strings.fields(string(data[:end]))
	defer delete(words)
	if len(words) != 4 || words[0] != "-Y" || words[2] != "+X" {
		return
	}
	sky.size = {strconv.parse_int(words[3]) or_return, strconv.parse_int(words[1]) or_return}
	data = data[end + 1:]
	if sky.size.x < 8 || sky.size.x > 0x7fff || sky.size.y < 1 {
		return // Such rows are not run-length encoded.
	}

	texels := make([][3]f32, sky.size.x * sky.size.y)
	defer if !ok {
		delete(texels)
	}
	row := make([]byte, sky.size.x * 4) // Red, green, blue and exponents, one after another.
	defer delete(row)
	for y in 0 ..< sky.size.y {
		if len(data) < 4 || data[0] != 2 || data[1] != 2 || int(data[2]) << 8 | int(data[3]) != sky.size.x {
			return
		}
		data = data[4:]
		for at := 0; at < len(row); {
			if len(data) < 2 {
				return
			}
			count := int(data[0])
			is_run := count > 128
			if is_run {
				count -= 128
			}
			used := 2 if is_run else 1 + count
			if count == 0 || at + count > len(row) || used > len(data) {
				return
			}
			if is_run {
				for &value in row[at:][:count] {
					value = data[1]
				}
			} else {
				copy(row[at:], data[1:used])
			}
			at += count
			data = data[used:]
		}
		w := sky.size.x
		for &texel, x in texels[y * w:][:w] {
			scale := math.ldexp(f32(1), int(row[3 * w + x]) - 128) / 255
			texel = {f32(row[x]), f32(row[w + x]), f32(row[2 * w + x])} * scale
		}
	}
	sky.texels = texels
	return sky, true
}

// `turn` goes around the horizon once, and `rise` from 0 at the nadir to 1 at the zenith.
@(require_results)
sky_sample :: proc "contextless" (sky: Sky, turn, rise: f32) -> [3]f32 {
	at := [2]f32{turn - math.floor(turn), 1 - rise} * {f32(sky.size.x), f32(sky.size.y)} - .5
	corner := [2]f32{math.floor(at.x), math.floor(at.y)}
	share := at - corner
	x, y := int(corner.x), int(corner.y)
	texel :: proc "contextless" (sky: Sky, x, y: int) -> [3]f32 {
		return sky.texels[clamp(y, 0, sky.size.y - 1) * sky.size.x + x %% sky.size.x]
	}
	return math.lerp(
		math.lerp(texel(sky, x, y), texel(sky, x + 1, y), share.x),
		math.lerp(texel(sky, x, y + 1), texel(sky, x + 1, y + 1), share.x),
		share.y,
	)
}
