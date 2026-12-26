// Filters a cube map for reflections in ever rougher surfaces. After the PMREM
// generator of three.js r187 (MIT).
//
// Cube maps hold the world mirrored along x, which lets their faces be drawn by
// an ordinary camera.

@group(0) @binding(0) var environment: texture_cube<f32>;
@group(0) @binding(1) var smooth_sampler: sampler;

const PI = 3.141592653589793;
// Match `CUBE_FACES` in reflections.odin.
const FORWARD = array(vec3f(-1, 0, 0), vec3f(1, 0, 0), vec3f(0, 1, 0), vec3f(0, -1, 0), vec3f(0, 0, 1), vec3f(0, 0, -1));
const UP = array(vec3f(0, 1, 0), vec3f(0, 1, 0), vec3f(0, 0, -1), vec3f(0, 0, 1), vec3f(0, 1, 0), vec3f(0, 1, 0));
// Matches `REFLECTION_LEVELS` in reflections.odin.
const ROUGHEST = 5.;
const SAMPLES = 256u;
// Rough levels weigh every texel of this small source level instead of sampling.
const COARSE_SIZE = 16;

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

fn light_from(direction: vec3f, level: f32) -> vec3f {
  return textureSampleLevel(environment, smooth_sampler, vec3f(-direction.x, direction.yz), level).rgb;
}

fn level_roughness(level: u32) -> f32 {
  return 1 - sqrt(1 - f32(level) / ROUGHEST);
}

@fragment
fn resample(in: Varyings) -> @location(0) vec4f {
  return vec4f(light_from(in.direction, 0), 1);
}

// Samples the GGX lobe around the normal, seen head on. Each sample reads the
// source level whose texels cover its share of the lobe, which hides the noise.
@fragment
fn sample_lobe(in: Varyings) -> @location(0) vec4f {
  let n = normalize(in.direction);
  let roughness = level_roughness(in.level);
  let alpha = roughness * roughness;
  let a2 = alpha * alpha;
  let size = f32(textureDimensions(environment).x);
  let bias = log2(size) + .5 * log2(6 / (f32(SAMPLES) * a2)) + .5;
  let up = select(vec3f(1, 0, 0), vec3f(0, 0, 1), abs(n.z) < .999);
  let tangent = normalize(cross(up, n));
  let bitangent = cross(n, tangent);
  var light = vec3f();
  var total = 0.;
  for (var i = 0u; i < SAMPLES; i += 1) {
    let x = f32(i) / f32(SAMPLES);
    let q = 1 / (1 - x + a2 * x);
    let nl = (1 - x - a2 * x) * q;
    if (nl <= 0) {
      continue;
    }
    let phi = f32(reverseBits(i)) * 2.3283064365386963e-10 * 2 * PI;
    let sine = 2 * alpha * sqrt(x * (1 - x)) * q;
    let direction = n * nl + (tangent * cos(phi) + bitangent * sin(phi)) * sine;
    light += light_from(direction, max(log2(a2 * q) + bias, 0)) * nl;
    total += nl;
  }
  return vec4f(light / total, 1);
}

// Weighs every texel by the GGX lobe and its solid angle. Opposite texels are
// visited together, since only one of them faces the normal.
@fragment
fn integrate_lobe(in: Varyings) -> @location(0) vec4f {
  let n = normalize(in.direction);
  let roughness = level_roughness(in.level);
  let alpha = roughness * roughness;
  let a2 = alpha * alpha;
  let level = log2(f32(textureDimensions(environment).x) / f32(COARSE_SIZE));
  var light = vec3f();
  var total = 0.;
  for (var face = 0; face < 3; face += 1) {
    for (var y = 0; y < COARSE_SIZE; y += 1) {
      for (var x = 0; x < COARSE_SIZE; x += 1) {
        let at = (vec2f(vec2i(x, y)) + .5) * 2 / f32(COARSE_SIZE) - 1;
        var direction = select(select(vec3f(at, 1), vec3f(at.x, 1, at.y), face == 1), vec3f(1, at), face == 0);
        let nearness = inverseSqrt(dot(at, at) + 1);
        let facing = dot(n, direction);
        direction *= select(1., -1., facing < 0);
        let nl = abs(facing) * nearness;
        let d = a2 + 1 + (a2 - 1) * nl;
        let weight = nl * nearness * nearness * nearness / (d * d);
        light += light_from(direction, level) * weight;
        total += weight;
      }
    }
  }
  return vec4f(light / total, 1);
}
