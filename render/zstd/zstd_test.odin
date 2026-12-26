#+build !js
package zstd

import "core:testing"

// TypeScript source compressed by libzstd at level 19 with a content checksum,
// so decoding it without an error proves every byte.
@(private = "file")
SOURCE := #load("testdata/source.zst")
@(private = "file")
SOURCE_SIZE :: 19699

@(test)
decodes_a_checksummed_frame :: proc(t: ^testing.T) {
	output := make([]byte, SOURCE_SIZE)
	defer delete(output)
	written, err := decode(output, SOURCE)
	testing.expect_value(t, err, Error.None)
	testing.expect_value(t, written, SOURCE_SIZE)
}

@(test)
rejects_damaged_frames :: proc(t: ^testing.T) {
	output := make([]byte, SOURCE_SIZE)
	defer delete(output)
	damaged := make([]byte, len(SOURCE))
	defer delete(damaged)
	copy(damaged, SOURCE)
	for size := 0; size < len(SOURCE); size += 97 {
		_, err := decode(output, SOURCE[:size])
		testing.expectf(t, err != .None, "accepted the first %d bytes", size)
		// Skip the header, where a changed bit can mean the same thing.
		if size > 8 {
			damaged[size] ~= 0x10
			_, err = decode(output, damaged)
			testing.expectf(t, err != .None, "accepted a flipped bit in byte %d", size)
			damaged[size] = SOURCE[size]
		}
	}
	_, err := decode(output[1:], SOURCE)
	testing.expect_value(t, err, Error.Output_Too_Small)
}
