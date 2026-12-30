#+build js
package station

// What the page shows around the picture, and its settings.

import "../render"
import "../ui"
import "../web"
import "core:math"
import "core:strconv"

// Those of index.html that are used again and again.
@(private)
Elements :: struct {
	document, body, canvas:              web.Value,
	reflections, way_back, return_hint:  web.Value,
	stick, stick_knob:                   web.Value,
	stats_button, stats_switch, perf:    web.Value,
	pixel_ratio, crouch, mute, progress: web.Value,
	camera_status, retry, center_face:   web.Value,
	offer, drink, keep:                  web.Value,
	peek:                                f64, // The timer that hides the reflections again.
}

// What localStorage remembers.
@(private="file")
TRAVEL_KEY :: "koenji.travelUsed"
@(private="file")
RATIO_KEY  :: "koenji.pixelRatio"

@(private)
page_init :: proc() {
	kept :: proc(id: string) -> web.Value {
		return web.keep(web.element(id))
	}
	s.document = web.keep(web.get(web.global, "document"))
	s.body = web.keep(web.get(s.document, "body"))
	s.canvas = web.keep(web.ask(s.document, "querySelector", "canvas"))
	s.progress = web.keep(web.ask(s.document, "querySelector", ".line"))
	s.reflections = kept("reflections")
	s.way_back = kept("mobileCross")
	s.return_hint = kept("returnHint")
	s.stick = kept("stick")
	s.stick_knob = kept("stickKnob")
	s.stats_button = kept("btnPerf")
	s.stats_switch = kept("toggleStats")
	s.perf = kept("perf")
	s.pixel_ratio = kept("pixelRatio")
	s.crouch = kept("btnCrouch")
	s.mute = kept("btnMute")
	s.camera_status = kept("cameraStatus")
	s.retry = kept("retryCamera")
	s.center_face = kept("centerFace")
	s.offer = kept("offer")
	s.drink = kept("drink")
	s.keep = kept("keep")

	s.is_helping = true
	set_class(s.body, "mobile", s.is_phone)
	on_click(web.element("ssr"), proc() {reflect(false)})
	on_click(web.element("planar"), proc() {reflect(true)})
	reflect(false)
	ui.start(language(), s.is_phone, s.starts_later, remembered(TRAVEL_KEY) == "1")
	web.listen(web.global, "languagechange", proc(_: rawptr, _: web.Value) {
		ui.speak(language())
	})
}

// The script in index.html chooses it, for the loading sign.
@(private="file")
language :: proc() -> ui.Language {
	return .Japanese if web.get_text(web.get(s.document, "documentElement"), "lang") == "ja" else .English
}

@(private)
page_ready :: proc() {
	web.set(web.element("cross"), "disabled", false)
	set_attribute(web.element("touchUI"), "aria-hidden", !s.is_phone)
	set_class(s.body, "ready", true)
}

@(private)
show_progress :: proc(percent: f64) {
	web.call(web.get(s.progress, "style"), "setProperty", "--progress", percent / 100)
	web.call(s.progress, "setAttribute", "aria-valuenow", math.round(percent))
}

@(private)
show :: proc(shows: ui.Shows) {
	web.set(s.reflections, "hidden", s.webgl || .Reflections not_in shows)
	web.set(s.way_back, "hidden", .Way_Back not_in shows)
	set_class(s.return_hint, "show", .Return_Hint in shows)
	set_class(s.body, "travel", .Date in shows)
	web.set(s.offer, "hidden", .Offer not_in shows)
	set_class(s.body, "aiming", .Aim in shows)
	web.set(s.drink, "hidden", .Drink not_in shows)
	web.set(s.keep, "hidden", .Keep not_in shows)
	web.set(s.keep, "disabled", .Keeps not_in shows)
}

// Tell why the station does not open, unless it is known already.
@(private)
fail :: proc(failure: render.Failure) {
	if s.is_lost {
		return
	}
	s.is_lost = failure == .Lost
	templates := [render.Failure]string{
		.Unavailable = "webgpuFailure",
		.Lost        = "lostFailure",
		.Mistake     = "loadFailure",
	}
	message := web.ask(web.get(web.element(templates[failure]), "content"), "cloneNode", true)
	web.call(web.element("status"), "replaceChildren", message)
	set_class(web.element("loading"), "failed", true)
}

@(private)
help :: proc(shown: bool) {
	s.is_helping = shown
	set_class(s.body, "help", shown)
}

@(private)
remember_travel :: proc() {
	ui.travelled()
	remember(TRAVEL_KEY, "1")
}

@(private="file")
reflect :: proc(mirrors: bool) {
	s.mirrors = mirrors
	set_attribute(web.element("ssr"), "aria-pressed", !mirrors)
	set_attribute(web.element("planar"), "aria-pressed", mirrors)
}

@(private)
toggle_reflections :: proc() {
	if web.get_bool(s.reflections, "hidden") {
		return
	}
	reflect(!s.mirrors)
	if !s.is_helping {
		set_class(s.reflections, "peek", true)
		web.call(web.global, "clearTimeout", s.peek)
		s.peek = web.wait(1600, proc(_: rawptr, _: web.Value) {
			set_class(s.reflections, "peek", false)
		})
	}
}

@(private)
perf_init :: proc() {
	web.set(s.pixel_ratio, "value", remembered(RATIO_KEY))
	if web.get_number(s.pixel_ratio, "selectedIndex") < 0 {
		web.set(s.pixel_ratio, "selectedIndex", 0)
	}
	web.listen(s.pixel_ratio, "change", proc(_: rawptr, _: web.Value) {
		fit_window()
		remember(RATIO_KEY, web.get_text(s.pixel_ratio, "value"))
	})
	if web.get(web.get(web.global, "performance"), "memory") == nil {
		web.set(web.element("perfHeapRow"), "hidden", true)
		web.set(web.element("perfHeap"), "hidden", true)
	}
	on_click(s.stats_button, toggle_perf)
	on_click(s.stats_switch, toggle_perf)
	show_perf(s.shows_perf)
}

@(private)
toggle_perf :: proc() {
	if s.webgl {
		return
	}
	show_perf(!s.shows_perf)
}

@(private="file")
show_perf :: proc(shown: bool) {
	s.shows_perf = shown
	set_class(s.body, "perf", shown)
	set_attribute(s.perf, "aria-hidden", !shown)
	set_attribute(s.stats_switch, "aria-expanded", shown)
	set_attribute(s.stats_button, "aria-pressed", shown)
	render.perf_show(shown)
}

// Pixels to draw for each one of CSS, or zero to leave it to the renderer.
@(private)
chosen_ratio :: proc() -> f64 {
	ratio, _ := strconv.parse_f64(web.get_text(s.pixel_ratio, "value"))
	return ratio
}

// In bytes, or zero where the browser does not tell.
@(private)
used_memory :: proc() -> f64 {
	memory := web.get(web.get(web.global, "performance"), "memory")
	return web.get_number(memory, "usedJSHeapSize") if memory != nil else 0
}

// Storage may be blocked. Then this page forgets everything.
@(private="file")
storage :: proc() -> web.Value {
	storage := web.attempt(web.get(web.global, "Reflect"), "get", web.global, "localStorage") or_else nil
	return storage
}

@(private="file")
remembered :: proc(key: string) -> string {
	return web.text(web.attempt(storage(), "getItem", key) or_else nil)
}

@(private="file")
remember :: proc(key, value: string) {
	web.attempt(storage(), "setItem", key, value)
}

@(private)
set_class :: proc(element: web.Value, name: string, on: bool) {
	web.call(web.get(element, "classList"), "toggle", name, on)
}

@(private)
set_attribute :: proc(element: web.Value, name: string, value: bool) {
	web.call(element, "setAttribute", name, value)
}

@(private)
on_click :: proc(element: web.Value, action: proc()) {
	web.listen(element, "click", proc(action: rawptr, _: web.Value) {
		(proc())(action)()
	}, rawptr(action))
}
