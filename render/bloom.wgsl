// Halves and softens its source. `bright`, for the first level, keeps only what is
// bright enough to glow.

@group(0) @binding(0) var source: texture_2d<f32>;
@group(0) @binding(1) var clamping: sampler;

@vertex
fn vertex(@builtin(vertex_index) i: u32) -> @builtin(position) vec4f {
  return vec4f(f32(i & 1) * 4 - 1, f32(i >> 1) * 4 - 1, 0, 1);
}

fn tap(at: vec2f, least: f32, most: f32) -> vec3f {
  return max(min(textureSampleLevel(source, clamping, at, 0).rgb, vec3f(most)) - least, vec3f());
}

fn soften(at: vec2f, least: f32, most: f32) -> vec4f {
  let size = vec2f(textureDimensions(source));
  let middle = at / max(floor(size / 2), vec2f(1));
  var total = tap(middle, least, most) * 4;
  for (var i = 0; i < 4; i++) {
    let corner = vec2f(f32(i & 1), f32(i >> 1)) * 2 - 1;
    total += tap(middle + corner * .95 / size, least, most) * 2 + tap(middle + corner * 2.16 / size, least, most);
  }
  return vec4f(total / 16, 1);
}

@fragment
fn bright(@builtin(position) at: vec4f) -> @location(0) vec4f {
  return soften(at.xy, .69, 9);
}

@fragment
fn again(@builtin(position) at: vec4f) -> @location(0) vec4f {
  return soften(at.xy, 0, 1e9);
}
