// Filters a cube map for reflections in ever rougher surfaces. After the PMREM
// generator of three.js r187 (MIT).
//
// Cube maps hold the world mirrored along x, which lets their faces be drawn by
// an ordinary camera.

@group(0) @binding(0) var environment: texture_cube<f32>;
@group(0) @binding(1) var smooth_sampler: sampler;

// Match `CUBE_FACES` in reflections.odin.
const FORWARD = array(vec3f(-1, 0, 0), vec3f(1, 0, 0), vec3f(0, 1, 0), vec3f(0, -1, 0), vec3f(0, 0, 1), vec3f(0, 0, -1));
const UP = array(vec3f(0, 1, 0), vec3f(0, 1, 0), vec3f(0, 0, -1), vec3f(0, 0, 1), vec3f(0, 1, 0), vec3f(0, 1, 0));
// Matches `REFLECTION_LEVELS` in reflections.odin.
const ROUGHEST = 5.;
struct Varyings {
  @builtin(position) clip: vec4f,
  @location(0) direction: vec3f,
  @location(1) @interpolate(flat, either) level: u32,
}

// One triangle over a face. The instance is the face plus six times the level.
@vertex
fn vertex(@builtin(vertex_index) i: u32, @builtin(instance_index) target_index: u32) -> Varyings {
  let at = vec2f(f32(i & 1) * 4 - 1, f32(i >> 1) * 4 - 1);
  var forward = FORWARD;
  var up = UP;
  let f = forward[target_index % 6];
  let u = up[target_index % 6];
  return Varyings(vec4f(at, 0, 1), f + cross(f, u) * at.x + u * at.y, target_index / 6);
}

fn cubeLight_0(direction: vec3f, level: f32) -> vec3f {
  return textureSampleLevel(environment, smooth_sampler, vec3f(-direction.x, direction.yz), level).rgb;
}

fn filtered(in: Varyings, integrate: bool) -> vec4f {
  let size = f32(textureDimensions(environment).x);
  return vec4f(stationPrefilter_0(in.direction, f32(in.level) / ROUGHEST, size, integrate), 1);
}

@fragment
fn resample(in: Varyings) -> @location(0) vec4f {
  return vec4f(cubeLight_0(in.direction, 0), 1);
}

@fragment
fn sample_lobe(in: Varyings) -> @location(0) vec4f {
  return filtered(in, false);
}

@fragment
fn integrate_lobe(in: Varyings) -> @location(0) vec4f {
  return filtered(in, true);
}
