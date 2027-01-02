package art

import "../model"
import "../web"
import "core:fmt"
import "core:math"
import "core:strings"

// A canvas of the page, by number.
Canvas :: model.Picture_Id

// Red, green, blue and opacity as in CSS, #rrggbbaa.
@(private)
Color :: distinct u32

@(private)
Stop :: struct {
	at:    f64, // From 0 to 1 along a gradient.
	color: Color,
}

@(private)
Align :: enum {
	Start,
	Center,
}

@(private)
Baseline :: enum {
	Alphabetic,
	Middle,
}

@(private)
Photo :: enum {
	Train,
	Ramen,
	Foliage,
	Sprays,
	Scuffs,
}

@(private, rodata)
photo_files := [Photo]string {
	.Train = "station/train.webp",
	.Ramen = "station/ramen.webp",
	.Foliage = "station/foliage.png",
	.Sprays = "station/sprays.png",
	.Scuffs = "station/scuffs.png",
}

// The CanvasRenderingContext2D of each canvas, by number.
@(private)
contexts: [dynamic]web.Value

@(private)
photos: [Photo]web.Value

// Has to have answered before anything is painted.
load_photos :: proc(data: rawptr, done, failed: web.Answer) {
	decoded := web.list()
	for file, photo in photo_files {
		image := web.construct("Image")
		web.set(image, "src", file)
		photos[photo] = web.keep(image)
		web.call(decoded, "push", web.ask(image, "decode"))
	}
	web.then(web.ask(web.get(web.global, "Promise"), "all", decoded), data, done, failed)
}

// The element of the page.
@(require_results)
element :: proc(c: Canvas) -> web.Value {
	return web.get(contexts[c], "canvas")
}

// Below is what the canvas of the browser does, which has the fonts for Japanese. As there,
// y points down and colors, fonts and transforms stay until they are changed.

@(private)
new_canvas :: proc(width, height: i32) -> Canvas {
	canvas := web.ask(web.get(web.global, "document"), "createElement", "canvas")
	web.set(canvas, "width", f64(width))
	web.set(canvas, "height", f64(height))
	append(&contexts, web.keep(web.ask(canvas, "getContext", "2d")))
	return Canvas(len(contexts) - 1)
}

// Copies RGBA rows, from the top.
@(private, require_results)
read_canvas :: proc(c: Canvas) -> []byte {
	canvas := element(c)
	image := web.ask(contexts[c], "getImageData", 0, 0, web.get_number(canvas, "width"), web.get_number(canvas, "height"))
	return web.bytes(web.get(image, "data"))
}

@(private)
save :: proc(c: Canvas) {web.call(contexts[c], "save")}
@(private)
restore :: proc(c: Canvas) {web.call(contexts[c], "restore")}
@(private)
translate :: proc(c: Canvas, x, y: f64) {web.call(contexts[c], "translate", x, y)}
@(private)
rotate :: proc(c: Canvas, angle: f64) {web.call(contexts[c], "rotate", angle)}
@(private)
scale :: proc(c: Canvas, x, y: f64) {web.call(contexts[c], "scale", x, y)}
// Moves what is below the origin by `x` for each pixel down.
@(private)
shear :: proc(c: Canvas, x: f64) {web.call(contexts[c], "transform", 1, 0, x, 1, 0, 0)}

@(private)
fill_color :: proc(c: Canvas, color: Color) {
	web.set(contexts[c], "fillStyle", css(color))
}
@(private)
fill_linear :: proc(c: Canvas, x0, y0, x1, y1: f64, stops: []Stop) {
	fill_gradient(c, web.ask(contexts[c], "createLinearGradient", x0, y0, x1, y1), stops)
}
@(private)
fill_radial :: proc(c: Canvas, x0, y0, radius0, x1, y1, radius1: f64, stops: []Stop) {
	fill_gradient(c, web.ask(contexts[c], "createRadialGradient", x0, y0, radius0, x1, y1, radius1), stops)
}
@(private="file")
fill_gradient :: proc(c: Canvas, gradient: web.Value, stops: []Stop) {
	for stop in stops {
		web.call(gradient, "addColorStop", stop.at, css(stop.color))
	}
	web.set(contexts[c], "fillStyle", gradient)
}
@(private)
stroke_color :: proc(c: Canvas, color: Color) {
	web.set(contexts[c], "strokeStyle", css(color))
}
@(private="file", require_results)
css :: proc(color: Color) -> string {
	return fmt.tprintf("#%08x", u32(color))
}
@(private)
line_width :: proc(c: Canvas, width: f64) {web.set(contexts[c], "lineWidth", width)}
@(private)
round_caps :: proc(c: Canvas) {web.set(contexts[c], "lineCap", "round")}
@(private)
opacity :: proc(c: Canvas, opacity: f64) {web.set(contexts[c], "globalAlpha", opacity)}
// From now on, make holes instead of drawing.
@(private)
erase :: proc(c: Canvas) {web.set(contexts[c], "globalCompositeOperation", "destination-out")}

@(private)
fill_rect :: proc(c: Canvas, x, y, width, height: f64) {web.call(contexts[c], "fillRect", x, y, width, height)}
@(private)
stroke_rect :: proc(c: Canvas, x, y, width, height: f64) {web.call(contexts[c], "strokeRect", x, y, width, height)}
@(private)
clip_rect :: proc(c: Canvas, x, y, width, height: f64) {
	begin_path(c)
	web.call(contexts[c], "rect", x, y, width, height)
	clip(c)
}

@(private)
begin_path :: proc(c: Canvas) {web.call(contexts[c], "beginPath")}
@(private)
close_path :: proc(c: Canvas) {web.call(contexts[c], "closePath")}
@(private)
move_to :: proc(c: Canvas, x, y: f64) {web.call(contexts[c], "moveTo", x, y)}
@(private)
line_to :: proc(c: Canvas, x, y: f64) {web.call(contexts[c], "lineTo", x, y)}
@(private)
curve_to :: proc(c: Canvas, control_x, control_y, x, y: f64) {
	web.call(contexts[c], "quadraticCurveTo", control_x, control_y, x, y)
}
@(private)
bezier_to :: proc(c: Canvas, control_x0, control_y0, control_x1, control_y1, x, y: f64) {
	web.call(contexts[c], "bezierCurveTo", control_x0, control_y0, control_x1, control_y1, x, y)
}
@(private)
arc :: proc(c: Canvas, x, y, radius, from, to: f64) {web.call(contexts[c], "arc", x, y, radius, from, to)}
@(private)
ellipse :: proc(c: Canvas, x, y, radius_x, radius_y, angle: f64) {
	web.call(contexts[c], "ellipse", x, y, radius_x, radius_y, angle, 0, math.TAU)
}
@(private)
round_rect :: proc(c: Canvas, x, y, width, height, radius: f64) {
	web.call(contexts[c], "roundRect", x, y, width, height, radius)
}
@(private)
fill :: proc(c: Canvas) {web.call(contexts[c], "fill")}
@(private)
stroke :: proc(c: Canvas) {web.call(contexts[c], "stroke")}
@(private)
clip :: proc(c: Canvas) {web.call(contexts[c], "clip")}

@(private)
font :: proc(c: Canvas, weight: i32, size: f64, family: string) {
	web.set(contexts[c], "font", fmt.tprintf("%d %vpx %s", weight, size, family))
	pen = {weight, size, strings.contains(family, "Mincho")}
}
@(private)
align :: proc(c: Canvas, align: Align, baseline: Baseline) {
	web.set(contexts[c], "textAlign", "center" if align == .Center else "start")
	web.set(contexts[c], "textBaseline", "middle" if baseline == .Middle else "alphabetic")
}
// What the last font was.
@(private="file")
pen: struct {
	weight: i32,
	size:   f64,
	serif:  bool,
}

// The letters that stand out of each picture that has any.
@(private)
prints: map[Canvas][dynamic]model.Print

@(private, require_results)
raised_letters :: proc(picture: model.Picture_Id) -> []model.Print {
	return prints[picture][:]
}

// Write with the letters of the model, if it has all of them.
@(private="file", require_results)
carve :: proc(c: Canvas, words: string, x, y, most: f64) -> bool {
	LIGHTEST :: 600
	if c not_in prints || pen.weight < LIGHTEST {
		return false
	}
	space :: proc(character: rune) -> (width: f64, ok: bool) {
		switch character {
		case ' ': return .28, true
		case '　': return 1, true
		}
		return
	}
	width: f64
	for character in words {
		blank, is_blank := space(character)
		if letter, ok := model.find_letter(character, pen.serif); ok {
			width += letter.advance
		} else if is_blank {
			width += blank
		} else {
			return false
		}
	}
	context_2d := contexts[c]
	em := [2]f64{min(pen.size, most / width), pen.size}
	at := [2]f64{x, y}
	if web.get_text(context_2d, "textAlign") == "center" {
		at.x -= width * em.x / 2
	}
	if web.get_text(context_2d, "textBaseline") == "middle" {
		at.y += .38 * em.y
	}
	// None of the pictures turns its letters.
	transform := web.ask(context_2d, "getTransform")
	scale := [2]f64{web.get_number(transform, "a"), web.get_number(transform, "d")}
	origin := [2]f64{web.get_number(transform, "e"), web.get_number(transform, "f")}
	// A pixel beyond the fronts, or the background would show through at the edges of the solid
	// letters. More would close the narrow openings of kanji.
	save(c)
	web.set(context_2d, "strokeStyle", web.get_text(context_2d, "fillStyle"))
	web.set(context_2d, "lineJoin", "round")
	line_width(c, 2)
	for character in words {
		letter, ok := model.find_letter(character, pen.serif)
		if !ok {
			blank, _ := space(character)
			at.x += blank * em.x
			continue
		}
		begin_path(c)
		for corners in letter.front {
			for p, i in corners {
				if i == 0 {
					move_to(c, at.x + p.x * em.x, at.y - p.y * em.y)
				} else {
					line_to(c, at.x + p.x * em.x, at.y - p.y * em.y)
				}
			}
			close_path(c)
		}
		fill(c)
		stroke(c)
		append(&prints[c], model.Print{letter, at * scale + origin, em * scale})
		at.x += letter.advance * em.x
	}
	restore(c)
	return true
}

// Squeezed to `most` pixels if it is wider.
@(private)
text :: proc(c: Canvas, words: string, x, y: f64, most := max(f64)) {
	if carve(c, words, x, y, most) {
		return
	}
	web.call(contexts[c], "fillText", words, x, y, most)
}

@(private)
draw_photo :: proc(c: Canvas, photo: Photo, x, y, width, height: f64) {
	web.call(contexts[c], "drawImage", photos[photo], x, y, width, height)
}
// Stretches a part of another canvas.
@(private)
draw_canvas :: proc(c, source: Canvas, from_x, from_y, from_width, from_height, x, y, width, height: i32) {
	web.call(
		contexts[c], "drawImage", element(source),
		f64(from_x), f64(from_y), f64(from_width), f64(from_height),
		f64(x), f64(y), f64(width), f64(height),
	)
}
