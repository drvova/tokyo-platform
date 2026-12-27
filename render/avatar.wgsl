// A VRM avatar, toon shaded and outlined after MToon.

// Matches `Toon` in avatar.odin. Maps that a material lacks are plain white.
struct Toon {
  color: vec3f,
  opacity: f32,
  shade_color: vec3f, // Where the light does not reach.
  toony: f32, // How sharply light turns to shade.
  glow: vec3f,
  shift: f32, // Of the edge between them.
  matcap: vec3f,
  shift_strength: f32, // Of the map that moves the edge further.
  rim: vec3f,
  rim_lift: f32,
  outline_color: vec3f,
  outline_width: f32,
  normal_strength: vec2f,
  rim_power: f32,
  rim_lit: f32, // How far the light tints the rim.
  scroll: vec2f,
  turn: f32,
  outline_lit: f32,
  cutoff: f32,
  is_outline_on_screen: u32, // Whether its width is a share of the view, rather than in meters.
  uvs: array<mat3x3f, 9>, // For each map, in order.
}
@group(1) @binding(0) var<storage, read> joints: array<mat4x4f>; // To world space.
@group(2) @binding(0) var<uniform> toon: Toon;
@group(2) @binding(1) var color_map: texture_2d<f32>;
@group(2) @binding(2) var normal_map: texture_2d<f32>;
@group(2) @binding(3) var glow_map: texture_2d<f32>;
@group(2) @binding(4) var shade_map: texture_2d<f32>;
@group(2) @binding(5) var shift_map: texture_2d<f32>;
@group(2) @binding(6) var rim_map: texture_2d<f32>;
@group(2) @binding(7) var matcap_map: texture_2d<f32>;
@group(2) @binding(8) var outline_map: texture_2d<f32>; // Width, in green.
@group(2) @binding(9) var movement_map: texture_2d<f32>; // How far `scroll` and `turn` apply.
@group(2) @binding(10) var texels: sampler;

// Bounce from the sky and from the platform.
const SKY = vec3f(.70838, .81485, 1);
const GROUND = vec3f(.7913, .5972, .46208);

struct Vertex {
  @location(0) position: vec3f,
  @location(1) normal: vec3f,
  @location(2) uv: vec2f,
  @location(3) joints: vec4u,
  @location(4) weights: vec4f,
}

struct Varyings {
  @builtin(position) clip: vec4f,
  @location(0) position: vec3f,
  @location(1) normal: vec3f,
  @location(2) uv: vec2f,
}

fn moved(uv: vec2f) -> vec2f {
  let share = textureSampleLevel(movement_map, texels, uv_in(8, uv), 0).r;
  let angle = toon.turn * share;
  let c = cos(angle);
  let s = sin(angle);
  let p = uv - .5;
  return vec2f(p.x * c + p.y * s, p.y * c - p.x * s) + .5 + toon.scroll * share;
}

fn uv_in(map: i32, uv: vec2f) -> vec2f {
  return (toon.uvs[map] * vec3f(uv, 1)).xy;
}

fn pose(v: Vertex) -> Varyings {
  let skin = joints[v.joints.x] * v.weights.x + joints[v.joints.y] * v.weights.y
    + joints[v.joints.z] * v.weights.z + joints[v.joints.w] * v.weights.w;
  let position = (skin * vec4f(v.position, 1)).xyz;
  return Varyings(project(position), position, normalize((skin * vec4f(v.normal, 0)).xyz), v.uv);
}

@vertex
fn skin(v: Vertex) -> Varyings {
  return pose(v);
}

@vertex
fn shell(v: Vertex) -> Varyings {
  var out = pose(v);
  var width = toon.outline_width * textureSampleLevel(outline_map, texels, uv_in(7, moved(v.uv)), 0).g;
  if (toon.is_outline_on_screen != 0) {
    width *= out.clip.w / frame.projection[1].y;
  }
  out.position += out.normal * width;
  out.clip = project(out.position);
  return out;
}

@vertex
fn silhouette(v: Vertex) -> Varyings {
  var out = pose(v);
  let at = (frame.avatar_projection * vec4f(out.position, 1)).xyz;
  out.clip = vec4f(at.x * 2 - 1, 1 - at.y * 2, at.z, 1);
  return out;
}

@fragment
fn silhouette_mask(in: Varyings) {
  if (textureSample(color_map, texels, uv_in(0, in.uv)).a * toon.opacity <= toon.cutoff) {
    discard;
  }
}

fn shaded(position: vec3f, normal: vec3f, uv: vec2f, base: vec3f, open: f32) -> vec3f {
  let to_eye = normalize(frame.eye - position);
  let feather = 1 - toon.toony;
  let edge = toon.shift + textureSample(shift_map, texels, uv_in(4, uv)).r * toon.shift_strength;
  let lit = saturate((dot(normal, frame.sun) + edge + feather) / (2 * feather));
  let shade = toon.shade_color * textureSample(shade_map, texels, uv_in(3, uv)).rgb;
  let key = frame.avatar_key * open / PI;
  let daylight = mix(GROUND, SKY, normal.y * .5 + .5) * frame.avatar_fill / PI;
  let fill = daylight * (1 - .6 * concourse(position)) + lamplight(position, normal, .5) * .6;

  // The matcap is a picture of a sphere, looked up by where the normal points on screen.
  let view = mat3x3f(frame.view[0].xyz, frame.view[1].xyz, frame.view[2].xyz);
  let v = view * to_eye;
  let n = view * normal;
  let across = normalize(vec3f(v.z, 0, -v.x));
  let ball = vec2f(dot(across, n), dot(cross(v, across), n)) * .495 + .5;
  let sphere = textureSample(matcap_map, texels, uv_in(6, vec2f(ball.x, 1 - ball.y))).rgb * toon.matcap;
  let rim = pow(saturate(1 - dot(normal, to_eye) + toon.rim_lift), toon.rim_power) * toon.rim;
  let shine = (rim + sphere) * textureSample(rim_map, texels, uv_in(5, uv)).rgb;

  let glow = toon.glow * textureSample(glow_map, texels, uv_in(2, uv)).rgb;
  return key * mix(shade, base, lit) + fill * base + shine * mix(vec3f(1), key, toon.rim_lit) + glow;
}

// Share of the sun that reaches the avatar past the station and itself.
fn openness(in: Varyings) -> f32 {
  let p = in.position + normalize(in.normal) * .008;
  let clip = (sun_projection * vec4f(p, 1)).xyz;
  let station = four_taps(shadow_map, vec3f(vec2f(clip.x, -clip.y) * .5 + .5, clip.z + .000013), .75);
  return station * cloud_shade(p) * mix(avatar_shadow(p), 1, soften(in.position, .68, .42));
}

// `side` is negative where the back is seen, and `outward` where the normal is to be
// turned around once it is mapped.
fn look(in: Varyings, side: f32, outward: f32) -> vec4f {
  let uv = moved(in.uv);
  let base = textureSample(color_map, texels, uv_in(0, uv)) * vec4f(toon.color, toon.opacity);
  let slope = (textureSample(normal_map, texels, uv_in(1, uv)).xyz * 2 - 1) * vec3f(toon.normal_strength, 1);
  let normal = tilt(normalize(in.normal) * side, in.position, in.uv, slope) * outward;
  let color = shaded(in.position, normal, uv, base.rgb, openness(in));
  if (base.a <= toon.cutoff) {
    discard;
  }
  return vec4f(color, base.a);
}

@fragment
fn surface(in: Varyings, @builtin(front_facing) front: bool) -> @location(0) vec4f {
  let seen = look(in, select(-1., 1., front), 1);
  return vec4f(add_fog(seen.rgb, in.position), seen.a);
}

@fragment
fn outline(in: Varyings) -> @location(0) vec4f {
  // The inside of a shell around the avatar, lit as its outside.
  let seen = look(in, -1, -1);
  return vec4f(add_fog(toon.outline_color * mix(vec3f(1), seen.rgb, toon.outline_lit), in.position), seen.a);
}
