package reader

import "core:math"
import "core:math/linalg"
import "core:slice"
import "core:strings"
import "vendor:cgltf"

import vrm ".."

@(private)
Picture_Key :: struct {
	image:           ^cgltf.image,
	srgb, mipmapped: bool,
}

@(private)
LINEAR_MAPS :: bit_set[vrm.Map_Slot]{.Normal, .Outline_Width, .Scroll_Mask}

@(private)
AS_IT_IS :: vrm.Placing{scale = 1}

@(private, require_results)
read_materials :: proc(r: ^Reader, properties: []Material_0) -> Error {
	r.m.materials = make([]vrm.Material, len(r.data.materials))
	orders := queue_orders(properties)
	for &source, i in r.data.materials {
		m := &r.m.materials[i]
		m^ = {
			cutoff          = -1,
			toony           = .9,
			shift_strength  = 1,
			rim_power       = 5,
			rim_lit         = 1,
			outline_lit     = 1,
			normal_strength = 1,
			is_two_sided    = bool(source.double_sided),
			rest            = {opacity = 1, tints = #partial {.Matcap = 1}},
		}
		for &slot in m.maps {
			slot = vrm.NONE
		}

		if i < len(properties) {
			p := properties[i]
			if p.shader == "VRM/MToon" {
				read_toon_0(r, m, p) or_return
				m.order += orders[i]
				m.now = m.rest
				continue
			}
			if strings.has_prefix(p.shader, "VRM/Unlit") {
				read_glow(r, m, &source) or_return
				read_normal(r, m, &source) or_return
				read_unlit_0(r, m, p) or_return
				m.order += orders[i]
				m.now = m.rest
				continue
			}
		}
		toon, is_toon := extension(Toon_1, source.extensions[:source.extensions_count], "VRMC_materials_mtoon") or_return
		is_toon &&= is_supported(toon.spec_version)
		m.is_unlit = !is_toon && bool(source.unlit)
		if !is_toon && !m.is_unlit {
			return .Unsupported_Material
		}
		base := source.pbr_metallic_roughness
		if !source.has_pbr_metallic_roughness {
			base.base_color_factor = 1
		}
		color := linalg.array_cast(base.base_color_factor, f64)
		m.rest.tints[.Color] = color.rgb
		set_map(r, m, .Color, base.base_color_texture) or_return
		switch source.alpha_mode {
		case .opaque:
		case .mask:
			if source.alpha_cutoff > 0 {
				m.cutoff = f64(source.alpha_cutoff)
			}
		case .blend:
			m.veil = .Dense if is_toon && toon.writes_depth else .Sheer
			m.rest.opacity = color.a
		}
		if is_toon {
			read_glow(r, m, &source) or_return
			read_normal(r, m, &source) or_return
			read_toon_1(r, m, toon) or_return
		}
		m.now = m.rest
	}
	return .None
}

// The light that a material gives off.
@(private, require_results)
read_glow :: proc(r: ^Reader, m: ^vrm.Material, source: ^cgltf.material) -> Error {
	m.rest.tints[.Glow] = linalg.array_cast(source.emissive_factor, f64)
	m.glow_strength = 1
	if source.has_emissive_strength {
		m.glow_strength = f64(source.emissive_strength.emissive_strength)
	}
	old, is_old := extension(Glow_Strength_1, source.extensions[:source.extensions_count], "VRMC_materials_hdr_emissiveMultiplier") or_return
	if is_old {
		m.glow_strength = old.strength.? or_else 1
	}
	return set_map(r, m, .Glow, source.emissive_texture)
}

@(private, require_results)
read_normal :: proc(r: ^Reader, m: ^vrm.Material, source: ^cgltf.material) -> Error {
	if source.normal_texture.texture != nil {
		m.normal_strength = f64(source.normal_texture.scale)
	}
	return set_map(r, m, .Normal, source.normal_texture)
}

@(private)
set_map :: proc {
	set_map_view,
	set_map_1,
	set_map_picture,
}

@(private, require_results)
set_map_view :: proc(r: ^Reader, m: ^vrm.Material, slot: vrm.Map_Slot, view: cgltf.texture_view) -> Error {
	placing := AS_IT_IS
	if view.has_transform {
		placing = {
			offset   = linalg.array_cast(view.transform.offset, f64),
			scale    = linalg.array_cast(view.transform.scale, f64),
			rotation = f64(view.transform.rotation),
		}
	}
	return set_map_picture(r, m, slot, view.texture, placing)
}

@(private, require_results)
set_map_1 :: proc(r: ^Reader, m: ^vrm.Material, slot: vrm.Map_Slot, info: Maybe(Map_1)) -> Error {
	view := info.? or_else {}
	placing := AS_IT_IS
	if transform, ok := view.extensions.transform.?; ok {
		placing = {transform.offset, transform.scale.? or_else 1, transform.rotation}
	}
	return set_map_picture(r, m, slot, texture_at(r, view.index), placing)
}

@(private, require_results)
texture_at :: proc(r: ^Reader, index: Maybe(int)) -> ^cgltf.texture {
	i := index.? or_else -1
	return &r.data.textures[i] if i >= 0 && i < len(r.data.textures) else nil
}

@(private, require_results)
set_map_picture :: proc(r: ^Reader, m: ^vrm.Material, slot: vrm.Map_Slot, texture: ^cgltf.texture, placing: vrm.Placing) -> Error {
	m.rest.placings[slot] = placing
	if texture == nil {
		return .None
	}
	image := texture.webp_image if texture.webp_image != nil else texture.image_
	if image == nil {
		return .Unsupported_Compression if texture.basisu_image != nil else .None
	}
	// A buffer with an address of its own lives in memory that cgltf frees.
	if image.buffer_view == nil || image.buffer_view.buffer.uri != nil {
		return .Damaged_Gltf
	}
	key := Picture_Key{image = image, srgb = slot not_in LINEAR_MAPS, mipmapped = true}
	if sampler := texture.sampler; sampler != nil {
		key.mipmapped = sampler.min_filter != .nearest && sampler.min_filter != .linear
		if slot == .Color {
			switch sampler.wrap_s {
			case .repeat:          m.wrap = .Repeat
			case .mirrored_repeat: m.wrap = .Mirror
			case .clamp_to_edge:   m.wrap = .Clamp
			}
		}
	}
	picture, is_known := r.pictures[key]
	if !is_known {
		picture = len(r.pictures)
		r.pictures[key] = picture
	}
	m.maps[slot] = picture
	return .None
}

// Leaves the pictures in the order of their indices.
@(private)
read_pictures :: proc(r: ^Reader) {
	r.m.pictures = make([]vrm.Picture, len(r.pictures))
	for key, i in r.pictures {
		view := key.image.buffer_view
		r.m.pictures[i] = {cgltf.buffer_view_data(view)[:view.size], key.srgb, key.mipmapped}
	}
}

// Without a texture that is drawn later, the opaque materials come first.
@(private)
BLENDED_ORDER :: 19

@(private, require_results)
read_toon_1 :: proc(r: ^Reader, m: ^vrm.Material, toon: Toon_1) -> Error {
	m.order = toon.order + (0 if toon.writes_depth else BLENDED_ORDER)
	m.toony = toon.toony.? or_else m.toony
	m.shift = toon.shift
	m.rim_lift = toon.rim_lift
	m.rim_power = toon.rim_power.? or_else m.rim_power
	m.rim_lit = toon.rim_lit.? or_else m.rim_lit
	m.outline_width = toon.outline_width
	m.outline_lit = toon.outline_lit.? or_else m.outline_lit
	m.scroll_speed = {toon.scroll_x, toon.scroll_y}
	m.turn_speed = toon.turn
	if toon.outline_width > 0 {
		switch toon.outline {
		case "worldCoordinates":  m.outline = .World
		case "screenCoordinates": m.outline = .Screen
		}
	}
	tints := &m.rest.tints
	tints[.Shade] = toon.shade
	tints[.Matcap] = toon.matcap.? or_else 1
	tints[.Rim] = toon.rim
	tints[.Outline] = toon.outline_color
	if shift_map, ok := toon.shift_map.?; ok {
		m.shift_strength = shift_map.scale.? or_else 1
	}
	set_map(r, m, .Shade, toon.shade_map) or_return
	set_map(r, m, .Shift, toon.shift_map) or_return
	set_map(r, m, .Matcap, toon.matcap_map) or_return
	set_map(r, m, .Rim, toon.rim_map) or_return
	set_map(r, m, .Outline_Width, toon.outline_width_map) or_return
	return set_map(r, m, .Scroll_Mask, toon.scroll_mask)
}

@(private, require_results)
from_gamma :: proc(color: [4]f64) -> [3]f64 {
	return {math.pow(color.r, 2.2), math.pow(color.g, 2.2), math.pow(color.b, 2.2)}
}

// VRM 0 places every map of a material but the matcap as its first one, from the
// other side.
@(private, require_results)
placing_0 :: proc(p: Material_0) -> vrm.Placing {
	if t, ok := p.vectors["_MainTex"]; ok {
		return {offset = {t[0], 1 - t[3] - t[1]}, scale = {t[2], t[3]}}
	}
	return AS_IT_IS
}

@(private, require_results)
number_0 :: proc(p: Material_0, name: string, default: f64) -> f64 {
	return p.floats[name] or_else default
}

@(private, require_results)
color_0 :: proc(p: Material_0, name: string, default: [4]f64) -> [3]f64 {
	return from_gamma(p.vectors[name] or_else default)
}

@(private, require_results)
read_toon_0 :: proc(r: ^Reader, m: ^vrm.Material, p: Material_0) -> Error {
	writes_depth := number_0(p, "_ZWrite", 0) == 1
	switch {
	case p.keywords["_ALPHABLEND_ON"]:
		m.veil = .Dense if writes_depth else .Sheer
		m.rest.opacity = (p.vectors["_Color"] or_else 1).a
	case p.keywords["_ALPHATEST_ON"]:
		m.cutoff = number_0(p, "_Cutoff", .5)
	}
	if m.cutoff == 0 {
		m.cutoff = -1
	}
	m.order = 0 if m.veil == .Dense else BLENDED_ORDER
	m.is_two_sided = number_0(p, "_CullMode", 2) == 0
	m.glow_strength = 1
	m.normal_strength = number_0(p, "_BumpScale", 1)
	// The edge of the shade is measured from its middle in VRM 1.0.
	shift := number_0(p, "_ShadeShift", 0)
	m.toony = math.lerp(number_0(p, "_ShadeToony", .9), 1, .5 + .5 * shift)
	m.shift = -shift - (1 - m.toony)
	m.rim_lit = number_0(p, "_RimLightingMix", 0)
	m.rim_power = number_0(p, "_RimFresnelPower", 1)
	m.rim_lift = number_0(p, "_RimLift", 0)
	m.outline_width = .01 * number_0(p, "_OutlineWidth", 0)
	if m.outline_width > 0 {
		switch number_0(p, "_OutlineWidthMode", 0) {
		case 1: m.outline = .World
		case 2: m.outline = .Screen
		}
	}
	m.outline_lit = number_0(p, "_OutlineLightingMix", 1) if number_0(p, "_OutlineColorMode", 0) == 1 else 0
	m.scroll_speed = {number_0(p, "_UvAnimScrollX", 0), -number_0(p, "_UvAnimScrollY", 0)}
	m.turn_speed = number_0(p, "_UvAnimRotation", 0)
	m.rest.tints = {
		.Color   = color_0(p, "_Color", 1),
		.Shade   = color_0(p, "_ShadeColor", {.97, .81, .86, 1}),
		.Glow    = color_0(p, "_EmissionColor", {0, 0, 0, 1}),
		.Matcap  = 1,
		.Rim     = color_0(p, "_RimColor", {0, 0, 0, 1}),
		.Outline = color_0(p, "_OutlineColor", 0),
	}

	names := #partial [vrm.Map_Slot]string {
		.Color         = "_MainTex",
		.Normal        = "_BumpMap",
		.Glow          = "_EmissionMap",
		.Shade         = "_ShadeTexture",
		.Rim           = "_RimTexture",
		.Matcap        = "_SphereAdd",
		.Outline_Width = "_OutlineWidthTexture",
		.Scroll_Mask   = "_UvAnimMaskTexture",
	}
	for name, slot in names {
		index, has_map := p.textures[name]
		set_map(r, m, slot, texture_at(r, index) if has_map else nil, AS_IT_IS if slot == .Matcap else placing_0(p)) or_return
	}
	return .None
}

@(private, require_results)
read_unlit_0 :: proc(r: ^Reader, m: ^vrm.Material, p: Material_0) -> Error {
	color := p.vectors["_Color"] or_else 1
	m.order = BLENDED_ORDER
	switch p.shader {
	case "VRM/UnlitTransparent":
		m.veil = .Sheer
	case "VRM/UnlitTransparentZWrite":
		m.veil = .Dense
		m.order = 0
	case "VRM/UnlitCutout":
		m.cutoff = number_0(p, "_Cutoff", .5)
		if m.cutoff == 0 {
			m.cutoff = -1
		}
	}
	if m.veil != .None {
		m.rest.opacity = math.pow(color.a, 2.2)
	}
	m.rest.tints[.Color] = from_gamma(color)
	m.rest.tints[.Shade] = from_gamma(color)
	if index, ok := p.textures["_MainTex"]; ok {
		set_map(r, m, .Color, texture_at(r, index), placing_0(p)) or_return
		set_map(r, m, .Shade, texture_at(r, index), placing_0(p)) or_return
	}
	return .None
}

// Where the queue of each material of a VRM 0 puts it. Unity has thousands of queues,
// and VRM 1.0 ten on either side.
@(private, require_results)
queue_orders :: proc(properties: []Material_0) -> []int {
	Kind :: enum {
		Solid,
		Sheer,
		Dense,
	}
	kind_of :: proc(p: Material_0) -> Kind {
		if p.shader == "VRM/UnlitTransparentZWrite" {
			return .Dense
		}
		if "_ALPHABLEND_ON" in p.keywords || p.shader == "VRM/UnlitTransparent" {
			return .Dense if number_0(p, "_ZWrite", 0) == 1 else .Sheer
		}
		return .Solid
	}
	queues: [Kind][dynamic]int
	for &queue in queues {
		queue.allocator = context.temp_allocator
	}
	for p in properties {
		queue := &queues[kind_of(p)]
		if number, ok := p.render_queue.?; ok && !slice.contains(queue[:], number) {
			append(queue, number)
		}
	}
	orders := make([]int, len(properties), context.temp_allocator)
	for &queue in queues {
		slice.sort(queue[:])
	}
	for p, i in properties {
		number := p.render_queue.? or_continue
		kind := kind_of(p)
		place, _ := slice.linear_search(queues[kind][:], number)
		switch kind {
		case .Solid:
		case .Sheer: orders[i] = max(place - len(queues[kind]) + 1, -9)
		case .Dense: orders[i] = min(place, 9)
		}
	}
	return orders
}
