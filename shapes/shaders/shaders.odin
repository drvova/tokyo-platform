/*
Writes shapes/kernels.odin in the languages of GPUs.

	odin run shapes/shaders -- shapes/kernels.odin shapes/generated

It understands what kernels.odin needs and nothing else. Anything that would mean something
different in one of the languages stops it, with the place in the source.
*/
package shaders

import "core:fmt"
import "core:odin/ast"
import "core:odin/parser"
import "core:odin/tokenizer"
import "core:os"
import "core:strings"

Target :: enum {
	WGSL, // WebGPU.
	GLSL, // OpenGL 3.3.
	GLSL_ES, // WebGL 2.
	HLSL, // Direct3D 11 and later.
	MSL, // Metal 2.
	TSL, // The nodes of Three.js.
}

Kind :: enum {
	None,
	Number, // Without a type yet.
	Bool,
	U32,
	F32,
	Vec2,
	Vec3,
	Vec4,
	Mat4,
	Struct,
}

Type :: struct {
	kind: Kind,
	name: string, // Of a struct.
}

Field :: struct {
	name: string, // "_" for padding.
	type: Type,
}

Struct :: struct {
	name:   string,
	fields: []Field,
}

Constant :: struct {
	name:  string,
	type:  Type,
	value: ^ast.Expr,
}

Kernel :: struct {
	name:   string,
	params: []Field,
	result: Type,
	body:   []^ast.Stmt,
}

// What a program draws, by the names of its two kernels. The first takes a u32 for the corner
// if its input is there once for each instance.
Program :: struct {
	name, vertex, fragment: string,
}

@(rodata)
programs := [?]Program {
	{"splat", "splat_vertex", "splat_fragment"},
	{"mesh", "mesh_vertex", "mesh_fragment"},
	{"triangle", "triangle_vertex", "mesh_fragment"},
}

UNIFORMS :: "View"

Module :: struct {
	structs:   [dynamic]Struct,
	constants: [dynamic]Constant,
	kernels:   [dynamic]Kernel,
}

// Words that one of the languages keeps for itself.
@(rodata)
reserved := [?]string {
	"attribute", "buffer", "centroid", "common", "constant", "device", "discard", "distance", "double",
	"filter", "fixed", "float", "fragment", "from", "function", "half", "in", "inout", "input", "int", "kernel", "let",
	"line", "linear", "main", "matrix", "mix", "new", "out", "output", "pass", "point", "precise", "read", "ref",
	"sample", "sampler", "self", "shared", "smooth", "static", "step", "target", "texture", "this", "thread",
	"triangle", "uint", "uniform", "using", "var", "varying", "vector", "vertex", "with", "write",
}

fail :: proc(at: tokenizer.Pos, message: string, args: ..any) -> ! {
	fmt.eprintf("%s(%d:%d) ", at.file, at.line, at.column)
	fmt.eprintfln(message, ..args)
	os.exit(1)
}

main :: proc() {
	if len(os.args) != 3 {
		fmt.eprintln("Usage: shaders <kernels.odin> <folder>")
		os.exit(1)
	}
	source, read_error := os.read_entire_file(os.args[1], context.allocator)
	if read_error != nil {
		fmt.eprintln("Cannot read", os.args[1], read_error)
		os.exit(1)
	}
	module := read_module(os.args[1], string(source))
	os.make_directory_all(os.args[2])
	for file in write_all(module) {
		path := fmt.tprintf("%s/%s", os.args[2], file.name)
		if error := os.write_entire_file(path, file.text); error != nil {
			fmt.eprintln("Cannot write", path, error)
			os.exit(1)
		}
	}
}

read_module :: proc(path, source: string) -> (m: Module) {
	file := ast.File{fullpath = path, src = source}
	p := parser.default_parser()
	if !parser.parse_file(&p, &file) {
		os.exit(1)
	}
	for statement in file.decls {
		decl, is_value := statement.derived_stmt.(^ast.Value_Decl)
		if !is_value {
			continue // Imports.
		}
		if len(decl.names) != 1 || len(decl.values) != 1 || decl.is_mutable {
			fail(decl.pos, "Only single constants, structs and procedures are known here")
		}
		name := name_of(decl.names[0])
		#partial switch value in decl.values[0].derived_expr {
		case ^ast.Struct_Type:
			append(&m.structs, Struct{name, read_fields(m, value.fields)})
		case ^ast.Proc_Lit:
			if value.type.results == nil || len(value.type.results.list) != 1 {
				fail(value.pos, "'%s' needs one result", name)
			}
			body, is_block := value.body.derived_stmt.(^ast.Block_Stmt)
			if !is_block {
				fail(value.pos, "'%s' has no body", name)
			}
			append(&m.kernels, Kernel{
				name   = name,
				params = read_fields(m, value.type.params),
				result = read_type(m, value.type.results.list[0].type),
				body   = body.stmts,
			})
		case:
			if decl.type == nil {
				fail(decl.pos, "'%s' needs a type", name)
			}
			append(&m.constants, Constant{name, read_type(m, decl.type), decl.values[0]})
		}
	}
	for s in m.structs {
		if s.name == UNIFORMS {
			check_uniforms(s)
		}
	}
	return
}

// Uniforms are laid out alike by std140, HLSL, Metal and Odin only if each vector is aligned
// and three floats have padding behind them.
check_uniforms :: proc(s: Struct) {
	offset := 0
	for f, i in s.fields {
		size, alignment := 0, 0
		#partial switch f.type.kind {
		case .F32, .U32:
			size, alignment = 4, 4
		case .Vec2:
			size, alignment = 8, 8
		case .Vec3:
			size, alignment = 12, 16
			fmt.assertf(
				i + 1 < len(s.fields) && s.fields[i + 1].name == "_" && s.fields[i + 1].type.kind == .F32,
				"'%s.%s' needs padding behind it", s.name, f.name,
			)
		case .Vec4:
			size, alignment = 16, 16
		case .Mat4:
			size, alignment = 64, 16
		case:
			fmt.panicf("'%s.%s' cannot be a uniform", s.name, f.name)
		}
		fmt.assertf(offset % alignment == 0, "'%s.%s' is not at a multiple of %d bytes", s.name, f.name, alignment)
		offset += size
	}
	fmt.assertf(offset % 16 == 0, "'%s' needs padding at its end", s.name)
}

read_fields :: proc(m: Module, list: ^ast.Field_List) -> []Field {
	fields: [dynamic]Field
	for field in list.list {
		type := read_type(m, field.type)
		for name in field.names {
			append(&fields, Field{name_of(name), type})
		}
	}
	return fields[:]
}

name_of :: proc(expr: ^ast.Expr) -> string {
	ident, ok := expr.derived_expr.(^ast.Ident)
	if !ok {
		fail(expr.pos, "Expected a name")
	}
	for word in reserved {
		if ident.name == word {
			fail(expr.pos, "'%s' means something in one of the shading languages", word)
		}
	}
	return ident.name
}

read_type :: proc(m: Module, expr: ^ast.Expr) -> Type {
	#partial switch e in expr.derived_expr {
	case ^ast.Ident:
		switch e.name {
		case "f32":
			return {kind = .F32}
		case "u32":
			return {kind = .U32}
		case "bool":
			return {kind = .Bool}
		}
		for s in m.structs {
			if s.name == e.name {
				return {.Struct, s.name}
			}
		}
	case ^ast.Array_Type:
		if e.len != nil && read_type(m, e.elem).kind == .F32 {
			if length, ok := e.len.derived_expr.(^ast.Basic_Lit); ok {
				switch length.tok.text {
				case "2":
					return {kind = .Vec2}
				case "3":
					return {kind = .Vec3}
				case "4":
					return {kind = .Vec4}
				}
			}
		}
	case ^ast.Matrix_Type:
		rows, _ := e.row_count.derived_expr.(^ast.Basic_Lit)
		columns, _ := e.column_count.derived_expr.(^ast.Basic_Lit)
		if rows != nil && columns != nil && rows.tok.text == "4" && columns.tok.text == "4" && read_type(m, e.elem).kind == .F32 {
			return {kind = .Mat4}
		}
	}
	fail(expr.pos, "This type is not known in shaders")
}

find_struct :: proc(m: Module, name: string) -> Struct {
	for s in m.structs {
		if s.name == name {
			return s
		}
	}
	fmt.panicf("No struct '%s'", name)
}

find_kernel :: proc(m: Module, name: string) -> (kernel: Kernel, ok: bool) {
	for k in m.kernels {
		if k.name == name {
			return k, true
		}
	}
	return
}

File :: struct {
	name, text: string,
}

write_all :: proc(m: Module) -> []File {
	files: [dynamic]File
	add :: proc(files: ^[dynamic]File, name: string, b: strings.Builder) {
		append(files, File{name, strings.to_string(b)})
	}
	for target in Target {
		w := Writer{module = m, target = target}
		write_module(&w)
		switch target {
		case .WGSL:
			// On its own, for shaders that have bindings of their own.
			add(&files, "kernels.wgsl", w.out)
			for program in programs {
				one := Writer{module = m, target = target}
				write_module(&one)
				write_wgsl_program(&one, program)
				add(&files, fmt.aprintf("%s.wgsl", program.name), one.out)
			}
		case .HLSL, .MSL:
			for program in programs {
				one := Writer{module = m, target = target}
				write_module(&one)
				if target == .HLSL {
					write_hlsl_program(&one, program)
				} else {
					write_msl_program(&one, program)
				}
				add(&files, fmt.aprintf("%s.%s", program.name, "hlsl" if target == .HLSL else "metal"), one.out)
			}
		case .GLSL, .GLSL_ES:
			for program in programs {
				for is_vertex in ([?]bool{true, false}) {
					one := Writer{module = m, target = target}
					write_module(&one)
					write_glsl_stage(&one, program, is_vertex)
					add(&files, fmt.aprintf(
						"%s%s.%s", program.name, ".es" if target == .GLSL_ES else "", "vert" if is_vertex else "frag",
					), one.out)
				}
			}
		case .TSL:
			write_tsl_layouts(&w)
			add(&files, "shapes.js", w.out)
		}
	}
	return files[:]
}
