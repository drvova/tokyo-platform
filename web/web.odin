#+build js
/*
Whatever the browser has, for Odin. Values of JavaScript stay with the page, in web.js,
and are used by number.

A value lasts until Odin returns to the browser, unless `keep` holds on to it. The same
goes for the temporary allocator.
*/
package web

import "base:intrinsics"
import "base:runtime"
import "core:fmt"

// Nil stands for `undefined` and `null`. It is a number that only web.js can follow, but as
// a pointer it is never taken for one: a literal in an `Argument` is always an f64.
Value :: distinct rawptr

// `window`, or what stands in for it in a worker.
global :: Value(uintptr(1))

// What a procedure of the browser takes. It gets a copy of the slices.
Argument :: union {
	f64,
	bool,
	string,
	Value,
	[]byte,
	[]f32,
	[]f64,
}
#assert(size_of(Argument) == 16 && intrinsics.type_union_tag_offset(Argument) == 8)

// Answers the browser. `value` is the event, or what a promise was for.
Answer :: proc(data: rawptr, value: Value)

foreign import bridge "web"

@(default_calling_convention = "contextless", link_prefix = "web_", private)
foreign bridge {
	@(link_name = "web_get")
	get_ :: proc(value: Value, name: string) -> Value ---
	@(link_name = "web_get_number")
	get_number_ :: proc(value: Value, name: string) -> f64 ---
	@(link_name = "web_get_bool")
	get_bool_ :: proc(value: Value, name: string) -> b32 ---
	@(link_name = "web_set")
	set_ :: proc(value: Value, name: string, #by_ptr to: Argument) ---
	@(link_name = "web_call")
	call_ :: proc(value: Value, name: string, arguments: []Argument) ---
	@(link_name = "web_ask")
	ask_ :: proc(value: Value, name: string, arguments: []Argument) -> Value ---
	@(link_name = "web_ask_number")
	ask_number_ :: proc(value: Value, name: string, arguments: []Argument) -> f64 ---
	@(link_name = "web_ask_bool")
	ask_bool_ :: proc(value: Value, name: string, arguments: []Argument) -> b32 ---
	@(link_name = "web_attempt")
	attempt_ :: proc(value: Value, name: string, arguments: []Argument, result: ^Value) -> b32 ---
	@(link_name = "web_construct")
	construct_ :: proc(name: string, arguments: []Argument) -> Value ---
	text_room :: proc(value: Value) -> int ---
	read_text :: proc(value: Value, into: []byte) -> int ---
	byte_count :: proc(value: Value) -> int ---
	read_bytes :: proc(value: Value, into: [^]byte) ---
}

@(default_calling_convention = "contextless", link_prefix = "web_")
foreign bridge {
	// Of an array.
	at :: proc(value: Value, index: int) -> Value ---
	number :: proc(value: Value) -> f64 ---
	// Hold on to a value under a number of its own, until `drop`.
	keep :: proc(value: Value) -> Value ---
	drop :: proc(value: Value) ---
	// A function for the browser to call. `answer` gets its first argument.
	listener :: proc(answer: Answer, data: rawptr = nil) -> Value ---
	// `failed` gets the error.
	then :: proc(promise: Value, data: rawptr, done, failed: Answer) ---
}

@(export, private)
web_answer :: proc "c" (answer: Answer, data: rawptr, value: Value) {
	context = runtime.default_context()
	answer(data, value)
}

// Odin has returned to the browser, even if by an error.
@(export, private)
web_rest :: proc "c" () {
	context = runtime.default_context()
	free_all(context.temp_allocator)
}

// web.js reads each name only once, so they have to be constants.

get :: #force_inline proc "contextless" (value: Value, $name: string) -> Value {
	return get_(value, name)
}
get_number :: #force_inline proc "contextless" (value: Value, $name: string) -> f64 {
	return get_number_(value, name)
}
get_bool :: #force_inline proc "contextless" (value: Value, $name: string) -> bool {
	return bool(get_bool_(value, name))
}
get_text :: #force_inline proc(value: Value, $name: string, allocator := context.temp_allocator) -> string {
	return text(get_(value, name), allocator)
}
set :: #force_inline proc "contextless" (value: Value, $name: string, to: Argument) {
	set_(value, name, to)
}

// Call a method for what it does.
call :: #force_inline proc "contextless" (value: Value, $name: string, arguments: ..Argument) {
	call_(value, name, arguments)
}
// Call a method for what it returns.
ask :: #force_inline proc "contextless" (value: Value, $name: string, arguments: ..Argument) -> Value {
	return ask_(value, name, arguments)
}
ask_number :: #force_inline proc "contextless" (value: Value, $name: string, arguments: ..Argument) -> f64 {
	return ask_number_(value, name, arguments)
}
ask_bool :: #force_inline proc "contextless" (value: Value, $name: string, arguments: ..Argument) -> bool {
	return bool(ask_bool_(value, name, arguments))
}
// Call a method that may fail, and get the error if so.
attempt :: #force_inline proc "contextless" (value: Value, $name: string, arguments: ..Argument) -> (result: Value, ok: bool) #optional_ok {
	ok = bool(attempt_(value, name, arguments, &result))
	return
}

// Create an object of a class.
construct :: #force_inline proc "contextless" ($class: string, arguments: ..Argument) -> Value {
	return construct_(class, arguments)
}
// Create one where that may fail.
attempt_construct :: #force_inline proc "contextless" ($class: string, arguments: ..Argument) -> (result: Value, ok: bool) {
	return attempt(get(global, "Reflect"), "construct", get(global, class), list(..arguments))
}
list :: proc "contextless" (items: ..Argument) -> Value {
	return ask(get(global, "Array"), "of", ..items)
}

// Empty without a value.
@(require_results)
text :: proc(value: Value, allocator := context.temp_allocator) -> string {
	buffer := make([]byte, text_room(value), allocator)
	return string(buffer[:read_text(value, buffer)]) if len(buffer) > 0 else ""
}

// Of an ArrayBuffer or typed array.
@(require_results)
bytes :: proc(value: Value, allocator := context.allocator) -> []byte {
	buffer := make([]byte, byte_count(value), allocator)
	read_bytes(value, raw_data(buffer))
	return buffer
}

// Of a Float64Array.
@(require_results)
numbers :: proc(value: Value, allocator := context.allocator) -> []f64 {
	buffer := make([]f64, byte_count(value) / size_of(f64), allocator)
	read_bytes(value, ([^]byte)(raw_data(buffer)))
	return buffer
}

element :: proc "contextless" (id: string) -> Value {
	return ask(get(global, "document"), "getElementById", id)
}

// A `passive` listener cannot prevent what the browser does about the event.
listen :: #force_inline proc "contextless" (target: Value, event: string, answer: Answer, data: rawptr = nil, passive := false) {
	options := construct("Object")
	set(options, "passive", passive)
	call(target, "addEventListener", event, listener(answer, data), options)
}

// Returns a number for `clearTimeout`.
wait :: proc "contextless" (milliseconds: f64, answer: Answer, data: rawptr = nil) -> f64 {
	return ask_number(global, "setTimeout", listener(answer, data), milliseconds)
}

// Milliseconds since the page opened.
now :: proc "contextless" () -> f64 {
	return ask_number(get(global, "performance"), "now")
}

warn :: proc "contextless" (message: string, error: Value = nil) {
	call(get(global, "console"), "warn", message, error)
}

// Fetch a file of the site. `loaded` gets its ArrayBuffer, and `failed` the error.
load :: proc(name: string, data: rawptr, loaded, failed: Answer) {
	Loading :: struct {
		data:           rawptr,
		loaded, failed: Answer,
	}
	loading := new_clone(Loading{data, loaded, failed})
	on_failed :: proc(data: rawptr, error: Value) {
		loading := (^Loading)(data)^
		free(data)
		loading.failed(loading.data, error)
	}
	then(ask(global, "fetch", name), loading, proc(data: rawptr, response: Value) {
		if !get_bool(response, "ok") {
			on_failed(data, construct("Error", fmt.tprintf("%s: %v", get_text(response, "url"), get_number(response, "status"))))
			return
		}
		then(ask(response, "arrayBuffer"), data, proc(data: rawptr, buffer: Value) {
			loading := (^Loading)(data)^
			free(data)
			loading.loaded(loading.data, buffer)
		}, on_failed)
	}, on_failed)
}
