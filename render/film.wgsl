// The camera: motion blur, a wide lens, glare, exposure and grain.

@group(1) @binding(2) var scene: texture_2d<f32>;
@group(1) @binding(3) var occlusion: texture_2d<f32>;
@group(1) @binding(4) var shafts: texture_2d<f32>;
@group(1) @binding(5) var bloom: texture_2d<f32>; // One level for each radius.
@group(1) @binding(6) var exposure: texture_2d<f32>; // One texel, from meter.wgsl.

fn filmRead_0(place: vec2f) -> vec3f {
  return textureSampleLevel(scene, clamped, flip(place), 0).rgb;
}

fn filmDepth_0(place: vec2f) -> f32 {
  return distance_at(texel_at(place));
}

// Glare, a star and a faint ghost while the sun is in the picture and unobstructed.
fn glare(place: vec2f) -> vec3f {
  let sun = post.sun_place.xy;
  if (post.sun_place.z < .01 || max(abs(sun.x - .5), abs(sun.y - .5)) > .49) {
    return vec3f();
  }
  var visible = 0.;
  for (var i = 0; i < 5; i++) {
    let angle = f32(i) * 1.257;
    visible += step(392., distance_at(texel_at(sun + vec2f(cos(angle), sin(angle)) * .004))) * .2;
  }
  return stationGlare_0(place, sun, frame.viewport.x / frame.viewport.y, visible);
}

struct Developed {
  color: vec3f,
  place: vec2f, // Where the lens took it from.
  grain: f32,
}

fn develop(at: vec2f, metered: f32) -> Developed {
  let lens = flip(at / frame.viewport) * 2 - 1;
  let edge = dot(lens, lens);
  let source = select(vec2f(.5), clamp(post.sun_place.xy, vec2f(-.3), vec2f(1.3)), post.sun_place.z > .04);
  let lens_effect = stationLens_0(lens, source, frame.viewport.x / frame.viewport.y, frame.seconds, frame.disk);
  let place = lens_effect.xy;
  let flash = lens_effect.z;
  var color = stationFocus_0(lens, source, lens_effect, post.walking, frame.viewport);
  let p = seen(place);
  if (post.is_moving != 0) {
    color = stationShutter_0(place, color, -p.z, previous_clip(p).xyw, post.elapsed, frame.viewport);
  }
  // The water has already done this in 2126.
  if (frame.is_future == 0) {
    color = occluded(occlusion, place, -p.z, color);
  }

  var glow = vec3f();
  var strengths = array(.25, .23, .22, .3, .35);
  for (var i = 0; i < 5; i++) {
    glow += textureSampleLevel(bloom, clamped, flip(place), f32(i)).rgb * strengths[i];
  }
  let air = enlarge(shafts, 3, place, -p.z, .5, .004, 120);
  let ray = normalize((post.camera * vec4f(p, 0)).xyz);
  color += stationFilmLight_0(glow, air, glare(place), frame.is_future != 0, frame.night, frame.disk, flash, ray, frame.sun);
  let graded = stationGrade_0(color * metered, edge, frame.is_future != 0);
  let grain = pixel_noise(vec2f(at.x, frame.viewport.y - at.y) + fract(post.time * 13) * 243) - .5;
  return Developed(graded.rgb, place, grain * (select(.025, .016, frame.is_future != 0) - graded.w * .012));
}

struct Exposed {
  @builtin(position) clip: vec4f,
  @location(0) @interpolate(flat) metered: f32,
}

// Reads the exposure for all of the picture. The fragments have no texture left to spare.
@vertex
fn expose(@builtin(vertex_index) i: u32) -> Exposed {
  return Exposed(corner(i), textureLoad(exposure, vec2u(), 0).r);
}

@fragment
fn fragment(in: Exposed) -> @location(0) vec4f {
  let shot = develop(in.clip.xy, in.metered);
  return vec4f(encode(shot.color) + shot.grain, 1);
}

// Leaves the light linear for crossing.wgsl, with the distance to what is seen.
@fragment
fn still(in: Exposed) -> @location(0) vec4f {
  let shot = develop(in.clip.xy, in.metered);
  var away = max(1., -seen(shot.place).z);
  if (frame.is_future != 0) {
    away = textureSampleLevel(scene, clamped, flip(shot.place), 0).a;
  }
  return vec4f(shot.color + shot.grain, away);
}
