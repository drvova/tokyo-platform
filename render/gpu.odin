package render

import "vendor:wgpu"

@(private)
Vertex :: struct {
	position, normal: [3]f32,
	uv:               [2]f32,
}

@(private, require_results)
create_texture :: proc(
	format: wgpu.TextureFormat,
	size: wgpu.Extent3D,
	levels: u32 = 1,
	dimension: wgpu.TextureDimension = ._2D,
	usage: wgpu.TextureUsageFlags = {.TextureBinding, .CopyDst},
) -> wgpu.Texture {
	return wgpu.DeviceCreateTexture(r.device, &{
		usage         = usage,
		dimension     = dimension,
		size          = size,
		format        = format,
		mipLevelCount = levels,
		sampleCount   = 1,
	})
}

@(private)
write_texture :: proc(texture: wgpu.Texture, level: u32, data: []byte, bytes_per_row, rows: u32, size: wgpu.Extent3D) {
	size := size
	wgpu.QueueWriteTexture(
		r.queue,
		&{texture = texture, mipLevel = level},
		raw_data(data),
		len(data),
		&{bytesPerRow = bytes_per_row, rowsPerImage = rows},
		&size,
	)
}

@(private, require_results)
uniform_entry :: proc(binding: u32) -> wgpu.BindGroupLayoutEntry {
	return {binding = binding, visibility = {.Vertex, .Fragment}, buffer = {type = .Uniform}}
}

@(private, require_results)
texture_entry :: proc(binding: u32, dimension: wgpu.TextureViewDimension) -> wgpu.BindGroupLayoutEntry {
	return {binding = binding, visibility = {.Fragment}, texture = {sampleType = .Float, viewDimension = dimension}}
}

@(private, require_results)
sampler_entry :: proc(binding: u32) -> wgpu.BindGroupLayoutEntry {
	return {binding = binding, visibility = {.Fragment}, sampler = {type = .Filtering}}
}

@(private, require_results)
shadow_texture_entry :: proc(binding: u32) -> wgpu.BindGroupLayoutEntry {
	return {binding = binding, visibility = {.Fragment}, texture = {sampleType = .Depth, viewDimension = ._2D}}
}

@(private, require_results)
shadow_sampler_entry :: proc(binding: u32) -> wgpu.BindGroupLayoutEntry {
	return {binding = binding, visibility = {.Fragment}, sampler = {type = .Comparison}}
}

@(private, require_results)
bind_group_layout :: proc(entries: []wgpu.BindGroupLayoutEntry) -> wgpu.BindGroupLayout {
	return wgpu.DeviceCreateBindGroupLayout(r.device, &{
		entryCount = len(entries),
		entries    = raw_data(entries),
	})
}

@(private, require_results)
pipeline_layout :: proc(layouts: []wgpu.BindGroupLayout) -> wgpu.PipelineLayout {
	return wgpu.DeviceCreatePipelineLayout(r.device, &{
		bindGroupLayoutCount = len(layouts),
		bindGroupLayouts     = raw_data(layouts),
	})
}

@(private, require_results)
shader_module :: proc(source: string) -> wgpu.ShaderModule {
	return wgpu.DeviceCreateShaderModule(r.device, &{
		nextInChain = &wgpu.ShaderSourceWGSL{sType = .ShaderSourceWGSL, code = source},
	})
}

// Linear between texels and mips, sharp at grazing angles.
@(private, require_results)
surface_sampler :: proc(wrap: wgpu.AddressMode) -> wgpu.Sampler {
	return wgpu.DeviceCreateSampler(r.device, &{
		addressModeU  = wrap,
		addressModeV  = wrap,
		magFilter     = .Linear,
		minFilter     = .Linear,
		mipmapFilter  = .Linear,
		lodMaxClamp   = 32,
		maxAnisotropy = 8,
	})
}

// Numbers `entries` in order.
@(private, require_results)
bind_group :: proc(layout: wgpu.BindGroupLayout, entries: []wgpu.BindGroupEntry) -> wgpu.BindGroup {
	for &entry, i in entries {
		entry.binding = u32(i)
	}
	return wgpu.DeviceCreateBindGroup(r.device, &{
		layout     = layout,
		entryCount = len(entries),
		entries    = raw_data(entries),
	})
}

// Compile `source`, with entry points `vertex` and `fragment`. Without
// `layouts` the bindings come from the shader.
@(private, require_results)
create_pipeline :: proc(
	source: string,
	layouts: []wgpu.BindGroupLayout,
	buffers: []wgpu.VertexBufferLayout,
	format: wgpu.TextureFormat,
	depth: bool,
) -> wgpu.RenderPipeline {
	module := shader_module(source)
	defer wgpu.ShaderModuleRelease(module)
	layout: wgpu.PipelineLayout
	if len(layouts) > 0 {
		layout = pipeline_layout(layouts)
	}
	defer if layout != nil {
		wgpu.PipelineLayoutRelease(layout)
	}
	reversed_depth := wgpu.DepthStencilState {
		format            = DEPTH_FORMAT,
		depthWriteEnabled = .True,
		depthCompare      = .GreaterEqual,
	}
	return wgpu.DeviceCreateRenderPipeline(r.device, &{
		layout = layout,
		vertex = {
			module      = module,
			entryPoint  = "vertex",
			bufferCount = len(buffers),
			buffers     = raw_data(buffers),
		},
		primitive = {topology = .TriangleList, frontFace = .CCW, cullMode = .Back},
		depthStencil = &reversed_depth if depth else nil,
		multisample = {count = 1, mask = max(u32)},
		fragment = &{
			module      = module,
			entryPoint  = "fragment",
			targetCount = 1,
			targets     = &wgpu.ColorTargetState{format = format, writeMask = wgpu.ColorWriteMaskFlags_All},
		},
	})
}
