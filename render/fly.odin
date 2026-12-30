package render

import "core:math"
import "../web"
import "puppet"
import "vendor:wgpu"

@(private)
Fly :: struct {
	pipeline:        wgpu.RenderPipeline,
	shorts_pipeline: wgpu.RenderPipeline,
	shorts:          wgpu.Buffer,
	material:        int,
	bindings:        wgpu.BindGroup,
	pose:            wgpu.Buffer,
	meshes:          [2]wgpu.Buffer,
	visible:         bool,
}

@(private)
fly_init :: proc(f: ^Fly) {
	layout := bind_group_layout({uniform_entry(0)})
	f.pose = wgpu.DeviceCreateBuffer(r.device, &{usage = {.CopyDst, .Uniform}, size = 48})
	f.bindings = bind_group(layout, {{buffer = f.pose, size = 48}})
	attributes := [?]wgpu.VertexAttribute{
		{format = .Float32x4, shaderLocation = 0},
		{format = .Float32x3, shaderLocation = 1, offset = 16},
	}
	buffers := [?]wgpu.VertexBufferLayout{{
		stepMode       = .Vertex,
		arrayStride    = 32,
		attributeCount = len(attributes),
		attributes     = raw_data(&attributes),
	}}
	f.pipeline = create_pipeline(
		STATION_SHADER + FLY_POSE + #load("fly.wgsl", string),
		{r.frame_layout, layout}, buffers[:], SCENE_FORMAT, true, cull = .None,
	)
	shorts_init(f, layout)
	f.meshes = {copy_buffer({.Vertex}, #load("fly.bin", []u32)), copy_buffer({.Vertex}, #load("zipper.bin", []u32))}
}

move_fly :: proc(feet: [3]f64, yaw, flow: f64, fly: puppet.Fly) {
	f := &r.plumbing.fly
	f.visible = fly.reach > 0
	if f.visible {
		tab := puppet.pull_at(fly)
		s, c := math.sincos(yaw)
		// Three uniform rows matching FlyPose, with the waist one metre above the floor.
		pose := [12]f32{
			f32(feet.x), f32(feet.y + puppet.WAIST), f32(feet.z), f32(fly.travel),
			f32(s), f32(c), f32(flow), f32(fly.grip),
			f32(tab.y), f32(tab.z), 1 if f.shorts != nil else 0, 0,
		}
		if r.avatar.webgl {
			web.call(web.get(web.global, "avatarGL"), "flyPose", pose[:])
			return
		}
		wgpu.QueueWriteBuffer(r.queue, f.pose, 0, &pose, size_of(pose))
	}
}

@(private)
fly_draw :: proc(f: ^Fly, pass: wgpu.RenderPassEncoder, era: Era) {
	if f.shorts != nil {
		a := &r.avatar
		wgpu.RenderPassEncoderSetPipeline(pass, f.shorts_pipeline)
		wgpu.RenderPassEncoderSetBindGroup(pass, 0, a.frame_bindings[era])
		wgpu.RenderPassEncoderSetBindGroup(pass, 1, a.joint_bindings)
		wgpu.RenderPassEncoderSetBindGroup(pass, 2, a.toons[f.material].bindings)
		wgpu.RenderPassEncoderSetBindGroup(pass, 3, f.bindings)
		size := wgpu.BufferGetSize(f.shorts)
		wgpu.RenderPassEncoderSetVertexBuffer(pass, 0, f.shorts, 0, size)
		draw(pass, u32(size / size_of(Shorts_Vertex)), 1)
		wgpu.RenderPassEncoderSetBindGroup(pass, 0, frame_bindings(era))
	}
	wgpu.RenderPassEncoderSetPipeline(pass, f.pipeline)
	wgpu.RenderPassEncoderSetBindGroup(pass, 1, f.bindings)
	for mesh in f.meshes {
		size := wgpu.BufferGetSize(mesh)
		wgpu.RenderPassEncoderSetVertexBuffer(pass, 0, mesh, 0, size)
		draw(pass, u32(size / 32), 1)
	}
}
