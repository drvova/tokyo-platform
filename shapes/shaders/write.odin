package shaders

import "core:fmt"
import "core:odin/ast"
import "core:strings"

Writer :: struct {
	module: Module,
	target: Target,
	out:    strings.Builder,
	names:  map[string]Type, // What is defined in the kernel that is being written.
}

@(rodata)
type_names := [Target][Kind]string {
	.WGSL    = #partial {.Bool = "bool", .U32 = "u32", .F32 = "f32", .Vec2 = "vec2f", .Vec3 = "vec3f", .Vec4 = "vec4f", .Mat4 = "mat4x4f"},
	.GLSL    = #partial {.Bool = "bool", .U32 = "uint", .F32 = "float", .Vec2 = "vec2", .Vec3 = "vec3", .Vec4 = "vec4", .Mat4 = "mat4"},
	.GLSL_ES = #partial {.Bool = "bool", .U32 = "uint", .F32 = "float", .Vec2 = "vec2", .Vec3 = "vec3", .Vec4 = "vec4", .Mat4 = "mat4"},
	.HLSL    = #partial {.Bool = "bool", .U32 = "uint", .F32 = "float", .Vec2 = "float2", .Vec3 = "float3", .Vec4 = "float4", .Mat4 = "float4x4"},
	.MSL     = #partial {.Bool = "bool", .U32 = "uint", .F32 = "float", .Vec2 = "float2", .Vec3 = "float3", .Vec4 = "float4", .Mat4 = "float4x4"},
	.TSL     = #partial {.Bool = "bool", .U32 = "uint", .F32 = "float", .Vec2 = "vec2", .Vec3 = "vec3", .Vec4 = "vec4", .Mat4 = "mat4"},
}

put :: proc(w: ^Writer, format: string, args: ..any) {
	fmt.sbprintf(&w.out, format, ..args)
}

type_name :: proc(w: ^Writer, type: Type) -> string {
	return type.name if type.kind == .Struct else type_names[w.target][type.kind]
}

HEADER :: "// Written by shapes/shaders from shapes/kernels.odin. Do not change it here.\n\n"

write_module :: proc(w: ^Writer) {
	switch w.target {
	case .WGSL:
		put(w, HEADER)
	case .GLSL:
		put(w, "#version 330 core\n" + HEADER)
	case .GLSL_ES:
		put(w, "#version 300 es\n" + HEADER + "precision highp float;\nprecision highp int;\n\n")
	case .HLSL:
		put(w, HEADER)
	case .MSL:
		put(w, HEADER + "#include <metal_stdlib>\nusing namespace metal;\n\n")
	case .TSL:
		put(w, HEADER + "import * as T from 'three/tsl';\n\n")
	}
	if w.target != .TSL {
		for s in w.module.structs {
			write_struct(w, s)
		}
	}
	for c in w.module.constants {
		switch w.target {
		case .WGSL:
			put(w, "const %s: %s = ", c.name, type_name(w, c.type))
		case .GLSL, .GLSL_ES:
			put(w, "const %s %s = ", type_name(w, c.type), c.name)
		case .HLSL:
			put(w, "static const %s %s = ", type_name(w, c.type), c.name)
		case .MSL:
			put(w, "constant %s %s = ", type_name(w, c.type), c.name)
		case .TSL:
			put(w, "export const %s = ", c.name)
		}
		write_expr(w, c.value, c.type)
		put(w, ";\n")
	}
	for k in w.module.kernels {
		put(w, "\n")
		write_kernel(w, k)
	}
}

// Whether a struct travels from one stage to the next, by its place on the screen.
is_between_stages :: proc(s: Struct) -> bool {
	return s.fields[0].name == "clip"
}

write_struct :: proc(w: ^Writer, s: Struct) {
	put(w, "struct %s {{\n", s.name)
	location := 0
	for f, i in s.fields {
		if f.name == "_" && s.name != UNIFORMS {
			continue // The layout of the buffer holds it.
		}
		if f.name == "_" && w.target == .MSL && s.fields[i - 1].type.kind == .Vec3 {
			continue // Three floats take up four in Metal.
		}
		name := "unused" if f.name == "_" else f.name
		type := type_name(w, f.type)
		is_place := is_between_stages(s) && location == 0
		// The place on the screen has no number of its own.
		number := location - 1 if is_between_stages(s) else location
		switch w.target {
		case .WGSL:
			if s.name == UNIFORMS {
				put(w, "  %s: %s,\n", name, type)
			} else if is_place {
				put(w, "  @builtin(position) %s: %s,\n", name, type)
			} else {
				put(w, "  @location(%d) %s: %s,\n", number, name, type)
			}
		case .GLSL, .GLSL_ES:
			put(w, "  %s %s;\n", type, name)
		case .HLSL:
			if s.name == UNIFORMS {
				put(w, "  %s%s %s;\n", "column_major " if f.type.kind == .Mat4 else "", type, name)
			} else if is_place {
				put(w, "  %s %s : SV_Position;\n", type, name)
			} else {
				put(w, "  %s %s : %s%d;\n", type, name, "TEXCOORD" if is_between_stages(s) else "ATTRIBUTE", number)
			}
		case .MSL:
			if s.name == UNIFORMS {
				put(w, "  %s %s;\n", type, name)
			} else if is_place {
				put(w, "  %s %s [[position]];\n", type, name)
			} else if is_between_stages(s) {
				put(w, "  %s %s;\n", type, name)
			} else {
				put(w, "  %s %s [[attribute(%d)]];\n", type, name, number)
			}
		case .TSL:
		}
		location += 1
	}
	put(w, "}}%s\n\n", "" if w.target == .WGSL else ";")
	// HLSL cannot build a struct in an expression.
	if w.target == .HLSL && s.name != UNIFORMS {
		put(w, "%s make_%s(", s.name, s.name)
		write_params(w, s.fields)
		put(w, ") {{\n  %s made;\n", s.name)
		for f in s.fields {
			if f.name != "_" {
				put(w, "  made.%s = %s;\n", f.name, f.name)
			}
		}
		put(w, "  return made;\n}}\n\n")
	}
}

write_params :: proc(w: ^Writer, params: []Field) {
	count := 0
	for p in params {
		if p.name == "_" {
			continue
		}
		if count > 0 {
			put(w, ", ")
		}
		count += 1
		#partial switch w.target {
		case .WGSL:
			put(w, "%s: %s", p.name, type_name(w, p.type))
		case .TSL:
			put(w, "%s", p.name)
		case:
			put(w, "%s %s", type_name(w, p.type), p.name)
		}
	}
}

write_kernel :: proc(w: ^Writer, k: Kernel) {
	clear(&w.names)
	#partial switch w.target {
	case .WGSL:
		put(w, "fn %s(", k.name)
	case .TSL:
		put(w, "export function %s(", k.name)
	case:
		put(w, "%s %s(", type_name(w, k.result), k.name)
	}
	write_params(w, k.params)
	if w.target == .WGSL {
		put(w, ") -> %s {{\n", type_name(w, k.result))
	} else {
		put(w, ") {{\n")
	}
	for p in k.params {
		w.names[p.name] = p.type
	}
	for statement, i in k.body {
		#partial switch s in statement.derived_stmt {
		case ^ast.Value_Decl:
			if len(s.names) != 1 || len(s.values) != 1 {
				fail(s.pos, "Define one name at a time")
			}
			name := name_of(s.names[0])
			if name in w.names {
				fail(s.pos, "'%s' is taken", name)
			}
			type := type_of(w, s.values[0])
			if type.kind == .Number {
				fail(s.pos, "'%s' needs a type", name)
			}
			#partial switch w.target {
			case .WGSL:
				put(w, "  let %s = ", name)
			case .TSL:
				put(w, "  const %s = ", name)
			case:
				put(w, "  %s %s = ", type_name(w, type), name)
			}
			write_expr(w, s.values[0], type)
			put(w, ";\n")
			w.names[name] = type
		case ^ast.Return_Stmt:
			if len(s.results) != 1 || i != len(k.body) - 1 {
				fail(s.pos, "Return one value, at the end")
			}
			put(w, "  return ")
			write_expr(w, s.results[0], k.result)
			put(w, ";\n")
		case:
			fail(statement.pos, "Only definitions and a return are known here")
		}
	}
	put(w, "}}\n")
}

// Procedures of Odin's libraries, by what they are called in each language.
Intrinsic :: struct {
	odin:           string,
	name:           string,
	gives_a_number: bool, // Rather than what it takes.
}

@(rodata)
intrinsics := [?]Intrinsic {
	{"max", "max", false},
	{"min", "min", false},
	{"abs", "abs", false},
	{"math.sqrt", "sqrt", false},
	{"math.exp", "exp", false},
	{"linalg.dot", "dot", true},
	{"linalg.length", "length", true},
	{"linalg.cross", "cross", false},
	{"linalg.normalize", "normalize", false},
}

Callee :: union {
	Intrinsic,
	Kernel,
	Type, // A conversion.
}

callee_of :: proc(w: ^Writer, call: ^ast.Call_Expr) -> Callee {
	name: string
	#partial switch e in call.expr.derived_expr {
	case ^ast.Ident:
		name = e.name
		switch name {
		case "f32":
			return Type{kind = .F32}
		case "u32":
			return Type{kind = .U32}
		}
	case ^ast.Selector_Expr:
		if package_name, ok := e.expr.derived_expr.(^ast.Ident); ok {
			name = fmt.tprintf("%s.%s", package_name.name, e.field.name)
		}
	}
	for i in intrinsics {
		if i.odin == name {
			return i
		}
	}
	if kernel, ok := find_kernel(w.module, name); ok {
		return kernel
	}
	fail(call.pos, "'%s' is not known in shaders", name)
}

is_vector :: proc(kind: Kind) -> bool {
	return kind >= .Vec2 && kind <= .Vec4
}

type_of :: proc(w: ^Writer, expr: ^ast.Expr) -> Type {
	#partial switch e in expr.derived_expr {
	case ^ast.Basic_Lit:
		return {kind = .Number}
	case ^ast.Paren_Expr:
		return type_of(w, e.expr)
	case ^ast.Unary_Expr:
		return type_of(w, e.expr)
	case ^ast.Ident:
		if type, ok := w.names[e.name]; ok {
			return type
		}
		for c in w.module.constants {
			if c.name == e.name {
				return c.type
			}
		}
		fail(e.pos, "'%s' is not defined", e.name)
	case ^ast.Selector_Expr:
		of := type_of(w, e.expr)
		if of.kind == .Struct {
			for f in find_struct(w.module, of.name).fields {
				if f.name == e.field.name {
					return f.type
				}
			}
		} else if is_vector(of.kind) {
			for c in e.field.name {
				if !strings.contains_rune("xyzw", c) {
					fail(e.pos, "Call the parts of a vector x, y, z and w")
				}
			}
			switch len(e.field.name) {
			case 1:
				return {kind = .F32}
			case 2:
				return {kind = .Vec2}
			case 3:
				return {kind = .Vec3}
			}
		}
		fail(e.pos, "No field '%s'", e.field.name)
	case ^ast.Matrix_Index_Expr:
		return {kind = .F32}
	case ^ast.Comp_Lit:
		if e.type == nil {
			fail(e.pos, "Name the type of what is in braces")
		}
		return read_type(w.module, e.type)
	case ^ast.Ternary_If_Expr:
		type := type_of(w, e.x)
		return type if type.kind != .Number else type_of(w, e.y)
	case ^ast.Call_Expr:
		switch callee in callee_of(w, e) {
		case Type:
			return callee
		case Kernel:
			return callee.result
		case Intrinsic:
			if callee.gives_a_number {
				return {kind = .F32}
			}
			return shared_type(w, e.args)
		}
	case ^ast.Binary_Expr:
		#partial switch e.op.kind {
		case .Cmp_And, .Cmp_Or, .Lt, .Gt, .Lt_Eq, .Gt_Eq, .Cmp_Eq, .Not_Eq:
			return {kind = .Bool}
		case .Shl, .Shr:
			return type_of(w, e.left)
		}
		left, right := type_of(w, e.left), type_of(w, e.right)
		if left.kind == .Mat4 && right.kind == .Vec4 {
			return right
		}
		if left.kind == .Mat4 || right.kind == .Mat4 {
			fail(e.pos, "A matrix can only be multiplied with a [4]f32 behind it")
		}
		if left.kind == .Number || is_vector(right.kind) && left.kind == .F32 {
			return right
		}
		if left != right && right.kind != .Number && !(is_vector(left.kind) && right.kind == .F32) {
			fail(e.pos, "%v and %v do not go together", left.kind, right.kind)
		}
		return left
	}
	fail(expr.pos, "This is not known in shaders")
}

// That of the first argument that has one.
shared_type :: proc(w: ^Writer, args: []^ast.Expr) -> Type {
	for a in args {
		if type := type_of(w, a); type.kind != .Number {
			return type
		}
	}
	fail(args[0].pos, "One of these needs a type")
}

// Write an expression, with `type` for numbers that have none of their own.
write_expr :: proc(w: ^Writer, expr: ^ast.Expr, type: Type, is_inside := false) {
	#partial switch e in expr.derived_expr {
	case ^ast.Basic_Lit:
		write_number(w, e, type)
	case ^ast.Paren_Expr:
		write_expr(w, e.expr, type, is_inside)
	case ^ast.Unary_Expr:
		if e.op.kind != .Sub {
			fail(e.pos, "Only a minus is known in front of something")
		}
		if w.target == .TSL {
			if literal, ok := e.expr.derived_expr.(^ast.Basic_Lit); ok {
				put(w, "T.float(-%s)", literal.tok.text)
			} else {
				write_expr(w, e.expr, type, true)
				put(w, ".negate()")
			}
			return
		}
		put(w, "(-")
		write_expr(w, e.expr, type, true)
		put(w, ")")
	case ^ast.Ident:
		type_of(w, e)
		put(w, "%s", e.name)
	case ^ast.Selector_Expr:
		type_of(w, e)
		write_expr(w, e.expr, type, true)
		put(w, ".%s", e.field.name)
	case ^ast.Matrix_Index_Expr:
		// Odin names the row first. The others but HLSL take a column out of the matrix.
		row, column := literal_of(e.row_index), literal_of(e.column_index)
		write_expr(w, e.expr, type, true)
		#partial switch w.target {
		case .HLSL:
			put(w, "[%s][%s]", row, column)
		case .TSL:
			put(w, ".element(%s).element(%s)", column, row)
		case:
			put(w, "[%s][%s]", column, row)
		}
	case ^ast.Comp_Lit:
		write_literal(w, e)
	case ^ast.Ternary_If_Expr:
		#partial switch w.target {
		case .WGSL:
			put(w, "select(")
			write_expr(w, e.y, type)
			put(w, ", ")
			write_expr(w, e.x, type)
			put(w, ", ")
			write_expr(w, e.cond, {kind = .Bool})
			put(w, ")")
		case .TSL:
			put(w, "T.select(")
			write_expr(w, e.cond, {kind = .Bool})
			put(w, ", ")
			write_expr(w, e.x, type)
			put(w, ", ")
			write_expr(w, e.y, type)
			put(w, ")")
		case:
			put(w, "(")
			write_expr(w, e.cond, {kind = .Bool}, true)
			put(w, " ? ")
			write_expr(w, e.x, type, true)
			put(w, " : ")
			write_expr(w, e.y, type, true)
			put(w, ")")
		}
	case ^ast.Call_Expr:
		write_call(w, e)
	case ^ast.Binary_Expr:
		write_binary(w, e, type, is_inside)
	case:
		fail(expr.pos, "This is not known in shaders")
	}
}

literal_of :: proc(expr: ^ast.Expr) -> string {
	literal, ok := expr.derived_expr.(^ast.Basic_Lit)
	if !ok {
		fail(expr.pos, "Only a plain number is known here")
	}
	return literal.tok.text
}

write_number :: proc(w: ^Writer, e: ^ast.Basic_Lit, type: Type) {
	text := e.tok.text
	is_whole := !strings.contains_any(text, ".e")
	if type.kind == .U32 {
		if !is_whole {
			fail(e.pos, "%s is not whole", text)
		}
		put(w, "T.uint(%s)" if w.target == .TSL else "%su", text)
		return
	}
	if w.target == .TSL {
		put(w, "T.float(%s)", text)
	} else {
		put(w, "%s%s%s", text, ".0" if is_whole else "", "f" if w.target == .MSL else "")
	}
}

write_literal :: proc(w: ^Writer, e: ^ast.Comp_Lit) {
	type := type_of(w, e)
	if is_vector(type.kind) {
		if len(e.elems) != int(type.kind - .Vec2) + 2 {
			fail(e.pos, "Give every part of a vector")
		}
		put(w, "%s%s(", "T." if w.target == .TSL else "", type_name(w, type))
		for elem, i in e.elems {
			if i > 0 {
				put(w, ", ")
			}
			write_expr(w, elem, {kind = .F32})
		}
		put(w, ")")
		return
	}
	#partial switch w.target {
	case .TSL:
		put(w, "{{ ")
	case .MSL:
		put(w, "%s{{", type.name)
	case .HLSL:
		put(w, "make_%s(", type.name)
	case:
		put(w, "%s(", type.name)
	}
	count := 0
	fields := find_struct(w.module, type.name).fields
	for f in fields {
		if f.name == "_" {
			continue
		}
		// In the order of the struct, as only Odin and TSL know them by name.
		if count >= len(e.elems) {
			fail(e.pos, "'%s.%s' is missing", type.name, f.name)
		}
		value, has_name := e.elems[count].derived_expr.(^ast.Field_Value)
		if !has_name || name_of(value.field) != f.name {
			fail(e.elems[count].pos, "Expected '%s' here, as in the struct", f.name)
		}
		if count > 0 {
			put(w, ", ")
		}
		if w.target == .TSL {
			put(w, "%s: ", f.name)
		}
		write_expr(w, value.value, f.type)
		count += 1
	}
	#partial switch w.target {
	case .TSL:
		put(w, " }}")
	case .MSL:
		put(w, "}}")
	case:
		put(w, ")")
	}
}

write_call :: proc(w: ^Writer, e: ^ast.Call_Expr) {
	switch callee in callee_of(w, e) {
	case Type:
		if len(e.args) != 1 {
			fail(e.pos, "A conversion takes one value")
		}
		from := type_of(w, e.args[0])
		put(w, "%s%s(", "T." if w.target == .TSL else "", type_name(w, callee))
		write_expr(w, e.args[0], callee if from.kind == .Number else from)
		put(w, ")")
	case Kernel:
		if len(e.args) != len(callee.params) {
			fail(e.pos, "'%s' takes %d values", callee.name, len(callee.params))
		}
		put(w, "%s(", callee.name)
		for a, i in e.args {
			if i > 0 {
				put(w, ", ")
			}
			write_expr(w, a, callee.params[i].type)
		}
		put(w, ")")
	case Intrinsic:
		type := shared_type(w, e.args)
		put(w, "%s%s(", "T." if w.target == .TSL else "", callee.name)
		for a, i in e.args {
			if of := type_of(w, a); of.kind != .Number && of != type || of.kind == .Number && type.kind != .F32 {
				fail(a.pos, "'%s' needs values of one type", callee.odin)
			}
			if i > 0 {
				put(w, ", ")
			}
			write_expr(w, a, type)
		}
		put(w, ")")
	}
}

write_binary :: proc(w: ^Writer, e: ^ast.Binary_Expr, type: Type, is_inside: bool) {
	Operator :: struct {
		sign, method: string,
	}
	operator: Operator
	#partial switch e.op.kind {
	case .Add:
		operator = {"+", "add"}
	case .Sub:
		operator = {"-", "sub"}
	case .Mul:
		operator = {"*", "mul"}
	case .Quo:
		operator = {"/", "div"}
	case .And:
		operator = {"&", "bitAnd"}
	case .Shr:
		operator = {">>", "shiftRight"}
	case .Cmp_And:
		operator = {"&&", "and"}
	case .Lt:
		operator = {"<", "lessThan"}
	case .Gt:
		operator = {">", "greaterThan"}
	case .Lt_Eq:
		operator = {"<=", "lessThanEqual"}
	case .Gt_Eq:
		operator = {">=", "greaterThanEqual"}
	case .Cmp_Eq:
		operator = {"==", "equal"}
	case:
		fail(e.pos, "'%s' is not known in shaders", e.op.text)
	}
	left, right := type_of(w, e.left), type_of(w, e.right)
	// A number without a type is like what stands beside it.
	number := left if left.kind != .Number else right
	if number.kind == .Number {
		number = type
	}
	if is_vector(number.kind) {
		number = {kind = .F32}
	}
	if (operator.sign == ">>" || operator.sign == "&") && (left.kind != .U32 || right.kind != .U32 && right.kind != .Number) {
		fail(e.pos, "Only a u32 has bits here")
	}
	if operator.sign == "/" && number.kind == .U32 {
		fail(e.pos, "TSL divides whole numbers as fractions")
	}
	if left.kind == .Mat4 && w.target == .HLSL {
		put(w, "mul(")
		write_expr(w, e.left, left)
		put(w, ", ")
		write_expr(w, e.right, right)
		put(w, ")")
		return
	}
	if w.target == .TSL {
		write_expr(w, e.left, number, true)
		put(w, ".%s(", operator.method)
		write_expr(w, e.right, number)
		put(w, ")")
		return
	}
	if is_inside {
		put(w, "(")
	}
	write_expr(w, e.left, number, true)
	put(w, " %s ", operator.sign)
	write_expr(w, e.right, number, true)
	if is_inside {
		put(w, ")")
	}
}
