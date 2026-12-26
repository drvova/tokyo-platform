package zstd

import "core:math/bits"

@(private)
MAX_FSE_LOG :: 9

@(private)
MAX_OFFSET_CODE :: 30 // Keeps offsets within a 32-bit int.

// From a state, emit `symbol` and move to `base` plus the next `bits` bits.
@(private)
FSE_Cell :: struct {
	base:   u16,
	symbol: u8,
	bits:   u8,
}

@(private)
FSE :: struct {
	cells: [1 << MAX_FSE_LOG]FSE_Cell,
	log:   uint,
	ready: bool,
}

@(private)
Length_Code :: struct {
	base: u32,
	bits: u8,
}

@(private, rodata)
LITERAL_LENGTHS := [36]Length_Code {
	{0, 0}, {1, 0}, {2, 0}, {3, 0}, {4, 0}, {5, 0}, {6, 0}, {7, 0},
	{8, 0}, {9, 0}, {10, 0}, {11, 0}, {12, 0}, {13, 0}, {14, 0}, {15, 0},
	{16, 1}, {18, 1}, {20, 1}, {22, 1}, {24, 2}, {28, 2}, {32, 3}, {40, 3},
	{48, 4}, {64, 6}, {128, 7}, {256, 8}, {512, 9}, {1024, 10}, {2048, 11}, {4096, 12},
	{8192, 13}, {16384, 14}, {32768, 15}, {65536, 16},
}

@(private, rodata)
MATCH_LENGTHS := [53]Length_Code {
	{3, 0}, {4, 0}, {5, 0}, {6, 0}, {7, 0}, {8, 0}, {9, 0}, {10, 0},
	{11, 0}, {12, 0}, {13, 0}, {14, 0}, {15, 0}, {16, 0}, {17, 0}, {18, 0},
	{19, 0}, {20, 0}, {21, 0}, {22, 0}, {23, 0}, {24, 0}, {25, 0}, {26, 0},
	{27, 0}, {28, 0}, {29, 0}, {30, 0}, {31, 0}, {32, 0}, {33, 0}, {34, 0},
	{35, 1}, {37, 1}, {39, 1}, {41, 1}, {43, 2}, {47, 2}, {51, 3}, {59, 3},
	{67, 4}, {83, 4}, {99, 5}, {131, 7}, {259, 8}, {515, 9}, {1027, 10}, {2051, 11},
	{4099, 12}, {8195, 13}, {16387, 14}, {32771, 15}, {65539, 16},
}

@(private, rodata)
LITERAL_DEFAULT := [36]i16 {
	4, 3, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 1, 1, 1, 2, 2,
	2, 2, 2, 2, 2, 2, 2, 3, 2, 1, 1, 1, 1, 1, -1, -1, -1, -1,
}

@(private, rodata)
OFFSET_DEFAULT := [29]i16 {
	1, 1, 1, 1, 1, 1, 2, 2, 2, 1, 1, 1, 1, 1, 1,
	1, 1, 1, 1, 1, 1, 1, 1, 1, -1, -1, -1, -1, -1,
}

@(private, rodata)
MATCH_DEFAULT := [53]i16 {
	1, 4, 3, 2, 2, 2, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1,
	1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
	1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1, -1, -1, -1, -1, -1, -1,
}

@(private, require_results)
count_leading_zeros :: proc "contextless" (v: byte) -> u8 {
	return bits.count_leading_zeros(v)
}

// Position of the highest set bit.
@(private, require_results)
log2 :: proc "contextless" (v: int) -> uint {
	return uint(bits.log2(uint(v)))
}

// Set up one sequence table according to its two-bit mode.
@(private, require_results)
read_table :: proc(
	table: ^FSE, input: ^Reader, mode: u64, default: []i16, default_log, max_log: uint, symbols: int,
) -> Error {
	switch mode {
	case 0:
		build_fse(table, default, default_log)
	case 1:
		symbol := take(input, 1) or_return
		if int(symbol[0]) >= symbols {
			return .Corrupt
		}
		table.cells[0] = {symbol = symbol[0]}
		table.log = 0
		table.ready = true
	case 2:
		counts: [256]i16
		used, log := read_counts(counts[:symbols], input, max_log) or_return
		build_fse(table, counts[:used], log)
	case 3:
		if !table.ready {
			return .Corrupt
		}
	}
	return .None
}

// Symbol probabilities out of `1 << log`, where -1 is "less than one".
@(private, require_results)
read_counts :: proc(counts: []i16, input: ^Reader, max_log: uint) -> (used: int, log: uint, err: Error) {
	data := input.data
	at := 0
	// Bits are read forwards here. Past the end they are zero.
	peek :: proc "contextless" (data: []byte, at: int, n: uint) -> int {
		word: u32
		first := at >> 3
		for i in 0 ..< 4 {
			if first + i < len(data) {
				word |= u32(data[first + i]) << uint(i * 8)
			}
		}
		return int(word >> uint(at & 7) & (1 << n - 1))
	}

	log = uint(peek(data, 0, 4)) + 5
	at = 4
	if log > max_log {
		return 0, 0, .Corrupt
	}
	remaining := 1 << log
	for remaining > 0 {
		if used >= len(counts) {
			return 0, 0, .Corrupt
		}
		// Values below `short` fit in one bit less.
		width := log2(remaining + 1) + 1
		value := peek(data, at, width)
		low := 1 << (width - 1) - 1
		short := 1 << width - 1 - (remaining + 1)
		if value & low < short {
			value &= low
			at += int(width) - 1
		} else {
			if value > low {
				value -= short
			}
			at += int(width)
		}
		count := value - 1
		counts[used] = i16(count)
		used += 1
		remaining -= abs(count)
		if count == 0 {
			// Two-bit counts of further zeros, continued by a full one.
			for {
				zeros := peek(data, at, 2)
				at += 2
				used += zeros
				if zeros < 3 {
					break
				}
			}
		}
	}
	if remaining < 0 || used > len(counts) {
		return 0, 0, .Corrupt
	}
	_ = take(input, (at + 7) >> 3) or_return
	return
}

@(private)
build_fse :: proc(table: ^FSE, counts: []i16, log: uint) {
	size := 1 << log
	next: [256]u16
	// Rare symbols take one cell each at the end.
	top := size
	for count, symbol in counts {
		if count == -1 {
			top -= 1
			table.cells[top].symbol = u8(symbol)
			next[symbol] = 1
		} else {
			next[symbol] = u16(count)
		}
	}
	step := size >> 1 + size >> 3 + 3
	at := 0
	for count, symbol in counts {
		for _ in 0 ..< count {
			table.cells[at].symbol = u8(symbol)
			for {
				at = (at + step) & (size - 1)
				if at < top {
					break
				}
			}
		}
	}
	for &cell in table.cells[:size] {
		state := next[cell.symbol]
		next[cell.symbol] += 1
		width := log - log2(int(state))
		cell.bits = u8(width)
		cell.base = state << width - u16(size)
	}
	table.log = log
	table.ready = true
}

@(private)
Huffman_Cell :: struct {
	symbol, bits: u8,
}

// Indexed by the next `log` bits.
@(private)
Huffman :: struct {
	cells: [1 << MAX_HUFFMAN_LOG]Huffman_Cell,
	log:   uint,
}

@(private, require_results)
read_huffman :: proc(table: ^Huffman, input: ^Reader) -> Error {
	weights: [256]u8
	count: int
	header := int(read_le(input, 1) or_return)
	if header >= 128 {
		count = header - 127
		packed := take(input, (count + 1) / 2) or_return
		for i in 0 ..< count {
			weights[i] = packed[i / 2] >> (4 if i % 2 == 0 else 0) & 15
		}
	} else {
		count = read_weights(weights[:255], take(input, header) or_return) or_return
	}

	// The last weight is implied: it brings the total to a power of two.
	total := 0
	for weight in weights[:count] {
		if weight > MAX_HUFFMAN_LOG {
			return .Corrupt
		}
		total += 1 << weight >> 1
	}
	if total == 0 {
		return .Corrupt
	}
	log := log2(total) + 1
	rest := 1 << log - total
	if log > MAX_HUFFMAN_LOG || rest & (rest - 1) != 0 {
		return .Corrupt
	}
	weights[count] = u8(log2(rest) + 1)
	count += 1

	// Lower weights, which have longer codes, come first.
	at := 0
	for weight in 1 ..= u8(log) {
		cell := Huffman_Cell{bits = u8(log) + 1 - weight}
		for w, symbol in weights[:count] {
			if w != weight {
				continue
			}
			cell.symbol = u8(symbol)
			for &c in table.cells[at:][:1 << (weight - 1)] {
				c = cell
			}
			at += 1 << (weight - 1)
		}
	}
	table.log = log
	return .None
}

// Two interleaved states share the stream until it runs out.
@(private, require_results)
read_weights :: proc(weights: []u8, data: []byte) -> (count: int, err: Error) {
	input := Reader{data}
	counts: [MAX_HUFFMAN_LOG + 1]i16
	used, log := read_counts(counts[:], &input, 6) or_return
	table: FSE
	build_fse(&table, counts[:used], log)
	stream := bits_from_end(input.data) or_return
	states: [2]int
	for &state in states {
		state = int(read_bits(&stream, log))
	}
	if stream.left < 0 {
		return 0, .Corrupt
	}
	for turn := 0; ; turn ~= 1 {
		if count + 2 > len(weights) {
			return 0, .Corrupt
		}
		cell := table.cells[states[turn]]
		weights[count] = cell.symbol
		count += 1
		states[turn] = int(cell.base) + int(read_bits(&stream, uint(cell.bits)))
		if stream.left < 0 {
			weights[count] = table.cells[states[turn ~ 1]].symbol
			count += 1
			return
		}
	}
}

@(private, require_results)
huffman_decode :: proc(table: ^Huffman, dst, data: []byte) -> Error {
	stream := bits_from_end(data) or_return
	log := table.log
	#no_bounds_check for &b in dst {
		cell := table.cells[peek_bits(stream, log)]
		stream.left -= int(cell.bits)
		b = cell.symbol
	}
	return .None if stream.left == 0 else .Corrupt
}
