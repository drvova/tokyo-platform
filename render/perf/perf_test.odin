#+build !js
package perf

import "core:strings"
import "core:testing"

@(private="file")
shown :: proc() -> (m: Meter) {
	show(&m, true)
	return
}

@(test)
means_cover_the_frames_since_the_last_ones :: proc(t: ^testing.T) {
	m := shown()
	begin(&m, 1000)
	_, is_due := end(&m, 1000, 3)
	testing.expect(t, is_due, "at once")
	for now in ([?]f64{1010, 1030, 1200}) {
		begin(&m, now)
		means: Means
		means, is_due = end(&m, now, 2)
		testing.expect_value(t, is_due, now == 1200)
		if is_due {
			testing.expect_value(t, means, Means{200.0 / 3, 2})
		}
	}
	testing.expect_value(t, m.frames, 0)
	testing.expect_value(t, m.filled, 3)
}

@(test)
pauses_do_not_count :: proc(t: ^testing.T) {
	m := shown()
	begin(&m, 1000)
	begin(&m, 1500)
	testing.expect_value(t, m.filled, 0)
	begin(&m, 1520)
	show(&m, false)
	begin(&m, 1540)
	show(&m, true)
	begin(&m, 1560)
	testing.expect_value(t, m.filled, 1)
	testing.expect_value(t, m.frames, 0)
}

@(test)
readings_are_worded :: proc(t: ^testing.T) {
	buffer: [64]byte
	r := Reading{
		means     = {16.67, 1.234},
		draws     = 321,
		triangles = 1_234_567,
		heap      = 50 << 20,
		size      = {1920, 1080},
		scale     = 1.5,
		water     = .Mirrored,
	}
	testing.expect_value(t, text(buffer[:], .Fps, r), "60 FPS")
	testing.expect_value(t, text(buffer[:], .Mode, r), "WebGPU · TRAA · Planar")
	testing.expect_value(t, text(buffer[:], .Frame, r), "16.7 ms")
	testing.expect_value(t, text(buffer[:], .Gpu, r), "—")
	testing.expect_value(t, text(buffer[:], .Cpu, r), "1.23 ms")
	testing.expect_value(t, text(buffer[:], .Draws, r), "321 / 1.23M")
	testing.expect_value(t, text(buffer[:], .Heap, r), "50 MiB")
	testing.expect_value(t, text(buffer[:], .Size, r), "1920×1080 · 1.50×")
	testing.expect_value(t, text(buffer[:], .Fps, {}), "-- FPS")
	testing.expect_value(t, text(buffer[:], .Draws, {triangles = 1500}), "0 / 2K")
	testing.expect_value(t, text(buffer[:], .Draws, {triangles = 999}), "0 / 999")
}

@(test)
graph_fits_and_ends_at_the_right :: proc(t: ^testing.T) {
	buffer: [GRAPH_BYTES]byte
	m := shown()
	testing.expect(t, !strings.contains(graph(buffer[:], m, 0), "poly"))
	for i in 0 ..= 2 * HISTORY {
		begin(&m, 1000 + f64(i) * 499)
	}
	begin(&m, m.last + 10)
	svg := graph(buffer[:], m, 499)
	testing.expect(t, len(svg) < GRAPH_BYTES)
	testing.expect_value(t, strings.count(svg, ","), 2 * HISTORY + 2)
	testing.expect(t, strings.has_suffix(svg, ` 172.0,22.6"/>`), svg)
	testing.expect(t, strings.contains(svg, `points=" 0.0,1.5`), svg)
}
