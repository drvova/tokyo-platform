/*
Reads VRM files, both 0.x and 1.0, into the models of `vrm`.
A VRM is a glTF with extensions. `vendor:cgltf` reads the first and `core:encoding/json`
the second. Whatever the avatar can do without is left out if the file has it wrong.
*/
package reader

import "core:encoding/json"
import "core:math/linalg"
import "core:mem"
import "core:reflect"
import "core:strings"
import "vendor:cgltf"

import vrm ".."

Error :: enum {
	None,
	Not_A_Binary_Gltf,
	Damaged_Gltf,
	Damaged_Extension,
	Unsupported_Compression,
	Unsupported_Material,
	Unsupported_Mesh,
	Missing_Vrm,
	Missing_Bones,
	Invalid_Legs,
	Circular_Constraints,
	No_Height,
}

@(private)
Reader :: struct {
	using data:  ^cgltf.data,
	m:           ^vrm.Model,
	places:      []int, // In the model, by node of the file. `vrm.NONE` outside the scene.
	weights:     []int, // The same for its morphs' weights.
	shares:      map[Shape_Key]int,
	skin_places: map[^cgltf.skin]int,
	pictures:    map[Picture_Key]int,
}

// Read an avatar and scale it to `height` meters, with its soles `clearance` above the
// ground. Its pictures point into `file`. Uses the temporary allocator.
@(require_results)
read :: proc(file: []byte, height, clearance: f64) -> (model: ^vrm.Model, err: Error) {
	options := cgltf.options{type = .glb}
	when ODIN_ARCH == .wasm32 {
		options.memory.alloc_func = allocate_gltf
	}
	data, result := cgltf.parse(options, raw_data(file), len(file))
	if result != .success {
		return nil, .Not_A_Binary_Gltf
	}
	defer cgltf.free(data)
	if cgltf.load_buffers(options, data, nil) != .success || cgltf.validate(data) != .success {
		return nil, .Damaged_Gltf
	}
	for buffer in data.buffers {
		if buffer.data == nil {
			return nil, .Damaged_Gltf
		}
	}

	m := new(vrm.Model)
	mem.dynamic_arena_init(&m.arena)
	defer if err != .None {
		vrm.destroy(m)
	}
	context.allocator = mem.dynamic_arena_allocator(&m.arena)
	r := Reader{data = data, m = m}
	r.shares.allocator = context.temp_allocator
	r.skin_places.allocator = context.temp_allocator
	r.pictures.allocator = context.temp_allocator

	file_1, is_1 := extension(File_1, data.data_extensions[:data.data_extensions_count], "VRMC_vrm") or_return
	file_0, is_0 := extension(File_0, data.data_extensions[:data.data_extensions_count], "VRM") or_return
	is_1 &&= is_supported(file_1.spec_version)
	if !is_1 && !is_0 {
		return nil, .Missing_Vrm
	}
	m.faces_back = !is_1

	read_nodes(&r) or_return
	if is_1 {
		read_bones_1(&r, file_1)
	} else {
		read_bones_0(&r, file_0)
	}
	if m.present < vrm.REQUIRED_BONES {
		return nil, .Missing_Bones
	}
	for bone in ([?]vrm.Bone{.Left_Lower_Leg, .Left_Foot, .Right_Lower_Leg, .Right_Foot}) {
		if m.locals[m.bone_nodes[bone]].position == 0 {
			return nil, .Invalid_Legs
		}
	}
	vrm.humanoid_init(m)

	read_materials(&r, file_0.material_properties) or_return
	read_meshes(&r) or_return
	if is_1 {
		read_expressions_1(&r, file_1)
		read_look_1(&r, file_1)
		read_springs_1(&r) or_return
	} else {
		read_expressions_0(&r, file_0)
		read_look_0(&r, file_0)
		read_springs_0(&r, file_0)
	}
	read_constraints(&r) or_return
	if !vrm.stand(m, height, clearance) {
		return nil, .No_Height
	}
	return m, .None
}

// `file` is what an extension holds. Lives in the temporary allocator.
@(private, require_results)
extension :: proc($T: typeid, extensions: []cgltf.extension, name: string) -> (file: T, ok: bool, err: Error) {
	for e in extensions {
		if string(e.name) == name {
			text := string(cstring(e.data))
			if json.unmarshal_string(text, &file, allocator = context.temp_allocator) != nil {
				return file, false, .Damaged_Extension
			}
			return file, true, .None
		}
	}
	return
}

@(private, require_results)
is_supported :: proc(spec_version: string) -> bool {
	return spec_version == "1.0" || spec_version == "1.0-beta"
}

// The value whose name in the files is `name`.
@(private, require_results)
from_name :: proc($E: typeid, name: string) -> (value: E, ok: bool) {
	for v in E {
		if strings.to_camel_case(reflect.enum_string(v), context.temp_allocator) == name {
			return v, true
		}
	}
	return
}

@(private, require_results)
model_node :: proc(r: ^Reader, node: Maybe(int)) -> (index: int, ok: bool) {
	i := node.? or_return
	if i < 0 || i >= len(r.places) || r.places[i] == vrm.NONE {
		return
	}
	return r.places[i], true
}

@(private, require_results)
read_nodes :: proc(r: ^Reader) -> Error {
	if len(r.scenes) == 0 {
		return .Damaged_Gltf
	}
	scene := r.scene if r.scene != nil else &r.scenes[0]
	r.places = make([]int, len(r.data.nodes), context.temp_allocator)
	for &node in r.places {
		node = vrm.NONE
	}
	order := make([dynamic]^cgltf.node, context.temp_allocator)
	parents := make([dynamic]int)
	ends := make([dynamic]int)
	add :: proc(r: ^Reader, node: ^cgltf.node, parent: int, order: ^[dynamic]^cgltf.node, parents, ends: ^[dynamic]int) {
		index := len(order)
		r.places[cgltf.node_index(r.data, node)] = index
		append(order, node)
		append(parents, parent)
		append(ends, 0)
		for child in node.children {
			add(r, child, index, order, parents, ends)
		}
		ends[index] = len(order)
	}
	// cgltf has made sure that no node hangs from itself.
	for node in scene.nodes {
		add(r, node, vrm.NONE, &order, &parents, &ends)
	}

	m := r.m
	m.parents = parents[:]
	m.ends = ends[:]
	m.worlds = make([]vrm.Matrix, len(order))
	m.springs.is_spring = make([]bool, len(order))
	m.locals = make([]vrm.Transform, len(order))
	for node, i in order {
		if node.has_matrix {
			m.locals[i] = vrm.decompose(vrm.Matrix(transmute(matrix[4, 4]f32)node.matrix_))
			continue
		}
		q := node.rotation
		m.locals[i] = {
			position = linalg.array_cast(node.translation, f64),
			rotation = quaternion(x = f64(q.x), y = f64(q.y), z = f64(q.z), w = f64(q.w)),
			scale    = linalg.array_cast(node.scale, f64),
		}
	}
	return .None
}

@(private)
Bone_Entry :: struct {
	bone: string, // In VRM 0.
	node: Maybe(int),
}

// VRM 1.0 renamed two bones of each thumb.
@(private)
read_bone :: proc(r: ^Reader, name: string, node: Maybe(int), has_old_thumbs: bool) {
	name := name
	if has_old_thumbs {
		switch name {
		case "leftThumbProximal":      name = "leftThumbMetacarpal"
		case "leftThumbIntermediate":  name = "leftThumbProximal"
		case "rightThumbProximal":     name = "rightThumbMetacarpal"
		case "rightThumbIntermediate": name = "rightThumbProximal"
		}
	}
	bone, is_bone := from_name(vrm.Bone, name)
	index, is_node := model_node(r, node)
	if is_bone && is_node && bone not_in r.m.present {
		r.m.present += {bone}
		r.m.bone_nodes[bone] = index
	}
}

@(private)
read_bones_1 :: proc(r: ^Reader, file: File_1) {
	bones := file.humanoid.human_bones
	has_old_thumbs := "leftThumbIntermediate" in bones || "rightThumbIntermediate" in bones
	for name, entry in bones {
		read_bone(r, name, entry.node, has_old_thumbs)
	}
}

@(private)
read_bones_0 :: proc(r: ^Reader, file: File_0) {
	for entry in file.humanoid.human_bones {
		read_bone(r, entry.bone, entry.node, true)
	}
}
