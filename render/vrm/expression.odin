package vrm

import "core:math"

// The expressions that every avatar can have. Those that a file adds of its own are not
// read, as nothing would set them.
Preset :: enum {
	Aa,
	Ih,
	Ou,
	Ee,
	Oh,
	Blink,
	Blink_Left,
	Blink_Right,
	Happy,
	Angry,
	Sad,
	Relaxed,
	Surprised,
	Neutral,
	Look_Up,
	Look_Down,
	Look_Left,
	Look_Right,
}

Expression :: struct {
	exists:     bool,
	is_binary:  bool,
	weight:     f64, // Set it with `expression_set`.
	suppresses: [Expression_Group]Suppression,
	morphs:     []Morph_Bind,
	tints:      []Tint_Bind,
	places:     []Place_Bind,
}

Expression_Group :: enum {
	Blink,
	Look,
	Mouth,
}

// What an expression does to those in a group.
Suppression :: enum {
	None,
	Block, // Turns them off.
	Blend, // Takes its own weight away from theirs.
}

Morph_Bind :: struct {
	weights, morph: int,
	amount:         f64,
}

Tint_Bind :: struct {
	material: int,
	tint:     Tint,
	change:   Vector,
	opacity:  f64, // Changes with `tint`.
}

Place_Bind :: struct {
	material: int,
	slot:     Map_Slot,
	change:   Placing,
}

// Does nothing for an avatar without the expression.
expression_set :: proc "contextless" (m: ^Model, preset: Preset, weight: f64) {
	if m.expressions[preset].exists {
		m.expressions[preset].weight = math.saturate(weight)
	}
}

@(private, require_results)
expression_group :: proc "contextless" (preset: Preset) -> (group: Expression_Group, ok: bool) {
	#partial switch preset {
	case .Blink, .Blink_Left, .Blink_Right:               return .Blink, true
	case .Look_Up, .Look_Down, .Look_Left, .Look_Right:   return .Look, true
	case .Aa, .Ih, .Ou, .Ee, .Oh:                         return .Mouth, true
	}
	return
}

@(private)
expressions_apply :: proc(m: ^Model) {
	outputs: [Preset]f64
	shares := [Expression_Group]f64{.Blink = 1, .Look = 1, .Mouth = 1}
	for e, preset in m.expressions {
		outputs[preset] = f64(int(e.weight > .5)) if e.is_binary else e.weight
		for suppression, group in e.suppresses {
			switch suppression {
			case .None:
			case .Block: shares[group] -= f64(int(outputs[preset] > 0))
			case .Blend: shares[group] -= outputs[preset]
			}
		}
	}

	for e in m.expressions {
		for bind in e.morphs {
			m.weights[bind.weights][bind.morph] = 0
		}
	}
	for &material in m.materials {
		material.now = material.rest
	}
	for e, preset in m.expressions {
		weight := outputs[preset]
		if group, ok := expression_group(preset); ok {
			weight *= max(0, shares[group])
		}
		if e.is_binary && weight < 1 {
			weight = 0
		}
		if weight == 0 {
			continue
		}
		for bind in e.morphs {
			m.weights[bind.weights][bind.morph] += bind.amount * weight
		}
		for bind in e.tints {
			now := &m.materials[bind.material].now
			now.tints[bind.tint] += bind.change * weight
			now.opacity += bind.opacity * weight
		}
		for bind in e.places {
			placing := &m.materials[bind.material].now.placings[bind.slot]
			placing.offset += bind.change.offset * weight
			placing.scale += bind.change.scale * weight
		}
	}
}
