package reader

// The parts of the VRM extensions that are read here. What a file can leave out is a
// `Maybe` where it does not default to zero.

@(private)
Object_3 :: struct {
	x, y, z: f64,
}

// https://github.com/vrm-c/vrm-specification/tree/master/specification/VRMC_vrm-1.0
@(private)
File_1 :: struct {
	spec_version: string `json:"specVersion"`,
	humanoid:     struct {
		human_bones: map[string]Bone_Entry `json:"humanBones"`,
	},
	look_at:      Maybe(Look_1) `json:"lookAt"`,
	expressions:  Maybe(struct {
		preset: map[string]Expression_1,
	}),
}

@(private)
Look_1 :: struct {
	type:             string,
	inner:            Range_1 `json:"rangeMapHorizontalInner"`,
	outer:            Range_1 `json:"rangeMapHorizontalOuter"`,
	down:             Range_1 `json:"rangeMapVerticalDown"`,
	up:               Range_1 `json:"rangeMapVerticalUp"`,
}

@(private)
Range_1 :: struct {
	limit: Maybe(f64) `json:"inputMaxValue"`,
	scale: Maybe(f64) `json:"outputScale"`,
}

@(private)
Expression_1 :: struct {
	is_binary:      bool `json:"isBinary"`,
	override_blink: string `json:"overrideBlink"`,
	override_look:  string `json:"overrideLookAt"`,
	override_mouth: string `json:"overrideMouth"`,
	morphs:         []struct {
		node, index: Maybe(int),
		weight:      Maybe(f64),
	} `json:"morphTargetBinds"`,
	tints:          []struct {
		material: Maybe(int),
		type:     string,
		target:   [4]f64 `json:"targetValue"`,
	} `json:"materialColorBinds"`,
	places:         []struct {
		material: Maybe(int),
		offset:   Maybe([2]f64),
		scale:    Maybe([2]f64),
	} `json:"textureTransformBinds"`,
}

// https://github.com/vrm-c/vrm-specification/tree/master/specification/VRMC_springBone-1.0
@(private)
Springs_1 :: struct {
	spec_version:    string `json:"specVersion"`,
	colliders:       []struct {
		node:       Maybe(int),
		shape:      Shape_1,
		extensions: struct {
			extended: Maybe(struct {
				spec_version: string `json:"specVersion"`,
				shape:        Shape_1,
			}) `json:"VRMC_springBone_extended_collider"`,
		},
	},
	collider_groups: []struct {
		colliders: []int,
	} `json:"colliderGroups"`,
	springs:         []struct {
		joints:          []Joint_1,
		collider_groups: []int `json:"colliderGroups"`,
		center:          Maybe(int),
	},
}

@(private)
Shape_1 :: struct {
	sphere:  Maybe(struct {
		offset: [3]f64,
		radius: f64,
		inside: bool,
	}),
	capsule: Maybe(struct {
		offset, tail: [3]f64,
		radius:       f64,
		inside:       bool,
	}),
	plane:   Maybe(struct {
		offset: [3]f64,
		normal: Maybe([3]f64),
	}),
}

@(private)
Joint_1 :: struct {
	node:          Maybe(int),
	hit_radius:    f64 `json:"hitRadius"`,
	stiffness:     Maybe(f64),
	drag:          Maybe(f64) `json:"dragForce"`,
	gravity_power: f64 `json:"gravityPower"`,
	gravity:       Maybe([3]f64) `json:"gravityDir"`,
	extensions:    struct {
		limit: Maybe(struct {
			spec_version: string `json:"specVersion"`,
			limit:        struct {
				cone, hinge: Maybe(struct {
					angle:    f64,
					rotation: Maybe([4]f64),
				}),
				spherical:   Maybe(struct {
					pitch, yaw: f64,
					rotation:   Maybe([4]f64),
				}),
			},
		}) `json:"VRMC_springBone_limit"`,
	},
}

// https://github.com/vrm-c/vrm-specification/tree/master/specification/VRMC_node_constraint-1.0
@(private)
Constraint_1 :: struct {
	spec_version: string `json:"specVersion"`,
	constraint:   struct {
		roll:     Maybe(struct {
			source: Maybe(int),
			axis:   string `json:"rollAxis"`,
			weight: Maybe(f64),
		}),
		aim:      Maybe(struct {
			source: Maybe(int),
			axis:   string `json:"aimAxis"`,
			weight: Maybe(f64),
		}),
		rotation: Maybe(struct {
			source: Maybe(int),
			weight: Maybe(f64),
		}),
	},
}

// https://github.com/vrm-c/vrm-specification/tree/master/specification/VRMC_materials_mtoon-1.0
@(private)
Toon_1 :: struct {
	spec_version:         string `json:"specVersion"`,
	writes_depth:         bool `json:"transparentWithZWrite"`,
	order:                int `json:"renderQueueOffsetNumber"`,
	shade:                [3]f64 `json:"shadeColorFactor"`,
	shade_map:            Maybe(Map_1) `json:"shadeMultiplyTexture"`,
	shift:                f64 `json:"shadingShiftFactor"`,
	shift_map:            Maybe(Map_1) `json:"shadingShiftTexture"`,
	toony:                Maybe(f64) `json:"shadingToonyFactor"`,
	matcap:               Maybe([3]f64) `json:"matcapFactor"`,
	matcap_map:           Maybe(Map_1) `json:"matcapTexture"`,
	rim:                  [3]f64 `json:"parametricRimColorFactor"`,
	rim_map:              Maybe(Map_1) `json:"rimMultiplyTexture"`,
	rim_lit:              Maybe(f64) `json:"rimLightingMixFactor"`,
	rim_power:            Maybe(f64) `json:"parametricRimFresnelPowerFactor"`,
	rim_lift:             f64 `json:"parametricRimLiftFactor"`,
	outline:              string `json:"outlineWidthMode"`,
	outline_width:        f64 `json:"outlineWidthFactor"`,
	outline_width_map:    Maybe(Map_1) `json:"outlineWidthMultiplyTexture"`,
	outline_color:        [3]f64 `json:"outlineColorFactor"`,
	outline_lit:          Maybe(f64) `json:"outlineLightingMixFactor"`,
	scroll_mask:          Maybe(Map_1) `json:"uvAnimationMaskTexture"`,
	scroll_x:             f64 `json:"uvAnimationScrollXSpeedFactor"`,
	scroll_y:             f64 `json:"uvAnimationScrollYSpeedFactor"`,
	turn:                 f64 `json:"uvAnimationRotationSpeedFactor"`,
}

@(private)
Map_1 :: struct {
	index:      Maybe(int),
	scale:      Maybe(f64),
	extensions: struct {
		transform: Maybe(struct {
			offset:   [2]f64,
			scale:    Maybe([2]f64),
			rotation: f64,
		}) `json:"KHR_texture_transform"`,
	},
}

// What `KHR_materials_emissive_strength` took the place of.
@(private)
Glow_Strength_1 :: struct {
	strength: Maybe(f64) `json:"emissiveMultiplier"`,
}

// https://github.com/vrm-c/vrm-specification/tree/master/specification/0.0
@(private)
File_0 :: struct {
	humanoid:            struct {
		human_bones: []Bone_Entry `json:"humanBones"`,
	},
	first_person:        Maybe(Look_0) `json:"firstPerson"`,
	expressions:         Maybe(struct {
		groups: []Expression_0 `json:"blendShapeGroups"`,
	}) `json:"blendShapeMaster"`,
	springs:             Springs_0 `json:"secondaryAnimation"`,
	material_properties: []Material_0 `json:"materialProperties"`,
}

@(private)
Look_0 :: struct {
	type:             string `json:"lookAtTypeName"`,
	inner:            Range_0 `json:"lookAtHorizontalInner"`,
	outer:            Range_0 `json:"lookAtHorizontalOuter"`,
	down:             Range_0 `json:"lookAtVerticalDown"`,
	up:               Range_0 `json:"lookAtVerticalUp"`,
}

@(private)
Range_0 :: struct {
	limit: Maybe(f64) `json:"xRange"`,
	scale: Maybe(f64) `json:"yRange"`,
}

@(private)
Expression_0 :: struct {
	preset:    string `json:"presetName"`,
	is_binary: bool `json:"isBinary"`,
	morphs:    []struct {
		mesh, index: Maybe(int),
		weight:      Maybe(f64), // In percent.
	} `json:"binds"`,
	materials: []struct {
		material: string `json:"materialName"`,
		property: string `json:"propertyName"`,
		target:   [4]f64 `json:"targetValue"`,
	} `json:"materialValues"`,
}

@(private)
Springs_0 :: struct {
	groups:          []struct {
		stiffness:       Maybe(f64) `json:"stiffiness"`, // As it is spelled there.
		gravity_power:   f64 `json:"gravityPower"`,
		gravity:         Maybe(Object_3) `json:"gravityDir"`,
		drag:            Maybe(f64) `json:"dragForce"`,
		center:          Maybe(int),
		hit_radius:      f64 `json:"hitRadius"`,
		bones:           []int,
		collider_groups: []int `json:"colliderGroups"`,
	} `json:"boneGroups"`,
	collider_groups: []struct {
		node:      Maybe(int),
		colliders: []struct {
			offset: Object_3,
			radius: f64,
		},
	} `json:"colliderGroups"`,
}

// By the names that Unity's shaders have for them.
@(private)
Material_0 :: struct {
	shader:       string,
	render_queue: Maybe(int) `json:"renderQueue"`,
	floats:       map[string]f64 `json:"floatProperties"`,
	vectors:      map[string][4]f64 `json:"vectorProperties"`,
	textures:     map[string]int `json:"textureProperties"`,
	keywords:     map[string]bool `json:"keywordMap"`,
}
