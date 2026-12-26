package render

import "vendor:wgpu"

// Matches `Instance` in instance.wgsl.
@(private, rodata)
instance_attributes := [4]wgpu.VertexAttribute {
	{format = .Float32x4, offset = 0, shaderLocation = 1},
	{format = .Float32x4, offset = 16, shaderLocation = 2},
	{format = .Float32x4, offset = 32, shaderLocation = 3},
	{format = .Float32x4, offset = 48, shaderLocation = 4},
}

@(private, require_results)
instance_layout :: proc() -> wgpu.VertexBufferLayout {
	return {
		stepMode       = .Instance,
		arrayStride    = size_of(matrix[4, 4]f32),
		attributeCount = len(instance_attributes),
		attributes     = raw_data(&instance_attributes),
	}
}

// Frees `data`, which came from the page through `render_alloc`.
@(private, require_results)
upload_buffer :: proc(usage: wgpu.BufferUsageFlags, data: []$T) -> wgpu.Buffer {
	defer delete(data)
	return wgpu.DeviceCreateBufferWithData(r.device, &{usage = usage}, data)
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
destroy_texture :: proc(texture: wgpu.Texture) {
	wgpu.TextureDestroy(texture)
	wgpu.TextureRelease(texture)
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
surface_sampler :: proc(wrap: wgpu.AddressMode, anisotropy: u16 = 8) -> wgpu.Sampler {
	return wgpu.DeviceCreateSampler(r.device, &{
		addressModeU  = wrap,
		addressModeV  = wrap,
		magFilter     = .Linear,
		minFilter     = .Linear,
		mipmapFilter  = .Linear,
		lodMaxClamp   = 32,
		maxAnisotropy = anisotropy,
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

// Compile `source`, starting at `vertex` and `fragment`. Without `layouts`
// the bindings come from the shader. A positive `depth_bias` pulls the mesh
// nearer. Blended meshes leave the depth buffer alone.
@(private, require_results)
create_pipeline :: proc(
	source: string,
	layouts: []wgpu.BindGroupLayout,
	buffers: []wgpu.VertexBufferLayout,
	format: wgpu.TextureFormat,
	depth: bool,
	fragment := "fragment",
	cull := wgpu.CullMode.Back,
	depth_bias: i32 = 0,
	blend := false,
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
		depthWriteEnabled = .False if blend else .True,
		depthCompare      = .GreaterEqual,
		depthBias         = depth_bias,
	}
	over := wgpu.BlendState {
		color = {operation = .Add, srcFactor = .SrcAlpha, dstFactor = .OneMinusSrcAlpha},
		alpha = {operation = .Add, srcFactor = .One, dstFactor = .OneMinusSrcAlpha},
	}
	return wgpu.DeviceCreateRenderPipeline(r.device, &{
		layout = layout,
		vertex = {
			module      = module,
			entryPoint  = "vertex",
			bufferCount = len(buffers),
			buffers     = raw_data(buffers),
		},
		primitive = {topology = .TriangleList, frontFace = .CCW, cullMode = cull},
		depthStencil = &reversed_depth if depth else nil,
		multisample = {count = 1, mask = max(u32)},
		fragment = &{
			module      = module,
			entryPoint  = fragment,
			targetCount = 1,
			targets     = &wgpu.ColorTargetState{format = format, blend = &over if blend else nil, writeMask = wgpu.ColorWriteMaskFlags_All},
		},
	})
}
