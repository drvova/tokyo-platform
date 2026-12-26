#+build js
package station

// Splats and meshes that the visitor drops, as PLY files.

import "../render"
import "../shapes"
import "../ui"
import "../web"
import "core:math"

@(private)
shape_load :: proc(file: web.Value) {
	s.shape_request += 1
	ui.show_avatar(.Loading_Shape)
	clear_notice()
	web.then(web.ask(file, "arrayBuffer"), rawptr(uintptr(s.shape_request)), on_shape, on_no_shape)
}

@(private="file")
on_shape :: proc(request: rawptr, buffer: web.Value) {
	if s.shape_request != int(uintptr(request)) {
		return // The visitor has dropped another in the meantime.
	}
	file := web.bytes(buffer)
	defer delete(file)
	shape, problem := shapes.read_ply(file)
	if problem != .None {
		web.warn("PLY load failed", web.construct("Error", shapes.problem_texts[problem]))
		ui.show_avatar(.Shape_Too_Large if problem == .Too_Large else .Shape_Failed)
		clear_notice(5000)
		return
	}
	// In front of the player, with room before the widest shape.
	AWAY :: 2.6
	o := &s.world.output
	floor := [3]f32{f32(o.x - math.sin(o.view_yaw) * AWAY), f32(o.y), f32(o.z - math.cos(o.view_yaw) * AWAY)}
	shapes.stand(&shape, floor)
	render.show_shape(shape)
	ui.show_avatar(nil)
}

@(private="file")
on_no_shape :: proc(request: rawptr, error: web.Value) {
	if s.shape_request == int(uintptr(request)) {
		web.warn("PLY load failed", error)
		ui.show_avatar(.Shape_Failed)
		clear_notice(5000)
	}
}
