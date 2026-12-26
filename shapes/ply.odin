package shapes

import "base:intrinsics"
import "core:math"
import "core:math/linalg"
import "core:strconv"
import "core:strings"

// What a file holds: splats, or a mesh. Points become small round splats.
Shape :: struct {
	splats:         []Splat,
	vertices:       []Vertex,
	indices:        []u32,
	low, high:      [3]f32, // Around all but a few strays, once it stands.
	is_upside_down: bool, // Trained splats have y pointing down, as the cameras they come from.
}

Problem :: enum {
	None,
	Not_Ply,
	Unsupported, // The header is broken or has a type that PLY does not know.
	Cut_Short,
	Bad_Index, // A face has a corner that is not there.
	Empty,
	Too_Large,
}

@(rodata)
problem_texts := [Problem]string {
	.None        = "",
	.Not_Ply     = "This is not a PLY file",
	.Unsupported = "The header is not understood",
	.Cut_Short   = "The file ends too early",
	.Bad_Index   = "A face has a corner that is not there",
	.Empty       = "There are no points",
	.Too_Large   = "There are too many points or triangles",
}

MOST_POINTS :: 2_000_000
MOST_INDICES :: 3 * 4_000_000

shape_destroy :: proc(shape: ^Shape, allocator := context.allocator) {
	delete(shape.splats, allocator)
	delete(shape.vertices, allocator)
	delete(shape.indices, allocator)
	shape^ = {}
}

@(private)
Number :: enum {
	I8,
	U8,
	I16,
	U16,
	I32,
	U32,
	F32,
	F64,
}

@(private)
Format :: enum {
	Text,
	Little,
	Big,
}

// What a property of a point is for, by the names that scanners, Blender and the trainers of
// splats give them.
@(private)
Role :: enum {
	None,
	X, Y, Z,
	Nx, Ny, Nz,
	Red, Green, Blue,
	Dc_0, Dc_1, Dc_2, // Color without a direction, as the first spherical harmonic.
	Opacity, // Before the sigmoid.
	Scale_0, Scale_1, Scale_2, // Logarithms.
	Rot_0, Rot_1, Rot_2, Rot_3, // A quaternion, the real part first.
}

@(private, rodata)
role_names := [Role]string {
	.None = "",
	.X = "x", .Y = "y", .Z = "z",
	.Nx = "nx", .Ny = "ny", .Nz = "nz",
	.Red = "red", .Green = "green", .Blue = "blue",
	.Dc_0 = "f_dc_0", .Dc_1 = "f_dc_1", .Dc_2 = "f_dc_2",
	.Opacity = "opacity",
	.Scale_0 = "scale_0", .Scale_1 = "scale_1", .Scale_2 = "scale_2",
	.Rot_0 = "rot_0", .Rot_1 = "rot_1", .Rot_2 = "rot_2", .Rot_3 = "rot_3",
}

@(private)
Roles :: bit_set[Role]
@(private)
SPLAT :: Roles{.Dc_0, .Dc_1, .Dc_2, .Opacity, .Scale_0, .Scale_1, .Scale_2, .Rot_0, .Rot_1, .Rot_2, .Rot_3}

@(private)
Property :: struct {
	role:       Role,
	type:       Number,
	count_type: Maybe(Number), // Of a list.
	is_corners: bool,
}

@(private)
Element :: struct {
	name:       string,
	count:      int,
	properties: [dynamic]Property,
}

@(private)
Reader :: struct {
	rest:   []byte,
	format: Format,
}

// Read a PLY file, with memory for the result from `allocator`.
@(require_results)
read_ply :: proc(file: []byte, allocator := context.allocator) -> (shape: Shape, problem: Problem) {
	r: Reader
	elements: [dynamic]Element
	elements.allocator = context.temp_allocator
	r = read_header(file, &elements) or_return

	points: [][Role]f32
	defer delete(points, allocator)
	roles: Roles
	indices := make([dynamic]u32, allocator)
	defer if problem != .None {
		delete(indices)
	}
	for element in elements {
		is_points := element.name == "vertex"
		if is_points {
			if element.count > MOST_POINTS {
				return {}, .Too_Large
			}
			// Each number takes a byte at least, so a wrong count does not ask for memory.
			if element.count > len(r.rest) {
				return {}, .Cut_Short
			}
			delete(points, allocator)
			points = make([][Role]f32, element.count, allocator)
			for property in element.properties {
				roles += {property.role}
			}
		}
		if len(element.properties) == 0 {
			continue
		}
		for i in 0 ..< element.count {
			for property in element.properties {
				count := 1
				if type, is_list := property.count_type.?; is_list {
					count = int(next(&r, type) or_return)
				}
				first, before: u32
				for j in 0 ..< count {
					value := next(&r, property.type) or_return
					if is_points {
						points[i][property.role] = f32(value)
					} else if property.is_corners {
						if value < 0 || value > f64(max(u32)) {
							return {}, .Bad_Index
						}
						corner := u32(value)
						// Fans out from the first corner.
						if j == 0 {
							first = corner
						} else if j > 1 {
							append(&indices, first, before, corner)
						}
						before = corner
					}
				}
			}
			if len(indices) > MOST_INDICES {
				return {}, .Too_Large
			}
		}
	}
	if len(points) == 0 || !(roles >= {.X, .Y, .Z}) {
		return {}, .Empty
	}
	for index in indices {
		if int(index) >= len(points) {
			return {}, .Bad_Index
		}
	}
	switch {
	case len(indices) > 0:
		shape.vertices = make([]Vertex, len(points), allocator)
		shape.indices = indices[:]
		for p, i in points {
			shape.vertices[i] = {
				position = {p[.X], p[.Y], p[.Z]},
				normal   = linalg.normalize0([3]f32{p[.Nx], p[.Ny], p[.Nz]}),
				color    = point_color(p, roles),
			}
		}
		if !(roles >= {.Nx, .Ny, .Nz}) {
			smooth_normals(shape.vertices, shape.indices)
		}
		return
	case roles >= SPLAT:
		shape.splats = make([]Splat, len(points), allocator)
		for p, i in points {
			shape.splats[i] = trained_splat(p)
		}
		shape.is_upside_down = true
	case:
		shape.splats = make([]Splat, len(points), allocator)
		low, high: [3]f32 = math.INF_F32, math.NEG_INF_F32
		for p in points {
			at := [3]f32{p[.X], p[.Y], p[.Z]}
			low, high = linalg.min(low, at), linalg.max(high, at)
		}
		// Most scans are of surfaces, so this is about how far the points are apart.
		apart := linalg.length(high - low) / math.sqrt(f32(len(points)))
		for p, i in points {
			shape.splats[i] = {
				center   = {p[.X], p[.Y], p[.Z]},
				color    = point_color(p, roles),
				variance = apart * apart * 0.25,
				opacity  = 0.95,
			}
		}
	}
	delete(indices)
	return
}

// As trained: with the logarithm of its size, the logit of its opacity and a rotation.
@(private, require_results)
trained_splat :: proc(p: [Role]f32) -> Splat {
	FLAT :: 0.28209479177387814 // The first spherical harmonic.
	turn := linalg.matrix3_from_quaternion(linalg.normalize0(quaternion(
		w = p[.Rot_0], x = p[.Rot_1], y = p[.Rot_2], z = p[.Rot_3],
	)))
	size := linalg.exp([3]f32{p[.Scale_0], p[.Scale_1], p[.Scale_2]})
	spread := turn * linalg.matrix3_scale(size * size) * linalg.transpose(turn)
	return {
		center     = {p[.X], p[.Y], p[.Z]},
		color      = pack_color([3]f32{p[.Dc_0], p[.Dc_1], p[.Dc_2]} * FLAT + 0.5),
		variance   = {spread[0, 0], spread[1, 1], spread[2, 2]},
		opacity    = 1 / (1 + math.exp(-p[.Opacity])),
		covariance = {spread[0, 1], spread[0, 2], spread[1, 2]},
	}
}

@(private, require_results)
point_color :: proc(p: [Role]f32, roles: Roles) -> u32 {
	if !(roles >= {.Red, .Green, .Blue}) {
		return 0xb8b8b8
	}
	return pack_color([3]f32{p[.Red], p[.Green], p[.Blue]} / 255)
}

@(require_results)
pack_color :: proc(color: [3]f32) -> u32 {
	c := linalg.array_cast(linalg.clamp(color, 0, 1) * 255 + 0.5, u32)
	return c.r | c.g << 8 | c.b << 16
}

// Average of the faces around each vertex, by their area.
smooth_normals :: proc(vertices: []Vertex, indices: []u32) {
	for i := 0; i < len(indices); i += 3 {
		a, b, c := &vertices[indices[i]], &vertices[indices[i + 1]], &vertices[indices[i + 2]]
		area := linalg.cross(b.position - a.position, c.position - a.position)
		a.normal += area
		b.normal += area
		c.normal += area
	}
	for &v in vertices {
		v.normal = linalg.normalize0(v.normal)
	}
}

@(private, require_results)
read_header :: proc(file: []byte, elements: ^[dynamic]Element) -> (r: Reader, problem: Problem) {
	END :: "end_header"
	text := string(file)
	if !strings.has_prefix(text, "ply") {
		return {}, .Not_Ply
	}
	has_format: bool
	for line in strings.split_lines_iterator(&text) {
		words := strings.fields(line, context.temp_allocator)
		if len(words) == 0 {
			continue
		}
		switch words[0] {
		case "format":
			if len(words) < 2 {
				return {}, .Unsupported
			}
			switch words[1] {
			case "ascii":
				r.format = .Text
			case "binary_little_endian":
				r.format = .Little
			case "binary_big_endian":
				r.format = .Big
			case:
				return {}, .Unsupported
			}
			has_format = true
		case "element":
			if len(words) < 3 {
				return {}, .Unsupported
			}
			count, ok := strconv.parse_int(words[2], 10)
			if !ok || count < 0 {
				return {}, .Unsupported
			}
			append(elements, Element{name = words[1], count = count, properties = make([dynamic]Property, context.temp_allocator)})
		case "property":
			if len(words) < 3 || len(elements) == 0 {
				return {}, .Unsupported
			}
			element := &elements[len(elements) - 1]
			property: Property
			name := words[len(words) - 1]
			if words[1] == "list" {
				if len(words) < 5 {
					return {}, .Unsupported
				}
				property.count_type = number_type(words[2]) or_return
				property.type = number_type(words[3]) or_return
				property.is_corners = element.name == "face" && (name == "vertex_indices" || name == "vertex_index")
			} else {
				property.type = number_type(words[1]) or_return
				for role_name, role in role_names {
					if role_name == name {
						property.role = role
					}
				}
			}
			append(&element.properties, property)
		case END:
			if !has_format {
				return {}, .Unsupported
			}
			r.rest = transmute([]byte)text
			return
		}
	}
	return {}, .Cut_Short
}

@(private, require_results)
number_type :: proc(name: string) -> (Number, Problem) {
	switch name {
	case "char", "int8":
		return .I8, .None
	case "uchar", "uint8":
		return .U8, .None
	case "short", "int16":
		return .I16, .None
	case "ushort", "uint16":
		return .U16, .None
	case "int", "int32":
		return .I32, .None
	case "uint", "uint32":
		return .U32, .None
	case "float", "float32":
		return .F32, .None
	case "double", "float64":
		return .F64, .None
	}
	return nil, .Unsupported
}

@(private, require_results)
next :: proc(r: ^Reader, type: Number) -> (value: f64, problem: Problem) {
	if r.format == .Text {
		text := strings.trim_left_space(string(r.rest))
		end := strings.index_any(text, " \t\r\n")
		if end < 0 {
			end = len(text)
		}
		number, ok := strconv.parse_f64(text[:end])
		r.rest = transmute([]byte)text[end:]
		return number, .None if ok else .Cut_Short
	}
	SIZES := [Number]int{.I8 = 1, .U8 = 1, .I16 = 2, .U16 = 2, .I32 = 4, .U32 = 4, .F32 = 4, .F64 = 8}
	size := SIZES[type]
	if len(r.rest) < size {
		return 0, .Cut_Short
	}
	at := raw_data(r.rest)
	r.rest = r.rest[size:]
	is_big := r.format == .Big
	switch type {
	case .I8:
		value = f64(i8(at[0]))
	case .U8:
		value = f64(at[0])
	case .I16:
		value = load(at, i16le, i16be, is_big)
	case .U16:
		value = load(at, u16le, u16be, is_big)
	case .I32:
		value = load(at, i32le, i32be, is_big)
	case .U32:
		value = load(at, u32le, u32be, is_big)
	case .F32:
		value = load(at, f32le, f32be, is_big)
	case .F64:
		value = load(at, f64le, f64be, is_big)
	}
	return
}

@(private, require_results)
load :: proc "contextless" (at: [^]byte, $Little, $Big: typeid, is_big: bool) -> f64 {
	if is_big {
		return f64(intrinsics.unaligned_load((^Big)(at)))
	}
	return f64(intrinsics.unaligned_load((^Little)(at)))
}
