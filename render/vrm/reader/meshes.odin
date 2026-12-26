package reader

import "core:slice"
import "vendor:cgltf"

import vrm ".."

// The primitives of a mesh can share their vertices.
@(private)
Shape_Key :: struct {
	node:      ^cgltf.node,
	positions: ^cgltf.accessor,
}

@(private, require_results)
read_meshes :: proc(r: ^Reader) -> Error {
	Drawn :: struct {
		using part: vrm.Part,
		order:      int,
	}
	drawn := make([dynamic]Drawn, context.temp_allocator)
	weights := make([dynamic][]f64)
	shapes := make([dynamic]vrm.Shape)
	skins := make([dynamic]vrm.Skin)
	r.weights = make([]int, len(r.data.nodes), context.temp_allocator)
	for &node, i in r.data.nodes {
		r.weights[i] = vrm.NONE
		mesh := node.mesh
		if mesh == nil || r.places[i] == vrm.NONE || len(mesh.primitives) == 0 {
			continue
		}
		r.weights[i] = len(weights)
		at_rest := node.weights if len(node.weights) > 0 else mesh.weights
		start := make([]f64, len(mesh.primitives[0].targets))
		for &weight, j in start {
			weight = f64(at_rest[j]) if j < len(at_rest) else 0
		}
		append(&weights, start)

		skin, is_known := r.skin_places[node.skin]
		if node.skin == nil || !is_known {
			skin = len(skins)
			append(&skins, read_skin(r, &node))
			if node.skin != nil {
				r.skin_places[node.skin] = skin
			}
		}
		for &primitive in mesh.primitives {
			if primitive.type != .triangles {
				return .Unsupported_Mesh
			}
			if primitive.has_draco_mesh_compression {
				return .Unsupported_Compression
			}
			if primitive.material == nil {
				return .Unsupported_Material
			}
			positions := cgltf.find_accessor(&primitive, .position, 0)
			key := Shape_Key{&node, positions}
			shape, is_shared := r.shares[key]
			if !is_shared {
				shape = len(shapes)
				r.shares[key] = shape
				read := read_shape(r, &primitive, skins[skin], node.skin != nil) or_return
				read.weights = r.weights[i]
				append(&shapes, read)
			}
			material := int(cgltf.material_index(r.data, primitive.material))
			append(&drawn, Drawn{
				part = {shape = shape, material = material, indices = read_indices(&primitive, positions.count) or_return},
				order = r.m.materials[material].order,
			})
		}
	}
	slice.stable_sort_by(drawn[:], proc(a, b: Drawn) -> bool {
		return a.order < b.order
	})
	m := r.m
	m.parts = make([]vrm.Part, len(drawn))
	for d, i in drawn {
		m.parts[i] = d.part
	}
	m.weights = weights[:]
	m.shapes = shapes[:]
	m.skins = skins[:]
	read_pictures(r)
	return .None
}

// A mesh without joints hangs from its own node.
@(private, require_results)
read_skin :: proc(r: ^Reader, node: ^cgltf.node) -> vrm.Skin {
	skin := vrm.Skin{first = r.m.joint_count}
	if source := node.skin; source == nil {
		skin.nodes = make([]int, 1)
		skin.binds = make([]vrm.Matrix, 1)
		skin.nodes[0] = r.places[cgltf.node_index(r.data, node)]
		skin.binds[0] = 1
	} else {
		skin.nodes = make([]int, len(source.joints))
		skin.binds = make([]vrm.Matrix, len(source.joints))
		for joint, i in source.joints {
			skin.nodes[i] = max(r.places[cgltf.node_index(r.data, joint)], 0)
			bind: matrix[4, 4]f32 = 1
			if source.inverse_bind_matrices != nil {
				_ = cgltf.accessor_read_float(source.inverse_bind_matrices, uint(i), &bind[0, 0], 16)
			}
			skin.binds[i] = vrm.Matrix(bind)
		}
	}
	r.m.joint_count += len(skin.nodes)
	return skin
}

@(private, require_results)
read_vectors :: proc($N: int, accessor: ^cgltf.accessor, count: int) -> (vectors: [][N]f32, err: Error) {
	vectors = make([][N]f32, count, context.temp_allocator)
	if accessor == nil {
		return
	}
	if int(cgltf.num_components(accessor.type)) != N || int(accessor.count) != count ||
	   int(cgltf.accessor_unpack_floats(accessor, cast([^]f32)raw_data(vectors), uint(count * N))) != count * N {
		return vectors, .Damaged_Gltf
	}
	return
}

@(private, require_results)
read_shape :: proc(r: ^Reader, primitive: ^cgltf.primitive, skin: vrm.Skin, is_skinned: bool) -> (shape: vrm.Shape, err: Error) {
	position := cgltf.find_accessor(primitive, .position, 0)
	normal := cgltf.find_accessor(primitive, .normal, 0)
	if position == nil || normal == nil {
		return shape, .Unsupported_Mesh
	}
	count := int(position.count)
	positions := read_vectors(3, position, count) or_return
	normals := read_vectors(3, normal, count) or_return
	uvs := read_vectors(2, cgltf.find_accessor(primitive, .texcoord, 0), count) or_return
	shape.vertices = make([]vrm.Vertex, count)
	shape.skinning = make([]vrm.Skinning, count)
	for &vertex, i in shape.vertices {
		vertex = {positions[i], normals[i]}
		shape.skinning[i] = {uv = uvs[i], joints = u16(skin.first), weights = {1, 0, 0, 0}}
	}

	if is_skinned {
		joints := cgltf.find_accessor(primitive, .joints, 0)
		weights := read_vectors(4, cgltf.find_accessor(primitive, .weights, 0), count) or_return
		if joints == nil || joints.type != .vec4 || skin.first + len(skin.nodes) > int(max(u16)) + 1 {
			return shape, .Unsupported_Mesh
		}
		for &vertex, i in shape.skinning {
			picks: [4]u32
			if !cgltf.accessor_read_uint(joints, uint(i), raw_data(&picks), len(picks)) {
				return shape, .Damaged_Gltf
			}
			for pick, j in picks {
				if int(pick) >= len(skin.nodes) {
					return shape, .Damaged_Gltf
				}
				vertex.joints[j] = u16(skin.first + int(pick))
			}
			w := weights[i]
			if sum := abs(w.x) + abs(w.y) + abs(w.z) + abs(w.w); sum > 0 {
				vertex.weights = w / sum
			}
		}
	}

	shape.morphs = make([][]vrm.Offset, len(primitive.targets))
	for target, i in primitive.targets {
		moves, turns: ^cgltf.accessor
		for attribute in target.attributes {
			#partial switch attribute.type {
			case .position: moves = attribute.data
			case .normal:   turns = attribute.data
			}
		}
		by := read_vectors(3, moves, count) or_return
		bend := read_vectors(3, turns, count) or_return
		changed := 0
		for j in 0 ..< count {
			changed += int(by[j] != 0 || bend[j] != 0)
		}
		offsets := make([dynamic]vrm.Offset, 0, changed)
		for j in 0 ..< count {
			if by[j] != 0 || bend[j] != 0 {
				append(&offsets, vrm.Offset{u32(j), {by[j], bend[j]}})
			}
		}
		shape.morphs[i] = offsets[:]
	}
	return
}

@(private, require_results)
read_indices :: proc(primitive: ^cgltf.primitive, vertices: uint) -> (indices: []u32, err: Error) {
	if primitive.indices == nil {
		indices = make([]u32, vertices)
		for &index, i in indices {
			index = u32(i)
		}
		return
	}
	count := primitive.indices.count
	indices = make([]u32, count)
	if cgltf.accessor_unpack_indices(primitive.indices, raw_data(indices), size_of(u32), count) != count {
		return indices, .Damaged_Gltf
	}
	return
}
