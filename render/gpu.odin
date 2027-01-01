package render

import "core:math/bits"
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

// Frees `data`. Unlike `DeviceCreateBufferWithData`, this makes no copy of it here.
@(private, require_results)
upload_buffer :: proc(usage: wgpu.BufferUsageFlags, data: []$T) -> wgpu.Buffer {
	defer delete(data)
	return copy_buffer(usage, data)
}

// For elements of whole words.
@(private, require_results)
copy_buffer :: proc(usage: wgpu.BufferUsageFlags, data: []$T) -> wgpu.Buffer where size_of(T) % 4 == 0 {
	size := uint(len(data) * size_of(T))
	buffer := wgpu.DeviceCreateBuffer(r.device, &{usage = usage + {.CopyDst}, size = u64(size)})
	wgpu.QueueWriteBuffer(r.queue, buffer, 0, raw_data(data), size)
	return buffer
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

// For light that is worked out once for each vertex.
@(private, require_results)
seen_by_vertices :: proc(entry: wgpu.BindGroupLayoutEntry) -> wgpu.BindGroupLayoutEntry {
	entry := entry
	entry.visibility += {.Vertex}
	return entry
}

@(private, require_results)
sampler_entry :: proc(binding: u32) -> wgpu.BindGroupLayoutEntry {
	return {binding = binding, visibility = {.Fragment}, sampler = {type = .Filtering}}
}

@(private, require_results)
depth_texture_entry :: proc(binding: u32) -> wgpu.BindGroupLayoutEntry {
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

// How a mesh's color joins what is behind it, scaled by its alpha.
@(private)
Blend :: enum {
	None,
	Over,
	Add,
	Fade, // Over, keeping the alpha behind it.
}

// Compile `source`, starting at `vertex` and `fragment`. Without `layouts`
// the bindings come from the shader. A positive `depth_bias` pulls the mesh
// nearer. Blended meshes leave the depth buffer alone unless they are `dense`.
// Without `colors`, a mesh only fills the depth buffer.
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
	blend := Blend.None,
	vertex := "vertex",
	dense := false,
	colors := true,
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
		depthWriteEnabled = .True if blend == .None || dense else .False,
		depthCompare      = .GreaterEqual,
		depthBias         = depth_bias,
	}
	write_mask := wgpu.ColorWriteMaskFlags_All
	if !colors {
		write_mask = {}
	} else if depth && blend != .None {
		// The alpha is the packed color of what is behind. See `stationPackDiffuse` in radiance.slang.
		write_mask -= {.Alpha}
	}
	color_scale: wgpu.BlendFactor = .One if blend == .Add else .OneMinusSrcAlpha
	blending := wgpu.BlendState {
		color = {operation = .Add, srcFactor = .SrcAlpha, dstFactor = color_scale},
		alpha = {operation = .Add, srcFactor = .One, dstFactor = color_scale},
	}
	if blend == .Fade {
		blending.alpha = {operation = .Add, srcFactor = .Zero, dstFactor = .One}
	}
	return wgpu.DeviceCreateRenderPipeline(r.device, &{
		layout = layout,
		vertex = {
			module      = module,
			entryPoint  = vertex,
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
			targets     = &wgpu.ColorTargetState{format = format, blend = &blending if blend != .None else nil, writeMask = write_mask},
		},
	})
}

// Levels from `width` by `height` down to a single texel.
@(private, require_results)
full_levels :: proc(width, height: u32) -> u32 {
	return u32(bits.log2(uint(max(width, height)))) + 1
}

@(private, require_results)
level_view :: proc(texture: wgpu.Texture, format: wgpu.TextureFormat, level: u32, layer: u32 = 0) -> wgpu.TextureView {
	return wgpu.TextureCreateView(texture, &{
		format          = format,
		dimension       = ._2D,
		baseMipLevel    = level,
		mipLevelCount   = 1,
		baseArrayLayer  = layer,
		arrayLayerCount = 1,
		aspect          = .All,
	})
}

// Halve each level of `texture` into the next. It needs RenderAttachment usage.
@(private)
fill_mipmaps :: proc(texture: wgpu.Texture, format: wgpu.TextureFormat, levels: u32) {
	pipeline := create_pipeline(#load("mipmap.wgsl", string), {}, {}, format, false)
	defer wgpu.RenderPipelineRelease(pipeline)
	layout := wgpu.RenderPipelineGetBindGroupLayout(pipeline, 0)
	defer wgpu.BindGroupLayoutRelease(layout)
	encoder := wgpu.DeviceCreateCommandEncoder(r.device)
	defer wgpu.CommandEncoderRelease(encoder)
	for level in 1 ..< levels {
		source := level_view(texture, format, level - 1)
		defer wgpu.TextureViewRelease(source)
		target := level_view(texture, format, level)
		defer wgpu.TextureViewRelease(target)
		bindings := bind_group(layout, {{textureView = source}, {sampler = r.clamped}})
		defer wgpu.BindGroupRelease(bindings)
		fullscreen(encoder, target, pipeline, {bindings})
	}
	commands := wgpu.CommandEncoderFinish(encoder)
	defer wgpu.CommandBufferRelease(commands)
	wgpu.QueueSubmit(r.queue, {commands})
}
