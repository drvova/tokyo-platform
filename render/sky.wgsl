// A panorama over a hand-made gradient, with the sun's disc and glow: the sunrise,
// which the eclipse covers, or summer in 2126.

@group(1) @binding(0) var panorama: texture_2d<f32>;
@group(1) @binding(1) var around: sampler;

struct Varyings {
  @builtin(position) clip: vec4f,
  @location(0) ray: vec3f,
}

// One triangle over the target, at the far end of the reversed depth range.
@vertex
fn vertex(@builtin(vertex_index) i: u32) -> Varyings {
  let at = vec2f(f32(i & 1) * 4 - 1, f32(i >> 1) * 4 - 1);
  let ray = vec3f((at + frame.projection[2].xy) / vec2f(frame.projection[0][0], frame.projection[1][1]), -1);
  return Varyings(vec4f(at, 0, 1), (vec4f(ray, 0) * frame.view).xyz);
}

// Turns and, at sunrise, lifts the panorama so that its sun meets the key light,
// easing the lift away towards the zenith and leaving the horizon in place.
fn panorama_light(ray: vec3f) -> vec3f {
  let uv = stationPanorama_0(ray, frame.sun, frame.is_future != 0);
  return max(textureSampleLevel(panorama, around, uv, 0).rgb, vec3f());
}

@fragment
fn fragment(in: Varyings) -> @location(0) vec4f {
  let ray = normalize(in.ray);
  var sky = stationSky_0(ray, frame.sun, panorama_light(ray), frame.is_future != 0);
  if (frame.is_future == 0 && frame.night > 0) {
    sky = stationNightSky_0(ray, sky, frame.sun, frame.seconds, frame.disk, frame.night);
  }
  return vec4f(sky, 1);
}
