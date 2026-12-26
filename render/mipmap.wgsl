// Halves a texture with linear filtering.

@group(0) @binding(0) var source: texture_2d<f32>;
@group(0) @binding(1) var smooth_sampler: sampler;

struct Varyings {
  @builtin(position) clip: vec4f,
  @location(0) uv: vec2f,
}

@vertex
fn vertex(@builtin(vertex_index) i: u32) -> Varyings {
  let at = vec2f(f32(i & 1) * 4 - 1, f32(i >> 1) * 4 - 1);
  return Varyings(vec4f(at, 0, 1), at * vec2f(.5, -.5) + .5);
}

@fragment
fn fragment(in: Varyings) -> @location(0) vec4f {
  return textureSampleLevel(source, smooth_sampler, in.uv, 0);
}
