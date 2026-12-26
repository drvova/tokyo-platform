/*
Splats, meshes and triangles, and the math that draws them.

This file is compiled twice: as Odin, for the processor, and by shaders/ into WGSL, GLSL, HLSL,
MSL and TSL. The structs are what lies in the GPU's buffers, so both sides read the same bytes.
Procedures here hold definitions and a `return`, and call only each other and what shaders/ knows
of `core:math` and `core:math/linalg`. It stops at anything else.
*/
package shapes

import "core:math"
import "core:math/linalg"

// Standard deviations from the middle of a splat to its edge. 1% is left there.
CUT: f32 : 3
// Nothing nearer to the eye is drawn, in meters.
NEAREST: f32 : 0.05
// Pixels of a standard deviation at most. One that fills the picture costs too much.
WIDEST: f32 : 512

// What an entry point needs to know of the picture. Depth runs from 0 to 1 in clip space,
// either way. The last stage for OpenGL stretches that itself.
View :: struct {
	view, projection: matrix[4, 4]f32,
	viewport:         [2]f32, // In pixels.
	blur:             f32, // Variance of a pixel, in pixels squared. 0.1 suits a sharp picture.
	ambient:          f32,
	sun:              [3]f32, // Towards it.
	_:                f32,
}

// A Gaussian in space. Its covariance matrix is symmetric, so it has six numbers.
Splat :: struct {
	center:     [3]f32,
	color:      u32, // Red in the lowest byte, then green and blue, as in sRGB.
	variance:   [3]f32, // Along x, y and z.
	opacity:    f32, // In the middle.
	covariance: [3]f32, // Of x and y, x and z, y and z.
	_:          f32,
}

// Of a mesh, which has three indices for each triangle.
Vertex :: struct {
	position: [3]f32,
	color:    u32,
	normal:   [3]f32,
	_:        f32,
}

// One on its own, flat, with its corners counterclockwise.
Triangle :: struct {
	a:     [3]f32,
	color: u32,
	b:     [3]f32,
	_:     f32,
	c:     [3]f32,
	_:     f32,
}

Splat_Point :: struct {
	clip:  [4]f32,
	at:    [2]f32, // From the middle, in standard deviations.
	color: [4]f32,
}

Mesh_Point :: struct {
	clip:   [4]f32,
	normal: [3]f32,
	color:  [3]f32,
}

// In linear light.
linear_color :: proc "contextless" (color: u32) -> [3]f32 {
	c := [3]f32{f32(color & 255), f32((color >> 8) & 255), f32((color >> 16) & 255)} / 255
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878)
}

// The covariance matrix times `v`.
spread_along :: proc "contextless" (variance, covariance, v: [3]f32) -> [3]f32 {
	return [3]f32{
		variance.x * v.x + covariance.x * v.y + covariance.y * v.z,
		covariance.x * v.x + variance.y * v.y + covariance.z * v.z,
		covariance.y * v.x + covariance.z * v.y + variance.z * v.z,
	}
}

// Of a square from -1 to 1 in two triangles.
square_corner :: proc "contextless" (corner: u32) -> [2]f32 {
	return [2]f32{f32((u32(50) >> corner) & 1), f32((u32(44) >> corner) & 1)} * 2 - 1
}

// A Gaussian seen in perspective is nearly one on the screen, with the covariance J * C * J^T
// for the Jacobian J of the projection in its middle. `corner` is that of a square along the
// axes of that ellipse. After Kerbl et al., 3D Gaussian Splatting. A splat below the size of
// a pixel is widened and fades by as much, after Yu et al., Mip-Splatting.
splat_vertex :: proc "contextless" (corner: u32, splat: Splat, view: View) -> Splat_Point {
	p := view.view * [4]f32{splat.center.x, splat.center.y, splat.center.z, 1}
	depth := max(-p.z, NEAREST)
	right := [3]f32{view.view[0, 0], view.view[0, 1], view.view[0, 2]}
	up := [3]f32{view.view[1, 0], view.view[1, 1], view.view[1, 2]}
	back := [3]f32{view.view[2, 0], view.view[2, 1], view.view[2, 2]}
	focal := [2]f32{view.projection[0, 0], view.projection[1, 1]} * view.viewport * 0.5

	// The rows of the Jacobian, in pixels for each meter.
	row_x := (right + back * (p.x / depth)) * (focal.x / depth)
	row_y := (up + back * (p.y / depth)) * (focal.y / depth)
	along_x := spread_along(splat.variance, splat.covariance, row_x)
	along_y := spread_along(splat.variance, splat.covariance, row_y)
	xx := linalg.dot(row_x, along_x)
	xy := linalg.dot(row_y, along_x)
	yy := linalg.dot(row_y, along_y)
	wide_x := xx + view.blur
	wide_y := yy + view.blur
	extent := wide_x * wide_y - xy * xy
	fade := math.sqrt(max(xx * yy - xy * xy, 0) / extent)

	// Eigenvalues and the first eigenvector, from whichever row does not cancel out.
	mean := (wide_x + wide_y) * 0.5
	lean := (wide_x - wide_y) * 0.5
	radius := math.sqrt(lean * lean + xy * xy)
	major := math.sqrt(mean + radius)
	minor := math.sqrt(max(mean - radius, view.blur))
	axis := linalg.normalize([2]f32{lean + radius + 1e-9, xy} if lean >= 0 else [2]f32{xy, radius - lean})

	at := square_corner(corner) * CUT
	shift := axis * (at.x * min(major, WIDEST)) + [2]f32{-axis.y, axis.x} * (at.y * min(minor, WIDEST))
	clip := view.projection * p

	// Where the splat is on average behind each point of the screen, which is a plane. So a flat
	// one has the depth of its surface.
	back_x := linalg.dot(back, along_x)
	back_y := linalg.dot(back, along_y)
	nearer := ((wide_y * back_x - xy * back_y) * shift.x + (wide_x * back_y - xy * back_x) * shift.y) / extent
	z := min(p.z + nearer, -NEAREST)
	height := (view.projection[2, 2] * z + view.projection[2, 3]) / -z * clip.w

	is_seen := -p.z > NEAREST && abs(clip.x) < clip.w * 1.4 && abs(clip.y) < clip.w * 1.4
	place := clip.xy + shift * 2 / view.viewport * clip.w
	color := linear_color(splat.color)
	return Splat_Point{
		clip  = [4]f32{place.x, place.y, height, clip.w} if is_seen else [4]f32{0, 0, 2, 1},
		at    = at,
		color = [4]f32{color.x, color.y, color.z, splat.opacity * fade},
	}
}

// Its alpha is for blending over what is behind, from the farthest splat to the nearest.
splat_fragment :: proc "contextless" (p: Splat_Point) -> [4]f32 {
	return [4]f32{p.color.x, p.color.y, p.color.z, p.color.w * math.exp(linalg.dot(p.at, p.at) * -0.5)}
}

mesh_vertex :: proc "contextless" (v: Vertex, view: View) -> Mesh_Point {
	return Mesh_Point{
		clip   = view.projection * (view.view * [4]f32{v.position.x, v.position.y, v.position.z, 1}),
		normal = v.normal,
		color  = linear_color(v.color),
	}
}

triangle_vertex :: proc "contextless" (corner: u32, t: Triangle, view: View) -> Mesh_Point {
	bc := t.b if corner == 1 else t.c
	p := t.a if corner == 0 else bc
	return Mesh_Point{
		clip   = view.projection * (view.view * [4]f32{p.x, p.y, p.z, 1}),
		normal = linalg.normalize(linalg.cross(t.b - t.a, t.c - t.a)),
		color  = linear_color(t.color),
	}
}

mesh_fragment :: proc "contextless" (p: Mesh_Point, view: View) -> [4]f32 {
	light := view.ambient + max(linalg.dot(linalg.normalize(p.normal), view.sun), 0) * (1 - view.ambient)
	return [4]f32{p.color.x * light, p.color.y * light, p.color.z * light, 1}
}

// A splat with the middle and `fill` times the spread of a triangle, which is even all over
// it. Its variance is a twelfth of the squares of the way to each corner.
triangle_splat :: proc "contextless" (t: Triangle, fill, opacity: f32) -> Splat {
	center := (t.a + t.b + t.c) / 3
	a := t.a - center
	b := t.b - center
	c := t.c - center
	share := fill / 12
	return Splat{
		center     = center,
		color      = t.color,
		variance   = (a * a + b * b + c * c) * share,
		opacity    = opacity,
		covariance = [3]f32{
			a.x * a.y + b.x * b.y + c.x * c.y,
			a.x * a.z + b.x * b.z + c.x * c.z,
			a.y * a.z + b.y * b.z + c.y * c.z,
		} * share,
	}
}
