#+build js
package station

// The VRM file of the avatar, which the visitor can replace by dropping another.

import "../render"
import "../ui"
import "../web"
import "core:strings"

@(private)
Avatar :: struct {
	is_cut:       bool, // Whether it has jumped here since the last frame, rather than walked.
	has_loaded:   bool, // The first one, or it has failed to.
	request:      int, // How many files have been asked for.
	opened:       int, // The request whose file the renderer has.
	dropped:      web.Value, // The one being loaded, or nil for the first.
	next:         web.Value, // To load after the first.
	notice_timer: f64,
}

@(private)
avatar_init :: proc() {
	s.avatar.is_cut = true
	s.avatar.request = 1
	// Phones never show more of the avatar than its arms.
	web.load("arms.vrm" if s.is_phone else "AvatarSample_L.vrm", rawptr(uintptr(1)), on_file, on_failed)
	if s.is_phone {
		return
	}
	camera_init()

	web.listen(web.global, "dragover", proc(_: rawptr, event: web.Value) {
		transfer := web.get(event, "dataTransfer")
		if transfer == nil || !web.ask_bool(web.get(transfer, "types"), "includes", "Files") {
			return
		}
		web.call(event, "preventDefault")
		web.set(transfer, "dropEffect", "copy")
		set_class(s.body, "dropping", true)
	})
	web.listen(web.global, "dragleave", proc(_: rawptr, event: web.Value) {
		if web.get(event, "relatedTarget") == nil {
			set_class(s.body, "dropping", false)
		}
	})
	web.listen(web.global, "drop", on_drop)
}

@(private="file")
on_drop :: proc(_: rawptr, event: web.Value) {
	web.call(event, "preventDefault")
	set_class(s.body, "dropping", false)
	file: web.Value
	if transfer := web.get(event, "dataTransfer"); transfer != nil {
		file = web.at(web.get(transfer, "files"), 0)
	}
	name := strings.to_lower(web.get_text(file, "name"), context.temp_allocator) if file != nil else ""
	if !s.webgl && strings.has_suffix(name, ".ply") {
		shape_load(file)
		return
	}
	if !strings.has_suffix(name, ".vrm") {
		ui.show_avatar(.Wrong_File)
		clear_notice(3500)
		return
	}
	file = web.keep(file)
	if s.avatar.has_loaded {
		load(file)
	} else {
		web.drop(s.avatar.next)
		s.avatar.next = file
	}
}

@(private="file")
load :: proc(file: web.Value) {
	web.drop(s.avatar.dropped)
	s.avatar.dropped = file
	s.avatar.request += 1
	ui.show_avatar(.Loading)
	clear_notice()
	web.then(web.ask(file, "arrayBuffer"), rawptr(uintptr(s.avatar.request)), on_file, on_failed)
}

@(private="file")
on_file :: proc(request: rawptr, file: web.Value) {
	if s.avatar.request != int(uintptr(request)) {
		return
	}
	s.avatar.opened = s.avatar.request
	render.load_avatar(web.bytes(file), s.is_phone, s.avatar.dropped == nil && !s.is_phone, proc(problem: string) {
		if s.avatar.opened != s.avatar.request {
			return // The visitor has dropped another in the meantime.
		}
		if problem != "" {
			web.warn("VRM load failed", web.construct("Error", problem))
			tell_failure()
		} else if s.avatar.dropped != nil {
			ui.show_avatar_name(web.get_text(s.avatar.dropped, "name"))
			clear_notice(2400)
		}
		finish_first()
	})
}

@(private="file")
on_failed :: proc(request: rawptr, error: web.Value) {
	if s.avatar.request == int(uintptr(request)) {
		web.warn("VRM load failed", error)
		tell_failure()
		finish_first()
	}
}

@(private="file")
tell_failure :: proc() {
	ui.show_avatar(.Failed)
	if s.avatar.dropped != nil {
		clear_notice(5000)
	} else {
		clear_notice()
	}
}

@(private="file")
finish_first :: proc() {
	if s.avatar.has_loaded {
		return
	}
	s.avatar.has_loaded = true
	rehearse()
	if s.avatar.next != nil {
		load(s.avatar.next)
		s.avatar.next = nil
	}
}

// Take the notice away after a while, or leave the one there is now.
@(private)
clear_notice :: proc(milliseconds: f64 = 0) {
	web.call(web.global, "clearTimeout", s.avatar.notice_timer)
	if milliseconds > 0 {
		s.avatar.notice_timer = web.wait(milliseconds, proc(_: rawptr, _: web.Value) {
			ui.show_avatar(nil)
		})
	}
}
