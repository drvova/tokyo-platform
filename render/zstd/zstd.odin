/*
Zstandard frame decoder (RFC 8878), without dictionaries.

The whole frame is decoded into memory the caller has sized, so matches copy
straight from the output and no window buffer is needed.
*/
package zstd

import "core:encoding/endian"
import "core:hash/xxhash"

Error :: enum {
	None,
	// The input ends early or contradicts itself.
	Corrupt,
	// The frame needs a dictionary.
	Unsupported,
	// The frame holds more than the output.
	Output_Too_Small,
	Wrong_Checksum,
}

MAGIC           :: 0xFD2FB528
MAX_BLOCK       :: 128 * 1024
MAX_HUFFMAN_LOG :: 11

@(private)
Block_Kind :: enum u32 {
	Raw,
	RLE,
	Compressed,
	Reserved,
}

// Tables a block may reuse from the one before, and the recent offsets.
@(private)
Decoder :: struct {
	huffman:  Huffman,
	literal:  FSE,
	offset:   FSE,
	match:    FSE,
	recent:   [3]int,
	literals: [MAX_BLOCK]byte,
}

// Decode the frame at the start of `src`. Returns the number of bytes written.
@(require_results)
decode :: proc(dst, src: []byte, allocator := context.allocator) -> (written: int, err: Error) {
	input := Reader{src}
	magic := read_le(&input, 4) or_return
	if magic != MAGIC {
		return 0, .Corrupt
	}
	descriptor := read_le(&input, 1) or_return
	single_segment := descriptor & 0x20 != 0
	if descriptor & 0x08 != 0 {
		return 0, .Corrupt
	}
	if descriptor & 0x03 != 0 {
		return 0, .Unsupported
	}
	if !single_segment {
		_ = take(&input, 1) or_return // Window size, irrelevant to a flat output.
	}
	size_bytes := [4]int{1 if single_segment else 0, 2, 4, 8}[descriptor >> 6]
	if size_bytes > 0 {
		size := read_le(&input, size_bytes) or_return
		if size_bytes == 2 {
			size += 256
		}
		if size > u64(len(dst)) {
			return 0, .Output_Too_Small
		}
	}

	decoder := new(Decoder, allocator)
	defer free(decoder, allocator)
	decoder.recent = {1, 4, 8}
	for last := false; !last; {
		header := u32(read_le(&input, 3) or_return)
		last = header & 1 != 0
		size := int(header >> 3)
		switch Block_Kind(header >> 1 & 3) {
		case .Raw:
			block := take(&input, size) or_return
			if size > len(dst) - written {
				return written, .Output_Too_Small
			}
			copy(dst[written:], block)
			written += size
		case .RLE:
			value := take(&input, 1) or_return
			if size > len(dst) - written {
				return written, .Output_Too_Small
			}
			for &b in dst[written:][:size] {
				b = value[0]
			}
			written += size
		case .Compressed:
			block := take(&input, size) or_return
			written = decode_block(decoder, dst, written, block) or_return
		case .Reserved:
			return written, .Corrupt
		}
	}
	if descriptor & 0x04 != 0 {
		checksum := u32(read_le(&input, 4) or_return)
		if checksum != u32(xxhash.XXH64(dst[:written])) {
			return written, .Wrong_Checksum
		}
	}
	return
}

@(private, require_results)
decode_block :: proc(d: ^Decoder, dst: []byte, start: int, block: []byte) -> (written: int, err: Error) {
	written = start
	input := Reader{block}
	literals := decode_literals(d, &input) or_return

	count := int(read_le(&input, 1) or_return)
	switch {
	case count == 255: count = int(read_le(&input, 2) or_return) + 0x7F00
	case count >= 128: count = (count - 128) << 8 + int(read_le(&input, 1) or_return)
	}
	if count > 0 {
		modes := read_le(&input, 1) or_return
		read_table(&d.literal, &input, modes >> 6 & 3, LITERAL_DEFAULT[:], 6, 9, len(LITERAL_LENGTHS)) or_return
		read_table(&d.offset, &input, modes >> 4 & 3, OFFSET_DEFAULT[:], 5, 8, MAX_OFFSET_CODE + 1) or_return
		read_table(&d.match, &input, modes >> 2 & 3, MATCH_DEFAULT[:], 6, 9, len(MATCH_LENGTHS)) or_return

		bits := bits_from_end(input.data) or_return
		literal_state := int(read_bits(&bits, d.literal.log))
		offset_state := int(read_bits(&bits, d.offset.log))
		match_state := int(read_bits(&bits, d.match.log))
		for i in 0 ..< count {
			literal := d.literal.cells[literal_state]
			offset := d.offset.cells[offset_state]
			match := d.match.cells[match_state]

			offset_value := 1 << offset.symbol + int(read_bits(&bits, uint(offset.symbol)))
			match_code := MATCH_LENGTHS[match.symbol]
			match_length := int(match_code.base) + int(read_bits(&bits, uint(match_code.bits)))
			literal_code := LITERAL_LENGTHS[literal.symbol]
			literal_length := int(literal_code.base) + int(read_bits(&bits, uint(literal_code.bits)))
			if i + 1 < count {
				literal_state = int(literal.base) + int(read_bits(&bits, uint(literal.bits)))
				match_state = int(match.base) + int(read_bits(&bits, uint(match.bits)))
				offset_state = int(offset.base) + int(read_bits(&bits, uint(offset.bits)))
			}
			if bits.left < 0 {
				return written, .Corrupt
			}

			distance := resolve_offset(&d.recent, offset_value, literal_length == 0)
			if literal_length > len(literals) {
				return written, .Corrupt
			}
			if literal_length + match_length > len(dst) - written {
				return written, .Output_Too_Small
			}
			copy(dst[written:], literals[:literal_length])
			literals = literals[literal_length:]
			written += literal_length
			if distance <= 0 || distance > written {
				return written, .Corrupt
			}
			copy_match(dst[written - distance:], distance, match_length)
			written += match_length
		}
		if bits.left != 0 {
			return written, .Corrupt
		}
	} else if len(input.data) != 0 {
		return written, .Corrupt
	}
	if len(literals) > len(dst) - written {
		return written, .Output_Too_Small
	}
	written += copy(dst[written:], literals)
	return
}

// Values 1..3 name a recent offset, shifted by one after an empty literal run.
@(private, require_results)
resolve_offset :: proc "contextless" (recent: ^[3]int, value: int, no_literals: bool) -> (distance: int) {
	if value > 3 {
		distance = value - 3
		recent^ = {distance, recent[0], recent[1]}
		return
	}
	index := value - 1 + int(no_literals)
	if index == 0 {
		return recent[0]
	}
	distance = recent[index] if index < 3 else recent[0] - 1
	if index > 1 {
		recent[2] = recent[1]
	}
	recent[1] = recent[0]
	recent[0] = distance
	return
}

// The source may overlap the output, repeating its first `distance` bytes.
@(private)
copy_match :: proc "contextless" (from: []byte, distance, length: int) {
	if distance >= length {
		copy(from[distance:][:length], from[:length])
		return
	}
	#no_bounds_check for i in 0 ..< length {
		from[distance + i] = from[i]
	}
}

@(private, require_results)
decode_literals :: proc(d: ^Decoder, input: ^Reader) -> (literals: []byte, err: Error) {
	Kind :: enum {
		Raw,
		RLE,
		Compressed,
		Treeless,
	}
	if len(input.data) == 0 {
		return nil, .Corrupt
	}
	kind := Kind(input.data[0] & 3)
	format := input.data[0] >> 2 & 3
	if kind == .Raw || kind == .RLE {
		size: int
		switch format {
		case 0, 2: size = int(read_le(input, 1) or_return) >> 3
		case 1:    size = int(read_le(input, 2) or_return) >> 4
		case 3:    size = int(read_le(input, 3) or_return) >> 4
		}
		if size > MAX_BLOCK {
			return nil, .Corrupt
		}
		if kind == .Raw {
			return take(input, size)
		}
		value := take(input, 1) or_return
		literals = d.literals[:size]
		for &b in literals {
			b = value[0]
		}
		return
	}

	header_bytes := 3 if format < 2 else int(format) + 2
	size_bits := uint(10 if format < 2 else 4 * format + 6)
	header := (read_le(input, header_bytes) or_return) >> 4
	size := int(header & (1 << size_bits - 1))
	compressed := int(header >> size_bits)
	if size > MAX_BLOCK {
		return nil, .Corrupt
	}
	section := Reader{take(input, compressed) or_return}
	if kind == .Compressed {
		read_huffman(&d.huffman, &section) or_return
	} else if d.huffman.log == 0 {
		return nil, .Corrupt
	}
	literals = d.literals[:size]
	if format == 0 {
		huffman_decode(&d.huffman, literals, section.data) or_return
		return
	}
	// Four streams, all but the last with a stated length and an equal share.
	jumps: [3]int
	for &jump in jumps {
		jump = int(read_le(&section, 2) or_return)
	}
	share := (size + 3) / 4
	if share * 3 > size {
		return nil, .Corrupt
	}
	for jump, i in jumps {
		stream := take(&section, jump) or_return
		huffman_decode(&d.huffman, literals[share * i:][:share], stream) or_return
	}
	huffman_decode(&d.huffman, literals[share * 3:], section.data) or_return
	return
}

@(private)
Reader :: struct {
	data: []byte,
}

@(private, require_results)
take :: proc "contextless" (r: ^Reader, n: int) -> (bytes: []byte, err: Error) {
	if n > len(r.data) {
		return nil, .Corrupt
	}
	bytes = r.data[:n]
	r.data = r.data[n:]
	return
}

@(private, require_results)
read_le :: proc "contextless" (r: ^Reader, n: int) -> (value: u64, err: Error) {
	#reverse for b in take(r, n) or_return {
		value = value << 8 | u64(b)
	}
	return
}

// Entropy-coded streams are read backwards from a final marker bit.
@(private)
Bits :: struct {
	data: []byte,
	// Unread bits. Negative once more has been read than the stream holds.
	left: int,
}

@(private, require_results)
bits_from_end :: proc "contextless" (data: []byte) -> (bits: Bits, err: Error) {
	if len(data) == 0 || data[len(data) - 1] == 0 {
		return {}, .Corrupt
	}
	last := data[len(data) - 1]
	return {data, len(data) * 8 - 1 - int(count_leading_zeros(last))}, .None
}

// The next `n` bits, at most 56. Bits before the start of the stream are zero.
@(private, require_results)
peek_bits :: #force_inline proc "contextless" (b: Bits, n: uint) -> u64 {
	at := b.left - int(n)
	if at >= 0 {
		byte_at := at >> 3
		word: u64
		if byte_at + 8 <= len(b.data) {
			word = endian.unchecked_get_u64le(b.data[byte_at:])
		} else {
			#reverse for v in b.data[byte_at:] {
				word = word << 8 | u64(v)
			}
		}
		return word >> uint(at & 7) & (1 << n - 1)
	}
	if b.left <= 0 {
		return 0
	}
	return peek_bits_short(b, n)
}

@(private, require_results)
peek_bits_short :: #force_no_inline proc "contextless" (b: Bits, n: uint) -> (value: u64) {
	#reverse for v in b.data[:min(len(b.data), 8)] {
		value = value << 8 | u64(v)
	}
	value &= 1 << uint(b.left) - 1
	return value << (n - uint(b.left))
}

@(private, require_results)
read_bits :: #force_inline proc "contextless" (b: ^Bits, n: uint) -> u64 {
	value := peek_bits(b^, n)
	b.left -= int(n)
	return value
}
