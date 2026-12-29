package model

import "core:math"
import "core:strings"

// What covers a part.
Finish :: union {
	Paint,
	^Material,
}

Paint :: struct {
	color:                Color,
	roughness, metalness: f64,
	glow:                 f64, // Times the color.
}

// Red, green and blue as in CSS, #rrggbb.
Color :: distinct u32

// Anything with a picture or a texture on it, that is transparent, or that grows.
Material :: struct {
	tint:                             [3]f64, // In linear light.
	opacity, roughness, metalness:    f64,
	glow:                             f64, // Times `glow_map`.
	relief:                           f64, // Strength of `normal_map`.
	depth:                            f64, // Meters that the red of `roughness_map` goes down. Zero for none.
	cells:                            [2]f64, // The columns and rows of tiles in the maps, which the shader shuffles. Zero for none.
	slides:                           f64, // Pictures next to each other in the maps, shown in turn. Zero for a single one.
	cutoff:                           f64, // Alpha up to which there is a hole. Zero for none.
	color_map, normal_map:            Texture,
	roughness_map, metalness_map:     Texture,
	glow_map:                         Texture,
	aging:                            f64, // Times the opacity and relief in 2126. Zero for none.
	scan:                             Scan,
	look:                             Look,
	organic, sways:                   bool,
	two_sided, transparent:           bool,
	decal:                            bool, // Wins against the surface that it lies on.
	colored_vertices:                 bool,
}

Look :: enum {
	Plain,
	Floor, // The renderer lays these two itself. They only cast shadows.
	Edge,
	Enamel,
	Steel, // Brushed, inside a machine. See `tray_geometry`.
	Facade, // One part for each bay, with windows where its map has little roughness.
	Crown,
	Ground_Cover,
	River_Grass,
	Pond,
}

Texture :: union {
	File,
	Picture,
}

// The name of a texture in public/textures.
File :: distinct string

// What `painter` has drawn, by number.
Picture_Id :: distinct i32

Picture :: struct {
	id:         Picture_Id,
	size:       [2]i32,
	srgb:       bool,
	repeats:    bool,
	anisotropy: i32,
}

@(private, require_results)
new_material :: proc(material: Material) -> ^Material {
	material := material
	if material.tint == 0 {
		material.tint = 1
	}
	if !material.transparent {
		material.opacity = 1
	}
	return new_clone(material)
}

// `seed` is for a picture that shares its generator with the parts around it, and is
// left as the drawing leaves it.
@(private, require_results)
picture :: proc(artwork: Artwork, seed: ^Random = nil, srgb := true, repeats := false, anisotropy: i32 = 4) -> Picture {
	unused: Random
	id, size := painter.paint(artwork, seed if seed != nil else &unused)
	return {id, size, srgb, repeats, anisotropy}
}

// A printed sign.
@(private, require_results)
label :: proc(artwork: Artwork, glow := 0.0, seed: ^Random = nil) -> ^Material {
	print := picture(artwork, seed, anisotropy = 8)
	return new_material({
		color_map = print,
		glow_map  = print if glow > 0 else nil,
		glow      = glow,
		roughness = .53,
	})
}

// Printed on paper that was folded, and that a century crumples.
@(private, require_results)
poster :: proc(artwork: Artwork, glow: f64) -> ^Material {
	print := label(artwork, glow)
	print.normal_map = File("paper-normal")
	print.relief = .45
	print.aging = 3
	return print
}

@(private, require_results)
concrete :: proc(name: string, tone: Color, roughness, relief: f64, scan: Scan, look := Look.Plain) -> ^Material {
	texture := File(name)
	return new_material({
		tint          = linear(tone),
		roughness     = roughness,
		color_map     = texture,
		roughness_map = texture,
		normal_map    = File(strings.concatenate({name, "-normal"})),
		relief        = relief,
		scan          = scan,
		look          = look,
	})
}

@(require_results)
linear :: proc(color: Color) -> (light: [3]f64) {
	for channel, i in ([3]Color{color >> 16, color >> 8 & 0xff, color & 0xff}) {
		c := f64(channel) / 255
		light[i] = c * .0773993808 if c < .04045 else math.pow(c * .9478672986 + .0521327014, 2.4)
	}
	return
}

@(private, require_results)
is_glass :: proc(finish: Finish) -> bool {
	material, ok := finish.(^Material)
	return ok && material.transparent
}

@(private, require_results)
glow_of :: proc(finish: Finish) -> f64 {
	switch f in finish {
	case Paint:
		return f.glow
	case ^Material:
		return f.glow
	}
	return 0
}
