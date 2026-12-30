// Halves and softens its source. `bright`, for the first level, keeps only what is
// bright enough to glow.

@group(0) @binding(0) var source: texture_2d<f32>;
@group(0) @binding(1) var clamping: sampler;

@vertex
fn vertex(@builtin(vertex_index) i: u32) -> @builtin(position) vec4f {
  return vec4f(f32(i & 1) * 4 - 1, f32(i >> 1) * 4 - 1, 0, 1);
}

fn bloomRead_0(at: vec2f) -> vec3f {
  return textureSampleLevel(source, clamping, at, 0).rgb;
}

fn soften(at: vec2f, first: bool) -> vec4f {
  let size = vec2f(textureDimensions(source));
  let middle = at / max(floor(size / 2), vec2f(1));
  return vec4f(stationBloom_0(middle, size, first), 1);
}

@fragment
fn bright(@builtin(position) at: vec4f) -> @location(0) vec4f {
  return soften(at.xy, true);
}

@fragment
fn again(@builtin(position) at: vec4f) -> @location(0) vec4f {
  return soften(at.xy, false);
}
