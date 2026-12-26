// Measures the pace of the frames, and words it for the performance panel of the page.
// All times are in milliseconds.
package perf

import "core:fmt"
import "core:math"
import "core:strings"

HISTORY :: 72
@(private)
REFRESH :: 200

// Everything is zero at first.
Meter :: struct {
	is_shown: bool,
	last:     f64, // When the last frame began, or zero.
	written:  f64, // When the panel was.
	// Since then.
	frames:   int,
	frame_ms: f64,
	cpu_ms:   f64,
	history:  [HISTORY]f32, // Of the last frames, written in turn.
	head:     int, // The oldest once the history is full.
	filled:   int,
}

show :: proc(m: ^Meter, is_shown: bool) {
	m.is_shown = is_shown
	if !is_shown {
		m.last = 0
		m.frames, m.frame_ms, m.cpu_ms = 0, 0, 0
	}
}

begin :: proc(m: ^Meter, now: f64) {
	if !m.is_shown {
		return
	}
	// Longer pauses are those of a page in the background.
	LONGEST :: 500
	if took := now - m.last; m.last > 0 && took > 0 && took < LONGEST {
		m.frames += 1
		m.frame_ms += took
		m.history[m.head] = f32(took)
		m.head = (m.head + 1) % HISTORY
		m.filled = min(m.filled + 1, HISTORY)
	}
	m.last = now
}

// Means over the frames since the last ones. `frame_ms` is zero if there were none.
Means :: struct {
	frame_ms, cpu_ms: f64,
}

// Returns what to write into the panel when it is time to. `now` is that of `begin`.
end :: proc(m: ^Meter, now, cpu_ms: f64) -> (means: Means, is_due: bool) {
	if !m.is_shown {
		return
	}
	m.cpu_ms += cpu_ms
	if now - m.written < REFRESH {
		return
	}
	if m.frames > 0 {
		means = {m.frame_ms / f64(m.frames), m.cpu_ms / f64(m.frames)}
	}
	m.written = now
	m.frames, m.frame_ms, m.cpu_ms = 0, 0, 0
	return means, true
}

Water :: enum {
	None,
	Screen,
	Mirrored,
}

Reading :: struct {
	using means:      Means,
	gpu_ms:           f32, // Zero if unknown.
	draws, triangles: u32,
	heap:             f64, // In bytes.
	size:             [2]f32, // In pixels.
	scale:            f64, // Pixels for each one of CSS.
	water:            Water,
}

Field :: enum {
	Fps,
	Mode,
	Frame,
	Gpu,
	Cpu,
	Draws,
	Heap,
	Size,
}

// The result is in `buffer`, or static.
@(require_results)
text :: proc(buffer: []byte, field: Field, r: Reading) -> string {
	UNKNOWN :: "—"
	switch field {
	case .Fps:
		return fmt.bprintf(buffer, "%d FPS", int(math.round(1000 / r.frame_ms))) if r.frame_ms > 0 else "-- FPS"
	case .Mode:
		switch r.water {
		case .None:     return "WebGPU · TRAA"
		case .Screen:   return "WebGPU · TRAA · SSR"
		case .Mirrored: return "WebGPU · TRAA · Planar"
		}
	case .Frame:
		return fmt.bprintf(buffer, "%.1f ms", r.frame_ms) if r.frame_ms > 0 else UNKNOWN
	case .Gpu:
		return fmt.bprintf(buffer, "%.2f ms", r.gpu_ms) if r.gpu_ms > 0 else UNKNOWN
	case .Cpu:
		return fmt.bprintf(buffer, "%.2f ms", r.cpu_ms)
	case .Draws:
		switch {
		case r.triangles >= 1e6: return fmt.bprintf(buffer, "%d / %.2fM", r.draws, f64(r.triangles) / 1e6)
		case r.triangles >= 1e3: return fmt.bprintf(buffer, "%d / %dK", r.draws, (r.triangles + 500) / 1000)
		}
		return fmt.bprintf(buffer, "%d / %d", r.draws, r.triangles)
	case .Heap:
		return fmt.bprintf(buffer, "%.0f MiB", r.heap / (1 << 20))
	case .Size:
		return fmt.bprintf(buffer, "%.0f×%.0f · %.2f×", r.size.x, r.size.y, r.scale)
	}
	return ""
}

// Enough for `graph`.
GRAPH_BYTES :: 4096

// The history as the content of the panel's SVG, with a dashed line at 60 frames a second.
// The result is in `buffer`.
@(require_results)
graph :: proc(buffer: []byte, m: Meter, frame_ms: f64) -> string {
	// The view box in index.html.
	WIDTH  :: 172
	HEIGHT :: 26
	STEP   :: f64(WIDTH) / (HISTORY - 1)

	peak: f32 = 33.4
	for took in m.history {
		peak = max(peak, took)
	}
	scale := (HEIGHT - 3) / min(66.7, f64(peak) * 1.15)

	b := strings.builder_from_bytes(buffer)
	target := HEIGHT - min(HEIGHT - 2, 16.67 * scale)
	fmt.sbprintf(&b, `<line x1="0" y1="%.1f" x2="%d" y2="%.1f" stroke="#ffffff2e" stroke-dasharray="2 2"/>`, target, WIDTH, target)
	if m.filled < 2 {
		return strings.to_string(b)
	}

	color: string
	switch {
	case frame_ms > 25:   color = "#f57c5e"
	case frame_ms > 17.5: color = "#ffce91"
	case:                 color = "#85dba0"
	}
	first := HISTORY - m.filled
	write_line :: proc(b: ^strings.Builder, m: Meter, first: int, scale: f64) {
		for i in 0 ..< m.filled {
			took := m.history[(m.head + first + i) % HISTORY]
			fmt.sbprintf(b, " %.1f,%.1f", f64(first + i) * STEP, HEIGHT - clamp(f64(took) * scale, 1, HEIGHT - 1.5))
		}
	}
	fmt.sbprintf(&b, `<polygon fill="%s28" points="%.1f,%d`, color, f64(first) * STEP, HEIGHT)
	write_line(&b, m, first, scale)
	fmt.sbprintf(&b, ` %d,%d"/><polyline fill="none" stroke="%s" stroke-width="1.3" stroke-linejoin="round" points="`, WIDTH, HEIGHT, color)
	write_line(&b, m, first, scale)
	strings.write_string(&b, `"/>`)
	return strings.to_string(b)
}
