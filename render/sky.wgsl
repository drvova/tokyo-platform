// Sunrise sky: a panorama over a hand-made gradient, with the sun's disc and glow.
// The eclipse covers it.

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

// Turns and lifts the panorama so that its sun meets the key light, easing the
// lift away towards the zenith and leaving the horizon in place.
fn panorama_light(ray: vec3f) -> vec3f {
  let elevation = asin(clamp(ray.y, -1., 1.));
  let azimuth = atan2(ray.z, ray.x) - atan2(frame.sun.z, frame.sun.x);
  let sun_height = asin(frame.sun.y);
  let lift = (sun_height - .0399) * (1 - smoothstep(sun_height, 1.55, elevation));
  let uv = vec2f(.60034 + azimuth / (2 * PI), .5 + (elevation - lift) / PI);
  return max(textureSampleLevel(panorama, around, uv, 0).rgb, vec3f());
}

@fragment
fn fragment(in: Varyings) -> @location(0) vec4f {
  let ray = normalize(in.ray);
  let d = distance(ray, frame.sun);
  let light = panorama_light(ray);
  let high = mix(vec3f(.19, .4, .78), light * vec3f(.38, .46, .65), .71);
  let horizon = mix(vec3f(.89, .485, .232), vec3f(.27, .51, .85), smoothstep(.015, .52, ray.y));
  let base = mix(horizon, high, smoothstep(.23, .57, ray.y));
  let disc = 1 - smoothstep(.007, .009, d);
  let halo = vec3f(1, .465, .091) * (.047 / (d * d + .014) + disc * 38);
  let glow = vec3f(1, .53, .19) * min(vec3f(.53), light * .049) * exp(d * -2.9);
  var sky = base + halo + glow;
  if (frame.night > 0) {
    sky = eclipsed_sky(ray, sky);
  }
  return vec4f(sky, 1);
}
