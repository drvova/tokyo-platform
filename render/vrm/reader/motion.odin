package reader

import "vendor:cgltf"

import vrm ".."

@(private, require_results)
look_range :: proc(limit, scale: Maybe(f64), default_scale: f64) -> vrm.Look_Range {
	return {max(limit.? or_else 90, .01), scale.? or_else default_scale}
}

@(private)
read_look_1 :: proc(r: ^Reader, file: File_1) {
	look, has_look := file.look_at.?
	if _, has_expressions := file.expressions.?; !has_look || !has_expressions {
		return
	}
	is_drawn := look.type == "expression"
	scale: f64 = 1 if is_drawn else 10
	r.m.look = {
		kind  = .Expressions if is_drawn else .Bones,
		inner = look_range(look.inner.limit, look.inner.scale, scale),
		outer = look_range(look.outer.limit, look.outer.scale, scale),
		down  = look_range(look.down.limit, look.down.scale, scale),
		up    = look_range(look.up.limit, look.up.scale, scale),
	}
}

@(private)
read_look_0 :: proc(r: ^Reader, file: File_0) {
	look, has_look := file.first_person.?
	if _, has_expressions := file.expressions.?; !has_look || !has_expressions {
		return
	}
	is_drawn := look.type == "BlendShape"
	scale: f64 = 1 if is_drawn else 10
	r.m.look = {
		kind  = .Expressions if is_drawn else .Bones,
		inner = look_range(look.inner.limit, look.inner.scale, scale),
		outer = look_range(look.outer.limit, look.outer.scale, scale),
		down  = look_range(look.down.limit, look.down.scale, scale),
		up    = look_range(look.up.limit, look.up.scale, scale),
	}
}

@(private)
Binds :: struct {
	morphs: [dynamic]vrm.Morph_Bind,
	tints:  [dynamic]vrm.Tint_Bind,
	places: [dynamic]vrm.Place_Bind,
}

@(private)
bind_morph :: proc(r: ^Reader, b: ^Binds, node, index: int, amount: f64) {
	if node < 0 || node >= len(r.weights) || r.weights[node] == vrm.NONE {
		return
	}
	weights := r.weights[node]
	if index >= 0 && index < len(r.m.weights[weights]) {
		append(&b.morphs, vrm.Morph_Bind{weights, index, amount})
	}
}

@(private)
bind_tint :: proc(r: ^Reader, b: ^Binds, material: int, tint: vrm.Tint, target: [4]f64) {
	m := r.m.materials[material]
	change := vrm.Tint_Bind{material = material, tint = tint, change = target.rgb - m.rest.tints[tint]}
	if tint == .Color && m.veil != .None {
		change.opacity = target.a - m.rest.opacity
	}
	append(&b.tints, change)
}

// Neither the matcap nor the map that shifts the shade can be moved.
@(private)
bind_places :: proc(r: ^Reader, b: ^Binds, material: int, offset, scale: [2]f64) {
	for rest, slot in r.m.materials[material].rest.placings {
		if slot != .Matcap && slot != .Shift {
			append(&b.places, vrm.Place_Bind{material, slot, {offset = offset - rest.offset, scale = scale - rest.scale}})
		}
	}
}

@(private)
read_expressions_1 :: proc(r: ^Reader, file: File_1) {
	expressions, ok := file.expressions.?
	if !ok {
		return
	}
	suppression :: proc(name: string) -> vrm.Suppression {
		switch name {
		case "block": return .Block
		case "blend": return .Blend
		}
		return .None
	}
	is_material :: proc(r: ^Reader, index: Maybe(int)) -> (material: int, ok: bool) {
		material = index.? or_return
		return material, material >= 0 && material < len(r.m.materials)
	}
	for name, source in expressions.preset {
		preset := from_name(vrm.Preset, name) or_continue
		b: Binds
		for bind in source.morphs {
			bind_morph(r, &b, bind.node.? or_else -1, bind.index.? or_else -1, bind.weight.? or_else 1)
		}
		for bind in source.tints {
			material := is_material(r, bind.material) or_continue
			switch bind.type {
			case "color":         bind_tint(r, &b, material, .Color, bind.target)
			case "emissionColor": bind_tint(r, &b, material, .Glow, bind.target)
			case "shadeColor":    bind_tint(r, &b, material, .Shade, bind.target)
			case "matcapColor":   bind_tint(r, &b, material, .Matcap, bind.target)
			case "rimColor":      bind_tint(r, &b, material, .Rim, bind.target)
			case "outlineColor":  bind_tint(r, &b, material, .Outline, bind.target)
			}
		}
		for bind in source.places {
			material := is_material(r, bind.material) or_continue
			bind_places(r, &b, material, bind.offset.? or_else 0, bind.scale.? or_else 1)
		}
		r.m.expressions[preset] = {
			exists     = true,
			is_binary  = source.is_binary,
			suppresses = {
				.Blink = suppression(source.override_blink),
				.Look  = suppression(source.override_look),
				.Mouth = suppression(source.override_mouth),
			},
			morphs     = b.morphs[:],
			tints      = b.tints[:],
			places     = b.places[:],
		}
	}
}

@(private)
read_expressions_0 :: proc(r: ^Reader, file: File_0) {
	expressions, ok := file.expressions.?
	if !ok {
		return
	}
	names := #partial [vrm.Preset]string {
		.Aa          = "a",
		.Ih          = "i",
		.Ou          = "u",
		.Ee          = "e",
		.Oh          = "o",
		.Blink       = "blink",
		.Blink_Left  = "blink_l",
		.Blink_Right = "blink_r",
		.Happy       = "joy",
		.Angry       = "angry",
		.Sad         = "sorrow",
		.Relaxed     = "fun",
		.Neutral     = "neutral",
		.Look_Up     = "lookup",
		.Look_Down   = "lookdown",
		.Look_Left   = "lookleft",
		.Look_Right  = "lookright",
	}
	for source in expressions.groups {
		preset, is_preset := vrm.Preset.Aa, false
		for name, candidate in names {
			if name != "" && name == source.preset {
				preset, is_preset = candidate, true
			}
		}
		if !is_preset || r.m.expressions[preset].exists {
			continue
		}
		b: Binds
		for bind in source.morphs {
			mesh := bind.mesh.? or_continue
			for node, i in r.data.nodes {
				if node.mesh != nil && int(cgltf.mesh_index(r.data, node.mesh)) == mesh {
					bind_morph(r, &b, i, bind.index.? or_else -1, .01 * (bind.weight.? or_else 100))
				}
			}
		}
		for bind in source.materials {
			for material, i in r.data.materials {
				if string(material.name) != bind.material {
					continue
				}
				target := bind.target
				switch bind.property {
				case "_Color":         bind_tint(r, &b, i, .Color, target)
				case "_EmissionColor": bind_tint(r, &b, i, .Glow, target)
				case "_ShadeColor":    bind_tint(r, &b, i, .Shade, target)
				case "_RimColor":      bind_tint(r, &b, i, .Rim, target)
				case "_OutlineColor":  bind_tint(r, &b, i, .Outline, target)
				case "_MainTex_ST":    bind_places(r, &b, i, {target[2], 1 - target[3] - target[1]}, target.xy)
				}
			}
		}
		r.m.expressions[preset] = {
			exists    = true,
			is_binary = source.is_binary,
			morphs    = b.morphs[:],
			tints     = b.tints[:],
			places    = b.places[:],
		}
	}
}

@(private, require_results)
read_constraints :: proc(r: ^Reader) -> Error {
	constraints := make([dynamic]vrm.Constraint)
	for node, i in r.data.nodes {
		if r.places[i] == vrm.NONE {
			continue
		}
		file, ok := extension(Constraint_1, node.extensions[:node.extensions_count], "VRMC_node_constraint") or_return
		if !ok || !is_supported(file.spec_version) {
			continue
		}
		c := vrm.Constraint{node = r.places[i], axis = {1, 0, 0}}
		source: Maybe(int)
		if roll, is_roll := file.constraint.roll.?; is_roll {
			c.kind = .Roll
			c.weight = roll.weight.? or_else 1
			source = roll.source
			switch roll.axis {
			case "Y": c.axis = {0, 1, 0}
			case "Z": c.axis = {0, 0, 1}
			}
		} else if aim, is_aim := file.constraint.aim.?; is_aim {
			c.kind = .Aim
			c.weight = aim.weight.? or_else 1
			source = aim.source
			switch aim.axis {
			case "NegativeX": c.axis = {-1, 0, 0}
			case "PositiveY": c.axis = {0, 1, 0}
			case "NegativeY": c.axis = {0, -1, 0}
			case "PositiveZ": c.axis = {0, 0, 1}
			case "NegativeZ": c.axis = {0, 0, -1}
			}
		} else if rotation, is_rotation := file.constraint.rotation.?; is_rotation {
			c.kind = .Rotation
			c.weight = rotation.weight.? or_else 1
			source = rotation.source
		} else {
			continue
		}
		c.source = model_node(r, source) or_continue
		append(&constraints, c)
	}
	r.m.constraints = constraints[:]
	return .None if vrm.constraints_init(r.m) else .Circular_Constraints
}

// The colliders of the groups that `picks` names.
@(private, require_results)
in_groups :: proc(groups: [][]int, picks: []int) -> []int {
	colliders := make([dynamic]int)
	for pick in picks {
		if pick >= 0 && pick < len(groups) {
			append(&colliders, ..groups[pick])
		}
	}
	return colliders[:]
}

@(private)
STIFFNESS :: 1
@(private)
DRAG :: .4

@(private, require_results)
read_springs_1 :: proc(r: ^Reader) -> Error {
	file, ok := extension(Springs_1, r.data.data_extensions[:r.data.data_extensions_count], "VRMC_springBone") or_return
	if !ok || !is_supported(file.spec_version) {
		return .None
	}
	colliders := make([dynamic]vrm.Collider)
	places := make([]int, len(file.colliders), context.temp_allocator)
	for source, i in file.colliders {
		places[i] = vrm.NONE
		node := model_node(r, source.node) or_continue
		shape := source.shape
		if extended, is_extended := source.extensions.extended.?; is_extended && extended.spec_version == "1.0" {
			shape = extended.shape
		}
		collider := vrm.Collider{node = node}
		if ball, is_ball := shape.sphere.?; is_ball {
			collider.offset = ball.offset
			collider.shape = vrm.Ball{ball.radius, ball.inside}
		} else if capsule, is_capsule := shape.capsule.?; is_capsule {
			collider.offset = capsule.offset
			collider.shape = vrm.Capsule{{capsule.radius, capsule.inside}, capsule.tail - capsule.offset}
		} else if plane, is_plane := shape.plane.?; is_plane {
			collider.offset = plane.offset
			collider.shape = vrm.Plane{plane.normal.? or_else {0, 0, 1}}
		} else {
			continue
		}
		places[i] = len(colliders)
		append(&colliders, collider)
	}
	groups := make([][]int, len(file.collider_groups), context.temp_allocator)
	for source, i in file.collider_groups {
		group := make([dynamic]int, context.temp_allocator)
		for collider in source.colliders {
			if collider >= 0 && collider < len(places) && places[collider] != vrm.NONE {
				append(&group, places[collider])
			}
		}
		groups[i] = group[:]
	}

	joints := make([dynamic]vrm.Spring_Joint)
	for spring in file.springs {
		bumps_into := in_groups(groups, spring.collider_groups)
		center := model_node(r, spring.center) or_else vrm.NONE
		for source, i in spring.joints {
			if i + 1 == len(spring.joints) {
				break
			}
			node := model_node(r, source.node) or_continue
			next := model_node(r, spring.joints[i + 1].node) or_continue
			append(&joints, vrm.Spring_Joint{
				node       = node,
				next       = next,
				center     = center,
				hit_radius = source.hit_radius,
				stiffness  = source.stiffness.? or_else STIFFNESS,
				drag       = source.drag.? or_else DRAG,
				gravity    = (source.gravity.? or_else {0, -1, 0}) * source.gravity_power,
				colliders  = bumps_into,
				limit      = read_limit(source),
			})
		}
	}
	r.m.springs.colliders = colliders[:]
	r.m.springs.joints = joints[:]
	vrm.springs_init(r.m)
	return .None
}

@(private, require_results)
read_limit :: proc(joint: Joint_1) -> (limit: vrm.Limit) {
	limit.rotation = 1
	file, ok := joint.extensions.limit.?
	if !ok || file.spec_version != "1.0" && file.spec_version != "1.0-draft" {
		return
	}
	rotation :: proc(r: Maybe([4]f64)) -> vrm.Quaternion {
		q := r.? or_else {0, 0, 0, 1}
		return quaternion(x = q.x, y = q.y, z = q.z, w = q.w)
	}
	if cone, is_cone := file.limit.cone.?; is_cone {
		return {vrm.Cone{cone.angle}, rotation(cone.rotation)}
	}
	if hinge, is_hinge := file.limit.hinge.?; is_hinge {
		return {vrm.Hinge{hinge.angle}, rotation(hinge.rotation)}
	}
	if both, is_both := file.limit.spherical.?; is_both {
		return {vrm.Spherical{both.pitch, both.yaw}, rotation(both.rotation)}
	}
	return
}

// In VRM 0 every bone under those that are named swings.
@(private)
read_springs_0 :: proc(r: ^Reader, file: File_0) {
	colliders := make([dynamic]vrm.Collider)
	groups := make([][]int, len(file.springs.collider_groups), context.temp_allocator)
	for source, i in file.springs.collider_groups {
		node := model_node(r, source.node) or_continue
		group := make([]int, len(source.colliders), context.temp_allocator)
		for ball, j in source.colliders {
			group[j] = len(colliders)
			append(&colliders, vrm.Collider{
				node   = node,
				offset = {ball.offset.x, ball.offset.y, -ball.offset.z}, // Turned around in the file.
				shape  = vrm.Ball{radius = ball.radius},
			})
		}
		groups[i] = group
	}
	joints := make([dynamic]vrm.Spring_Joint)
	m := r.m
	for source in file.springs.groups {
		bumps_into := in_groups(groups, source.collider_groups)
		gravity := source.gravity.? or_else {0, -1, 0}
		for bone in source.bones {
			root := model_node(r, bone) or_continue
			for node in root ..< m.ends[root] {
				append(&joints, vrm.Spring_Joint{
					node       = node,
					next       = node + 1 if node + 1 < m.ends[node] else vrm.NONE,
					center     = model_node(r, source.center) or_else vrm.NONE,
					hit_radius = source.hit_radius,
					stiffness  = source.stiffness.? or_else STIFFNESS,
					drag       = source.drag.? or_else DRAG,
					gravity    = {gravity.x, gravity.y, gravity.z} * source.gravity_power,
					colliders  = bumps_into,
					limit      = {rotation = 1},
				})
			}
		}
	}
	m.springs.colliders = colliders[:]
	m.springs.joints = joints[:]
	vrm.springs_init(m)
}
