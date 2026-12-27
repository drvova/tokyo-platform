package render

import "vendor:wgpu"

import "ktx2"

// Compute shaders that decode BC blocks into plain texels, for the GPUs that cannot
// sample them. Most phones have one.
@(private, require_results)
block_decoder :: proc(format: ktx2.Format) -> string {
	switch format {
	case .BC5_Unorm:  return #load("bc5.wgsl")
	case .BC6H_Float: return #load("bc6h.wgsl")
	case .BC7_sRGB:   return #load("bc7.wgsl")
	}
	return ""
}

// Matches `Params` in the shaders.
@(private)
Block_Level :: struct {
	width, height: u32, // Of what is written.
	columns:       u32, // Of blocks.
	_:             u32,
}

@(private)
DECODER_GROUP :: 8

// Plain texels take four times the memory of blocks or more, so what is decoded has
// half the resolution. bc6h.wgsl halves the largest level itself. The others start
// from the second.
@(private, require_results)
upload_decoded :: proc(source: ktx2.Texture) -> wgpu.Texture {
	module := shader_module(block_decoder(source.format))
	defer wgpu.ShaderModuleRelease(module)
	pipeline := wgpu.DeviceCreateComputePipeline(r.device, &{compute = {module = module, entryPoint = "main"}})
	defer wgpu.ComputePipelineRelease(pipeline)
	layout := wgpu.ComputePipelineGetBindGroupLayout(pipeline, 0)
	defer wgpu.BindGroupLayoutRelease(layout)

	is_halved := source.format == .BC6H_Float
	first := 0 if is_halved || len(source.levels) == 1 else 1
	levels := source.levels[first:1] if is_halved else source.levels[first:]
	extent :: proc(source: ktx2.Texture, level: int) -> wgpu.Extent3D {
		return {ktx2.mip_extent(source.width, level), ktx2.mip_extent(source.height, level), source.layers}
	}
	size := extent(source, 1 if is_halved else first)
	format := wgpu.TextureFormat.RGBA16Float if is_halved else .RGBA8Unorm
	usage := wgpu.TextureUsageFlags{.TextureBinding, .StorageBinding}
	if source.format == .BC7_sRGB {
		usage += {.CopySrc}
	}
	decoded := create_texture(format, size, u32(len(levels)), usage = usage)

	encoder := wgpu.DeviceCreateCommandEncoder(r.device)
	defer wgpu.CommandEncoderRelease(encoder)
	pass := wgpu.CommandEncoderBeginComputePass(encoder)
	defer wgpu.ComputePassEncoderRelease(pass)
	wgpu.ComputePassEncoderSetPipeline(pass, pipeline)
	for blocks, i in levels {
		target := extent(source, 1 if is_halved else first + i)
		numbers := wgpu.DeviceCreateBufferWithData(r.device, &{usage = {.Uniform}}, Block_Level{
			width   = target.width,
			height  = target.height,
			columns = ktx2.blocks(ktx2.mip_extent(source.width, first + i)),
		})
		defer wgpu.BufferRelease(numbers)
		groups_x := (target.width + DECODER_GROUP - 1) / DECODER_GROUP
		groups_y := (target.height + DECODER_GROUP - 1) / DECODER_GROUP
		size := len(blocks) / int(source.layers)
		for layer in 0 ..< source.layers {
			// A buffer each, because a binding cannot start at any block of one.
			packed := wgpu.DeviceCreateBufferWithDataSlice(r.device, &{usage = {.Storage}}, blocks[size * int(layer):][:size])
			defer wgpu.BufferRelease(packed)
			view := level_view(decoded, format, u32(i), layer)
			defer wgpu.TextureViewRelease(view)
			bindings := bind_group(layout, {
				{buffer = packed, size = u64(size)},
				{textureView = view},
				{buffer = numbers, size = size_of(Block_Level)},
			})
			defer wgpu.BindGroupRelease(bindings)
			wgpu.ComputePassEncoderSetBindGroup(pass, 0, bindings)
			wgpu.ComputePassEncoderDispatchWorkgroups(pass, groups_x, groups_y, 1)
		}
	}
	wgpu.ComputePassEncoderEnd(pass)

	texture := decoded
	if source.format == .BC7_sRGB {
		// Shaders cannot write to a format that decodes sRGB when it is sampled.
		texture = create_texture(.RGBA8UnormSrgb, size, u32(len(levels)))
		for i in u32(0) ..< u32(len(levels)) {
			area := extent(source, first + int(i))
			wgpu.CommandEncoderCopyTextureToTexture(
				encoder,
				&{texture = decoded, mipLevel = i}, &{texture = texture, mipLevel = i},
				&area,
			)
		}
	}
	commands := wgpu.CommandEncoderFinish(encoder)
	defer wgpu.CommandBufferRelease(commands)
	wgpu.QueueSubmit(r.queue, {commands})
	if texture != decoded {
		destroy_texture(decoded)
	}
	return texture
}
