package render

import "../model"
import "../web"
import "core:math/linalg"
import "core:slice"
import "vendor:wgpu"
import "voxels"

// Light that bounces between the things on the screen, those around it and the train. The probes
// hold the light of the whole station at rest. This adds what they are too coarse for.
@(private)
Bounces :: struct {
	enabled:         bool, // Never on phones.
	layout:          wgpu.BindGroupLayout,
	gather, relight: wgpu.RenderPipeline,
	grids:           [Era]voxels.Grid, // Until they are on the GPU.
	cubes:           [Era]wgpu.Texture,
	views:           [Era]wgpu.TextureView,
}

// Match bounces.slang.
@(private = "file")
LOW :: [3]f32{-8, -1, -56}
@(private = "file")
COUNT :: [3]int{64, 24, 448}
@(private = "file")
CUBE :: .25
@(private = "file")
LEVELS :: 4

@(private)
bounces_init :: proc(b: ^Bounces) {
	b.enabled = .Memory not_in r.limits
	if !b.enabled {
		return
	}
	b.layout = bind_group_layout({
		uniform_entry(0),
		depth_texture_entry(1),
		texture_entry(2, ._2D),
		texture_entry(3, ._2D),
		texture_entry(4, ._3D),
	})
	b.gather = create_pipeline(
		POST_SHADER + #load("facing.wgsl", string) + #load("generated/bounces.wgsl", string) + #load("bounces.wgsl", string),
		{r.frame_layout, b.layout}, {}, SCENE_FORMAT, false, "gather",
	)
	b.relight = create_pipeline(
		POST_SHADER + #load("facing.wgsl", string) + #load("relight.wgsl", string),
		{r.frame_layout, r.post.antialias_layout}, {}, SCENE_FORMAT, false,
	)
	for &texture, era in b.cubes {
		texture = create_texture(
			.RGBA8Unorm,
			{u32(COUNT.x) * 2, u32(COUNT.y), u32(COUNT.z)},
			LEVELS,
			._3D,
		)
		b.views[era] = wgpu.TextureCreateView(texture)
	}
}

// Let a mesh that stands still stop light, and send it on. The same are left out as in
// scripts/bake/scene.odin, as what only the cubes knew of would darken all that is near it.
@(private)
bounces_add :: proc(b: ^Bounces, mesh: model.Mesh, era: Era) {
	m := mesh.material
	if !b.enabled || m.transparent || m.cutoff > 0 || m.decal || m.look == .Pond || m.look == .River_Grass {
		return
	}
	grid := &b.grids[era]
	if grid.cells == nil {
		grid^ = voxels.make_grid(LOW, CUBE, COUNT)
	}
	// What the pictures and photographs of the station reflect on average. Reading each back
	// from the browser would hold up the page for longer than the difference is worth.
	PICTURED :: .34
	tint: [3]f32 = 1
	if !mesh.painted {
		tint = linalg.to_f32(m.tint) * f32(1 - .52 * m.metalness)
		if m.color_map != nil {
			tint *= PICTURED
		}
	}
	if era == .Future && !m.organic {
		tint *= {.71, .74, .62} // As in scripts/bake/scene.odin.
	}
	first := 0
	run := 0
	runs := make([]u16, len(mesh.positions))
	defer delete(runs)
	for r in mesh.runs {
		slice.fill(runs[first:][:r.vertices], u16(run))
		first += r.vertices
		run += 1
	}
	for i := 0; i < len(mesh.indices); i += 3 {
		corner := mesh.indices[i]
		color := tint
		glow: [3]f32
		if mesh.painted {
			paint := mesh.runs[runs[corner]].paint
			color *= linalg.to_f32(model.linear(paint.color)) * f32(1 - .52 * paint.metalness)
			glow = color * f32(paint.glow)
		} else if m.colored_vertices {
			color *= mesh.colors[corner]
		}
		voxels.add_triangle(grid, {
			mesh.positions[corner],
			mesh.positions[mesh.indices[i + 1]],
			mesh.positions[mesh.indices[i + 2]],
		}, color, glow)
	}
}

// Hand all that was added over to the GPU.
@(private)
bounces_fill :: proc(b: ^Bounces, era: Era, webgl: bool) {
	if b.grids[era].cells == nil {
		return
	}
	images := voxels.images(b.grids[era], LEVELS)
	size := [3]u32{u32(COUNT.x) * 2, u32(COUNT.y), u32(COUNT.z)}
	for image, level in images {
		if webgl {
			web.call(web.global, "stationCubes", f64(era), f64(level), f64(LEVELS), f64(size.x), f64(size.y), f64(size.z), slice.to_bytes(image))
		} else {
			write_texture(b.cubes[era], u32(level), slice.to_bytes(image), size.x * 4, size.y, {size.x, size.y, size.z})
		}
		size /= 2
		delete(image)
	}
	delete(images)
	voxels.delete_grid(b.grids[era])
	b.grids[era] = {}
}
