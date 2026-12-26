package art

import "../model"

// A canvas of the page, by number.
Canvas :: model.Picture_Id

// Red, green, blue and opacity as in CSS, #rrggbbaa.
@(private)
Color :: distinct u32

// Matches `stops` in src/canvas.ts.
@(private)
Stop :: struct {
	at:    f64, // From 0 to 1 along a gradient.
	color: Color,
}

@(private)
Align :: enum i32 {
	Start,
	Center,
}

@(private)
Baseline :: enum i32 {
	Alphabetic,
	Middle,
}

// In the order of `photos` in src/canvas.ts, which have to be there before they are drawn.
@(private)
Photo :: enum i32 {
	Train,
	Ramen,
}

foreign import canvas "canvas"

// The CanvasRenderingContext2D of the browser, which has the fonts for Japanese. As there,
// y points down and colors, fonts and transforms stay until they are changed.
@(default_calling_convention = "contextless", private)
foreign canvas {
	new_canvas :: proc(width, height: i32) -> Canvas ---
	// Frees every canvas there is.
	clear_canvases :: proc() ---
	// Copies RGBA rows, from the top.
	read_canvas :: proc(c: Canvas, rgba: [^]byte) ---

	save :: proc(c: Canvas) ---
	restore :: proc(c: Canvas) ---
	translate :: proc(c: Canvas, x, y: f64) ---
	rotate :: proc(c: Canvas, angle: f64) ---
	scale :: proc(c: Canvas, x, y: f64) ---
	// Moves what is below the origin by `x` for each pixel down.
	shear :: proc(c: Canvas, x: f64) ---

	fill_color :: proc(c: Canvas, color: Color) ---
	fill_linear :: proc(c: Canvas, x0, y0, x1, y1: f64, stops: []Stop) ---
	fill_radial :: proc(c: Canvas, x0, y0, radius0, x1, y1, radius1: f64, stops: []Stop) ---
	stroke_color :: proc(c: Canvas, color: Color) ---
	line_width :: proc(c: Canvas, width: f64) ---
	round_caps :: proc(c: Canvas) ---
	opacity :: proc(c: Canvas, opacity: f64) ---
	// From now on, make holes instead of drawing.
	erase :: proc(c: Canvas) ---

	fill_rect :: proc(c: Canvas, x, y, width, height: f64) ---
	stroke_rect :: proc(c: Canvas, x, y, width, height: f64) ---
	clip_rect :: proc(c: Canvas, x, y, width, height: f64) ---

	begin_path :: proc(c: Canvas) ---
	close_path :: proc(c: Canvas) ---
	move_to :: proc(c: Canvas, x, y: f64) ---
	line_to :: proc(c: Canvas, x, y: f64) ---
	curve_to :: proc(c: Canvas, control_x, control_y, x, y: f64) ---
	bezier_to :: proc(c: Canvas, control_x0, control_y0, control_x1, control_y1, x, y: f64) ---
	arc :: proc(c: Canvas, x, y, radius, from, to: f64) ---
	ellipse :: proc(c: Canvas, x, y, radius_x, radius_y, angle: f64) ---
	round_rect :: proc(c: Canvas, x, y, width, height, radius: f64) ---
	fill :: proc(c: Canvas) ---
	stroke :: proc(c: Canvas) ---
	clip :: proc(c: Canvas) ---

	font :: proc(c: Canvas, weight: i32, size: f64, family: string) ---
	align :: proc(c: Canvas, align: Align, baseline: Baseline) ---
	// Squeezed to `most` pixels if it is wider.
	text :: proc(c: Canvas, words: string, x, y: f64, most := max(f64)) ---

	draw_photo :: proc(c: Canvas, photo: Photo, x, y, width, height: f64) ---
	// Stretches a part of another canvas.
	draw_canvas :: proc(c, source: Canvas, from_x, from_y, from_width, from_height, x, y, width, height: i32) ---
}
