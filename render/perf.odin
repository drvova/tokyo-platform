package render

import "base:runtime"
import "core:sys/wasm/js"
import "core:time"

import "perf"

// The elements of the page's performance panel.
@(private, rodata)
perf_elements := [perf.Field]string{
	.Fps   = "perfFps",
	.Mode  = "perfMode",
	.Frame = "perfFrame",
	.Gpu   = "perfGpu",
	.Cpu   = "perfCpu",
	.Draws = "perfDraws",
	.Heap  = "perfHeap",
	.Size  = "perfRes",
}

// Whether the page shows its performance panel, which is hidden at first.
@(export)
render_perf_show :: proc "c" (shown: b32) {
	context = runtime.default_context()
	perf.show(&r.perf, bool(shown))
	r.timer.enabled = bool(shown)
}

// Before the page works on a frame. `now` is in milliseconds.
@(export)
render_perf_begin :: proc "c" (now: f64) {
	context = runtime.default_context()
	perf.begin(&r.perf, now)
	r.perf_start = time.tick_now()
}

// After that. `width` is that of the canvas in CSS pixels, and `heap` what the page uses
// of its memory in bytes.
@(export)
render_perf_end :: proc "c" (now, width, heap: f64, future: b32) {
	context = runtime.default_context()
	cpu_ms := time.duration_milliseconds(time.tick_since(r.perf_start))
	means, is_due := perf.end(&r.perf, now, cpu_ms)
	if !is_due {
		return
	}
	reading := perf.Reading{
		means     = means,
		gpu_ms    = r.stats.gpu_ms,
		draws     = r.stats.draws,
		triangles = r.stats.triangles,
		heap      = heap,
		size      = r.target.size,
		scale     = f64(r.target.size.x) / width,
	}
	if future {
		reading.water = .Mirrored if r.uses_mirrors else .Screen
	}
	buffer: [perf.GRAPH_BYTES]byte
	for element, field in perf_elements {
		js.set_element_key_string(element, "textContent", perf.text(buffer[:], field, reading))
	}
	js.set_element_key_string("perfGraph", "innerHTML", perf.graph(buffer[:], r.perf, means.frame_ms))
}
