package model

import "core:math"
import "core:math/linalg"

// Letters that stand out of what they are printed on. scripts/kit.js made them from two open fonts,
// one em high and with their origin on the left end of the line that they stand on. art/ paints the
// same outlines below them, so that signs look the same whatever fonts a visitor has.

Letter :: struct {
	using geometry: Geometry, // Without UVs.
	advance:        f64,      // To the next letter.
	outlines:       [][][2]f64, // Around the front. The holes turn the other way.
}

// Where a letter is in a picture.
Print :: struct {
	letter: ^Letter,
	at:     [2]f64, // The origin, in pixels from the top left.
	em:     [2]f64, // How wide and high an em is, in pixels.
}

@(private="file")
Letter_Key :: struct {
	serif:     bool,
	character: rune,
}

@(private="file")
letters: map[Letter_Key]^Letter

// Not every character has one.
@(require_results)
find_letter :: proc(character: rune, serif: bool) -> (letter: ^Letter, ok: bool) {
	_ = carving(.Stone_1) // Reads the letters along with the rest.
	return letters[{serif, character}]
}

// As scripts/kit.js writes them.
@(private="file")
Packed_Vertex :: struct {
	position: [3]i16, // In 16384ths.
	normal:   [2]i8,  // Of its x and y, in 127ths. z is never negative.
}

@(private)
read_letters :: proc(words: []u32) {
	words := words
	count := take(&words, u32, 1)[0]
	for _ in 0 ..< count {
		Head :: struct {
			serif:             b32,
			character:         rune,
			advance:           f32,
			vertices, corners: u32,
		}
		head := take(&words, Head, 1)[0]
		letter := new(Letter)
		letter.advance = f64(head.advance)
		letter.positions = make([][3]f32, head.vertices)
		letter.normals = make([][3]f32, head.vertices)
		for vertex, i in take(&words, Packed_Vertex, int(head.vertices)) {
			for x, axis in vertex.position {
				letter.positions[i][axis] = f32(x) / 16384
			}
			n := [2]f32{f32(vertex.normal.x), f32(vertex.normal.y)} / 127
			letter.normals[i] = {n.x, n.y, math.sqrt(max(1 - linalg.dot(n, n), 0))}
		}
		letter.indices = make([]u32, head.corners)
		for index, i in take(&words, u16, int(head.corners)) {
			letter.indices[i] = u32(index)
		}
		letter.outlines = trace_front(letter)
		letters[{bool(head.serif), head.character}] = letter
	}
	assert(len(words) == 0, "scripts/kit.js saved something else")
}

// The edges that only one triangle of the front has, joined to loops.
@(private="file", require_results)
trace_front :: proc(letter: ^Letter) -> [][][2]f64 {
	Edge :: [2]u32
	edges := make(map[Edge]bool, context.temp_allocator)
	order := make([dynamic]Edge, context.temp_allocator)
	for i := 0; i < len(letter.indices); i += 3 {
		corners := [3]u32{letter.indices[i], letter.indices[i + 1], letter.indices[i + 2]}
		if letter.normals[corners[0]].z < .999 || letter.normals[corners[1]].z < .999 || letter.normals[corners[2]].z < .999 {
			continue
		}
		for from, k in corners {
			to := corners[(k + 1) % 3]
			if (Edge{to, from}) in edges {
				edges[{to, from}] = false
			} else {
				edges[{from, to}] = true
				append(&order, Edge{from, to})
			}
		}
	}
	next := make(map[u32]u32, context.temp_allocator)
	for edge in order {
		if edges[edge] {
			next[edge[0]] = edge[1]
		}
	}
	outlines: [dynamic][][2]f64
	for edge in order {
		if edge[0] not_in next {
			continue
		}
		loop: [dynamic][2]f64
		at := edge[0]
		for (at in next) {
			append(&loop, widen(letter.positions[at]).xy)
			_, at = delete_key(&next, at)
		}
		append(&outlines, loop[:])
	}
	return outlines[:]
}

@(private="file")
Raised_Key :: struct {
	picture:   Picture_Id,
	low, high: [2]f32,    // The part of the picture that shows.
	below:     ^Geometry, // Nil if it is flat.
}

@(private="file")
raised: map[Raised_Key]^Geometry

// Give the letters printed on a sheet, a panel or the front of a box their depth. They hang on it, so
// that they go where it goes and vanish with it.
@(private)
raise :: proc(sheet: ^Node, back := false) {
	material := sheet.finish.(^Material)
	picture := material.color_map.(Picture)
	prints := painter.prints(picture.id)
	if len(prints) == 0 {
		return
	}
	g := sheet.geometry
	low, high := ([2]f32)(1), ([2]f32)(0)
	for uv in g.uvs {
		low, high = linalg.min(low, uv), linalg.max(high, uv)
	}
	is_box := g.shape == .Box
	size := ([2]f64)(1) if is_box else g.size
	height := size.y * sheet.scale.y
	below := g if !is_box && len(g.positions) > 4 else nil
	key := Raised_Key{picture.id, low, high, below}
	if key not_in raised {
		raised[key] = cast_letters(prints, picture.size, low, high, below, height)
	}
	if raised[key] == nil {
		return
	}
	print := put(sheet, raised[key], material, 0)
	print.scale = {size.x, size.y, height / sheet.scale.z}
	if is_box {
		print.position.z = -.5 if back else .5
		print.angles.y = math.PI if back else 0
	}
}

// In a square with a side of 1 around the origin, that shows the part of a picture from `low` to `high`.
// Letters are as deep for their height as the square is high.
@(private="file", require_results)
cast_letters :: proc(prints: []Print, size: [2]i32, low, high: [2]f32, below: ^Geometry, height: f64) -> ^Geometry {
	low, high := [2]f64{f64(low.x), f64(low.y)}, [2]f64{f64(high.x), f64(high.y)}
	pixels := [2]f64{f64(size.x), f64(size.y)}
	m := new_mold()
	for print in prints {
		letter := print.letter
		em := print.em / pixels / (high - low)
		origin := ([2]f64{print.at.x, pixels.y - print.at.y} / pixels - low) / (high - low) - .5
		middle := origin + {letter.advance / 2, .38} * em
		if max(abs(middle.x), abs(middle.y)) > .5 {
			continue
		}
		base := 0.0
		if below != nil {
			for corner in ([?][2]f64{{0, 0}, {-.4, -.4}, {-.4, .4}, {.4, -.4}, {.4, .4}}) {
				base = max(base, height_at(below, middle + corner * em * {letter.advance, .9}) / height)
			}
		}
		first := len(m.positions)
		for position, i in letter.positions {
			p, n := widen(position), widen(letter.normals[i])
			at := [3]f64{origin.x, origin.y, base} + p * em.xyy
			// The sides show the paint next to them, not what is around the letter.
			INWARD :: .03
			from := at.xy - n.xy * em * INWARD
			smooth_vertex(&m, at, linalg.normalize(n / em.xyy), low + (from + .5) * (high - low))
		}
		for index in letter.indices {
			append(&m.indices, u32(first) + index)
		}
	}
	return cast_mold(m) if len(m.positions) > 0 else nil
}

// How far a sheet stands out at a place of the square that it was made from.
@(private="file", require_results)
height_at :: proc(sheet: ^Geometry, place: [2]f64) -> f64 {
	p := place * sheet.size
	for i := 0; i < len(sheet.indices); i += 3 {
		a := widen(sheet.positions[sheet.indices[i]])
		b := widen(sheet.positions[sheet.indices[i + 1]])
		c := widen(sheet.positions[sheet.indices[i + 2]])
		whole := linalg.cross(b.xy - a.xy, c.xy - a.xy)
		v := linalg.cross(p - a.xy, c.xy - a.xy) / whole
		w := linalg.cross(b.xy - a.xy, p - a.xy) / whole
		if min(v, w) >= 0 && v + w <= 1 {
			return a.z + v * (b.z - a.z) + w * (c.z - a.z)
		}
	}
	return 0
}

@(private)
forget_letters :: proc() {
	letters, raised, reliefs = nil, nil, nil
}

@(private="file")
Relief_Key :: struct {
	carving: Carving,
	size:    [2]f64,
}

@(private="file")
reliefs: map[Relief_Key]^Geometry

// Like `sheet`, with a poster whose print stands out. It still counts as a plane for whoever tears it.
@(private)
relief :: proc(parent: ^Node, which: Carving, finish: ^Material, x, y, z, width, height: f64, yaw := 0.0, pitch := 0.0, roll := 0.0) -> ^Node {
	key := Relief_Key{which, {width, height}}
	if key not_in reliefs {
		g := new_clone(carving(which)^)
		g.shape, g.size = .Plane, key.size
		stretch := [3]f64{width, height, 1}
		g.positions = make([][3]f32, len(g.positions))
		g.normals = make([][3]f32, len(g.normals))
		for _, i in g.positions {
			g.positions[i] = narrow(widen(carving(which).positions[i]) * stretch)
			g.normals[i] = narrow(linalg.normalize(widen(carving(which).normals[i]) / stretch))
		}
		reliefs[key] = g
	}
	part := put(parent, reliefs[key], finish, {x, y, z}, {pitch, yaw, roll})
	part.yaws_first = true
	raise(part)
	return part
}
