package render

import "base:runtime"
import "vendor:wgpu"

// What the last frame took, for the page to show. Matches `stats` in src/render.ts.
@(private)
Stats :: struct {
	draws, triangles: u32,
	gpu_ms:           f32, // Zero until the first measurement.
}

// Times whole frames on the GPU, one at a time.
@(private)
Timer :: struct {
	enabled:            bool,
	queries:            wgpu.QuerySet, // Nil on GPUs that cannot tell.
	resolved, readable: wgpu.Buffer,
	is_timing:          bool,
	is_reading:         bool,
}

// The start and end of a pass before the frame, then of one after it. wgpu.js cannot
// leave either out.
@(private)
Times :: [4]u64

@(private)
timer_init :: proc(t: ^Timer) {
	if !wgpu.DeviceHasFeature(r.device, .TimestampQuery) {
		return
	}
	t.queries = wgpu.DeviceCreateQuerySet(r.device, &{type = .Timestamp, count = len(Times)})
	t.resolved = wgpu.DeviceCreateBuffer(r.device, &{usage = {.QueryResolve, .CopySrc}, size = size_of(Times)})
	t.readable = wgpu.DeviceCreateBuffer(r.device, &{usage = {.CopyDst, .MapRead}, size = size_of(Times)})
}

@(private)
timer_begin :: proc(t: ^Timer) {
	t.is_timing = t.enabled && t.queries != nil && !t.is_reading
	if t.is_timing {
		timer_mark(t, 0)
	}
}

@(private)
timer_end :: proc(t: ^Timer) {
	if !t.is_timing {
		return
	}
	timer_mark(t, 2)
	t.is_reading = true
	on_read :: proc "c" (status: wgpu.MapAsyncStatus, _: string, _, _: rawptr) {
		t := &r.timer
		t.is_reading = false
		if status != .Success {
			return
		}
		// `BufferReadMappedRange` would have wgpu.js free the memory it reads into.
		times := (^Times)(wgpu.RawBufferGetConstMappedRange(t.readable, 0, size_of(Times)))^
		wgpu.BufferUnmap(t.readable)
		// Some GPUs restart their clock.
		if times[3] > times[0] {
			ms := f32(times[3] - times[0]) / 1e6
			r.stats.gpu_ms = ms if r.stats.gpu_ms == 0 else r.stats.gpu_ms * .8 + ms * .2
		}
	}
	wgpu.BufferMapAsync(t.readable, {.Read}, 0, size_of(Times), {callback = on_read})
}

// Submit an empty pass that writes down the time.
@(private)
timer_mark :: proc(t: ^Timer, query: u32) {
	encoder := wgpu.DeviceCreateCommandEncoder(r.device)
	defer wgpu.CommandEncoderRelease(encoder)
	pass := wgpu.CommandEncoderBeginComputePass(encoder, &{
		timestampWrites = &wgpu.PassTimestampWrites{
			querySet                  = t.queries,
			beginningOfPassWriteIndex = query,
			endOfPassWriteIndex       = query + 1,
		},
	})
	wgpu.ComputePassEncoderEnd(pass)
	wgpu.ComputePassEncoderRelease(pass)
	if query == 2 {
		wgpu.CommandEncoderResolveQuerySet(encoder, t.queries, 0, len(Times), t.resolved, 0)
		wgpu.CommandEncoderCopyBufferToBuffer(encoder, t.resolved, 0, t.readable, 0, size_of(Times))
	}
	commands := wgpu.CommandEncoderFinish(encoder)
	defer wgpu.CommandBufferRelease(commands)
	wgpu.QueueSubmit(r.queue, {commands})
}

@(private)
draw :: proc(pass: wgpu.RenderPassEncoder, vertices, copies: u32, first_copy: u32 = 0) {
	r.stats.draws += 1
	r.stats.triangles += vertices / 3 * copies
	wgpu.RenderPassEncoderDraw(pass, vertices, copies, 0, first_copy)
}

@(private)
draw_indexed :: proc(pass: wgpu.RenderPassEncoder, indices, copies: u32, first: u32 = 0) {
	r.stats.draws += 1
	r.stats.triangles += indices / 3 * copies
	wgpu.RenderPassEncoderDrawIndexed(pass, indices, copies, first, 0, 0)
}

@(export)
render_stats :: proc "c" () -> ^Stats {
	return &r.stats
}

// Whether to time later frames on the GPU, which costs a little itself.
@(export)
render_time :: proc "c" (enabled: b32) {
	r.timer.enabled = bool(enabled)
}

// Tell the page once the GPU has done everything asked of it so far.
@(export)
render_settle :: proc "c" () {
	context = runtime.default_context()
	wgpu.QueueOnSubmittedWorkDone(r.queue, {
		callback = proc "c" (_: wgpu.QueueWorkDoneStatus, _: string, _, _: rawptr) {
			settled()
		},
	})
}
