package render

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

// Whether the performance panel is to see, which is hidden at first.
perf_show :: proc(shown: bool) {
	perf.show(&r.perf, shown)
	r.timer.enabled = shown
}

// Before the work on a frame. `now` is in milliseconds.
perf_begin :: proc(now: f64) {
	perf.begin(&r.perf, now)
	r.perf_start = time.tick_now()
}

// After that. `heap` is what the page uses of its memory in bytes.
perf_end :: proc(now, heap: f64, future: bool) {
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
		scale     = r.scale,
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
