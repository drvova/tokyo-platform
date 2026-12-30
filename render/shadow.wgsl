// Depth of the static station as seen from the sun.

@group(0) @binding(0) var<uniform> sun_projection: mat4x4f;

struct Cut_Out {
  @builtin(position) clip: vec4f,
  @location(0) uv: vec2f,
}
struct Outline {
  cutoff: f32,
  sways: u32,
}
@group(1) @binding(0) var<uniform> outline: Outline;
@group(1) @binding(1) var alpha: texture_2d<f32>;
@group(1) @binding(2) var clamped: sampler;

fn project(position: vec3f, instance: Instance) -> vec4f {
  return sun_projection * vec4f(place(position, instance), 1);
}

@vertex
fn solid(@location(0) position: vec3f, instance: Instance) -> @builtin(position) vec4f {
  return project(position, instance);
}

@vertex
fn cut_out(@location(0) position: vec3f, instance: Instance, @location(5) uv: vec2f) -> Cut_Out {
  return Cut_Out(project(select(position, stationFlutter_0(position, uv.y, 0), outline.sways != 0), instance), uv);
}

@fragment
fn cut_out_mask(in: Cut_Out) {
  if (textureSample(alpha, clamped, in.uv).r <= outline.cutoff) {
    discard;
  }
}
