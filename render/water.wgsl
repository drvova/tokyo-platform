// Floods the tracks, the hollows of the paving and the concourse in 2126, over the drawn scene. Every
// pixel also takes its ambient occlusion here, wet or dry, so that it is seen through
// the water rather than laid over it. Alpha keeps the distance to the surface.

@group(1) @binding(2) var dry: texture_2d<f32>;
@group(1) @binding(3) var occlusion: texture_2d<f32>;
@group(1) @binding(4) var waves: texture_2d<f32>;
@group(1) @binding(5) var<uniform> footsteps: array<vec4f, 6>; // Where in x and z, then when.
@group(1) @binding(6) var mirrors: texture_2d_array<f32>; // The tracks' or the concourse's, then the paving's.

// Match water.odin.
const TRACK_LEVEL = -.5;
const HALL_LEVEL = -4.55;

fn screenDistance_0(uv: vec2f) -> f32 {
  return distance_at(texel_at(uv));
}

fn waterLight_0(position: vec3f) -> f32 {
  let clip = (sun_projection * vec4f(position, 1)).xyz;
  return textureSampleCompareLevel(shadow_map, shadow_sampler, vec2f(clip.x, -clip.y) * .5 + .5, clip.z)
    * avatar_shadow(position) * cloud_shade(position);
}

fn waveRead_0(uv: vec2f) -> vec3f {
  return textureSampleLevel(waves, tiled, uv, 0).rgb;
}

fn footRead_0(i: i32) -> vec3f {
  return footsteps[i].xyz;
}

fn bankRead_0(uv: vec2f) -> f32 {
  return textureSampleLevel(banks, clamped, uv, 0).r;
}

fn stainRead_0(uv: vec2f) -> f32 {
  return textureSampleLevel(erosion, tiled, uv, 0).r;
}

fn skyRead_0(direction: vec3f, level: f32) -> vec3f {
  return textureSampleLevel(reflections, clamped, vec3f(-direction.x, direction.yz), level).rgb;
}

// The reflected camera already inverted the rows.
fn mirrorRead_0(uv: vec2f, deep: bool) -> vec3f {
  return textureSampleLevel(mirrors, clamped, uv, select(1, 0, deep), 0).rgb;
}

fn dryRead_0(uv: vec2f) -> vec3f {
  return textureSampleLevel(dry, clamped, flip(uv), 0).rgb;
}

fn bedRead_0(uv: vec2f, away: f32) -> vec3f {
  return occluded(occlusion, uv, away, dryRead_0(uv));
}

@fragment
fn fragment(@builtin(position) at: vec4f) -> @location(0) vec4f {
  return stationFlood_0(flip(at.xy / frame.viewport), 1 / post.half_extent, post.jitter,
    post.camera[0].xyz, post.camera[1].xyz, post.camera[2].xyz, frame.eye,
    vec2f(TRACK_LEVEL, HALL_LEVEL), frame.time, frame.sun, frame.fog_color,
    frame.uses_mirrors != 0, vec2f(textureDimensions(mirrors)), frame.mirror_share);
}
