// Depth of the static station as seen from the sun.

@group(0) @binding(0) var<uniform> sun_projection: mat4x4f;

struct Cut_Out {
  @builtin(position) clip: vec4f,
  @location(0) uv: vec2f,
}
@group(1) @binding(0) var<uniform> cutoff: f32;
@group(1) @binding(1) var alpha: texture_2d<f32>;
@group(1) @binding(2) var clamped: sampler;

struct Instance {
  @location(1) x: vec4f,
  @location(2) y: vec4f,
  @location(3) z: vec4f,
  @location(4) origin: vec4f,
}

fn project(position: vec3f, i: Instance) -> vec4f {
  return sun_projection * mat4x4f(i.x, i.y, i.z, i.origin) * vec4f(position, 1);
}

@vertex
fn solid(@location(0) position: vec3f, instance: Instance) -> @builtin(position) vec4f {
  return project(position, instance);
}

@vertex
fn cut_out(@location(0) position: vec3f, instance: Instance, @location(5) uv: vec2f) -> Cut_Out {
  return Cut_Out(project(position, instance), uv);
}

@fragment
fn cut_out_mask(in: Cut_Out) {
  if (textureSample(alpha, clamped, in.uv).r <= cutoff) {
    discard;
  }
}
