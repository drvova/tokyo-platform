// Shared by every material lit by the station: the frame, the sun and the
// probe field. Vectors are in world space.

struct Frame {
  view: mat4x4f,
  projection: mat4x4f,
  eye: vec3f,
  train_nose: f32,
  sun: vec3f,
  fog_density: f32,
  sun_power: vec3f,
  mirror: f32, // Strength of the reflections.
  fog_color: vec3f,
  // The eclipse, as in sim/timeline.odin.
  seconds: f32, // Since the crossing, or negative outside one.
  viewport: vec2f, // Pixels.
  night: f32,
  disk: f32,
  crossing_z: f32,
  is_future: u32, // Whether this is 2126.
  time: f32, // Seconds, for the breeze and the water.
  dust_time: f32, // Seconds, for the dust.
  // Into the avatar's shadow map: texture coordinates, then depth. Zero without one.
  avatar_projection: mat4x4f,
  // Between the avatar's eyes and at the throat, far below the ground without one.
  eyes: vec3f,
  avatar_fill: f32, // Strength of the sky's light on the avatar.
  neck: vec3f,
  avatar_key: vec3f, // The sun's light on the avatar.
  mirror_share: vec2f, // Of the mirror's image, taken up by the paving's reflections.
  mirror_level: f32, // The water that this scene is reflected in, or far below without.
  uses_mirrors: u32, // Whether the water reflects those instead of what is on the screen.
}
@group(0) @binding(0) var<uniform> frame: Frame;
@group(0) @binding(1) var<uniform> sun_projection: mat4x4f;
@group(0) @binding(2) var shadow_map: texture_depth_2d;
@group(0) @binding(3) var shadow_sampler: sampler_comparison;
@group(0) @binding(4) var avatar_shadow_map: texture_depth_2d;
// The avatar's materials have too many maps to bind what follows as well.
@group(0) @binding(5) var probes: texture_3d<f32>;
@group(0) @binding(6) var dfg_table: texture_2d<f32>;
@group(0) @binding(7) var clamped: sampler;
@group(0) @binding(8) var reflections: texture_cube<f32>;

// Where the mesh being drawn stands.
struct Placement {
  origin: vec3f,
  is_train: u32,
}
@group(0) @binding(9) var<uniform> placement: Placement;

// What a century has left on the station. See ruin.wgsl and water.wgsl.
@group(0) @binding(10) var repeating: sampler; // For photographs.
@group(0) @binding(11) var erosion: texture_2d<f32>; // Stains, cracks and grain.
@group(0) @binding(12) var rust: texture_2d<f32>;
@group(0) @binding(13) var moss: texture_2d<f32>;
@group(0) @binding(14) var litter: texture_2d<f32>;
@group(0) @binding(15) var asphalt: texture_2d<f32>;
@group(0) @binding(16) var banks: texture_2d<f32>; // How far inside a puddle, in meters.
@group(0) @binding(17) var tiled: sampler; // For generated maps.

// Interleaved gradient noise, which any few neighboring pixels spread evenly.
fn pixel_noise(pixel: vec2f) -> f32 {
  return fract(52.9829189 * fract(dot(pixel, vec2f(.06711056, .00583715))));
}

fn project(position: vec3f) -> vec4f {
  return frame.projection * (frame.view * vec4f(position, 1));
}

// Whether this scene is drawn for the water to reflect, which spares some detail.
fn is_reflection() -> bool {
  return frame.mirror_level > -500;
}

const PI = 3.141592653589793;
const PROBE_CELLS = vec3f(32, 12, 224);
const PROBE_ORIGIN = vec3f(-7.75, -.75, -55.75);
const PROBE_PITCH = .5;
const TRAIN_LENGTH = 240.;
// Reflectance of a dielectric seen head on.
const DIELECTRIC = .04;

// Turns `normal` by `slope`, given in tangent space. The tangents come from screen
// derivatives, so meshes need none.
fn tilt(normal: vec3f, position: vec3f, uv: vec2f, slope: vec3f) -> vec3f {
  let across = cross(normal, dpdx(position));
  let down = cross(-dpdy(position), normal);
  let duv_x = dpdx(uv);
  let duv_y = -dpdy(uv);
  let tangent = down * duv_x.x + across * duv_y.x;
  let bitangent = down * duv_x.y + across * duv_y.y;
  let longest = max(dot(tangent, tangent), dot(bitangent, bitangent));
  let scale = select(inverseSqrt(longest), 0., longest == 0.);
  return normalize((tangent * slope.x + bitangent * slope.y) * scale + normal * slope.z);
}

// BC5 stores x and y; z follows from unit length.
fn perturb_normal(normal: vec3f, position: vec3f, uv: vec2f, sampled: vec2f, strength: f32) -> vec3f {
  let xy = sampled * 2 - 1;
  return tilt(normal, position, uv, vec3f(xy * strength, sqrt(saturate(1 - dot(xy, xy)))));
}

// How far a point is into the concourse and the foot of its stairs, out of the daylight.
// Matches stairs/ and model/concourse.odin. In 2126 it is under water, without lamps.
fn concourse(position: vec3f) -> f32 {
  let is_there = frame.is_future == 0 && abs(position.x) < 3.8 && position.z < -12 && position.z > -38.5;
  return select(0., smoothstep(1.2, 3., -position.y), is_there);
}

// Light arriving from each side of the cell, weighted by how far the normal
// faces it, fading to a sky gradient outside the station.
fn probe_light(position: vec3f, normal: vec3f) -> vec3f {
  let outdoors = smoothstep(6.4, 8., abs(position.x)) + smoothstep(51., 56., abs(position.z))
    + smoothstep(3.9, 5., position.y) + smoothstep(.3, 1.8, -position.y);
  var sky = mix(vec3f(.125, .098, .082), vec3f(.48, .57, .73), normal.y * .5 + .5);
  // The lamps light the floor first, then the walls, and the ceiling from there.
  let lamps = mix(vec3f(.2, .195, .175), vec3f(.62, .635, .6), normal.y * .5 + .5);
  sky = mix(sky, lamps, concourse(position));
  if (outdoors >= 1) {
    return sky;
  }
  let cell = clamp((position + normal * .185 - PROBE_ORIGIN) / PROBE_PITCH, vec3f(), PROBE_CELLS - 1);
  let at = (cell + .5) / PROBE_CELLS;
  let face = select(vec3f(1, 3, 5), vec3f(0, 2, 4), normal >= vec3f());
  let weight = normal * normal;
  let light = textureSampleLevel(probes, clamped, vec3f((face.x + at.x) / 6, at.yz), 0).rgb * weight.x
    + textureSampleLevel(probes, clamped, vec3f((face.y + at.x) / 6, at.yz), 0).rgb * weight.y
    + textureSampleLevel(probes, clamped, vec3f((face.z + at.x) / 6, at.yz), 0).rgb * weight.z;
  return mix(light, sky, outdoors);
}

// Share of the sun left by the static station. Five filtered taps on a spiral,
// turned differently at each pixel so banding becomes fine noise.
fn station_shadow(position: vec3f, pixel: vec2f) -> f32 {
  let clip = (sun_projection * vec4f(position, 1)).xyz;
  let at = vec2f(clip.x, -clip.y) * .5 + .5;
  if (any(at < vec2f()) || any(at > vec2f(1)) || clip.z > 1) {
    return 1;
  }
  let radius = 1.58 / vec2f(textureDimensions(shadow_map));
  let turn = pixel_noise(pixel) * 2 * PI;
  var lit = 0.;
  for (var i = 0.; i < 5; i += 1) {
    let angle = i * 2.399963229728653 + turn;
    let tap = at + vec2f(cos(angle), sin(angle)) * sqrt((i + .5) / 5) * radius;
    lit += textureSampleCompareLevel(shadow_map, shadow_sampler, tap, clip.z + .000013);
  }
  return lit / 5;
}

// Four filtered taps around `at`, whose z is the depth to compare.
fn four_taps(map: texture_depth_2d, at: vec3f, radius: f32) -> f32 {
  let texel = radius / vec2f(textureDimensions(map));
  return (textureSampleCompareLevel(map, shadow_sampler, at.xy + vec2f(-1, -.5) * texel, at.z)
    + textureSampleCompareLevel(map, shadow_sampler, at.xy + vec2f(.5, -1) * texel, at.z)
    + textureSampleCompareLevel(map, shadow_sampler, at.xy + vec2f(1, .5) * texel, at.z)
    + textureSampleCompareLevel(map, shadow_sampler, at.xy + vec2f(-.5, 1) * texel, at.z)) / 4;
}

// Share of the sun left by the avatar, whose map covers little of the station.
fn avatar_shadow(position: vec3f) -> f32 {
  let at = (frame.avatar_projection * vec4f(position, 1)).xyz;
  if (any(abs(at - .5) >= vec3f(.5))) {
    return 1;
  }
  return four_taps(avatar_shadow_map, at + vec3f(0, 0, .00045), .95);
}

// How far to lift the avatar's own shade, which would pile up in the narrow gaps
// around the eyes and under the chin.
fn soften(position: vec3f, around_eyes: f32, at_throat: f32) -> f32 {
  let eyes = 1 - smoothstep(.055, .145, distance(position, frame.eyes));
  let throat = 1 - smoothstep(.052, .089, distance(position, frame.neck));
  return max(eyes * around_eyes, throat * at_throat);
}

// Soft shadow of the passing train: how much of the sunbeam its box covers. The
// train lies inside its own box, so it is left out. None run in 2126.
fn train_shadow(position: vec3f) -> f32 {
  if (placement.is_train != 0 || frame.is_future != 0) {
    return 1;
  }
  let a = (vec3f(-7.42, -.37, frame.train_nose - TRAIN_LENGTH) - position) / frame.sun;
  let b = (vec3f(-4.56, 2.72, frame.train_nose) - position) / frame.sun;
  let enter = min(a, b);
  let leave = max(a, b);
  let covered = min(leave.x, min(leave.y, leave.z)) - max(0., max(enter.x, max(enter.y, enter.z)));
  return 1 - smoothstep(0., .138, covered);
}

// GGX distribution times Smith visibility.
fn specular_lobe(roughness: f32, nl: f32, nv: f32, nh: f32) -> f32 {
  let alpha = roughness * roughness;
  let a2 = alpha * alpha;
  let visibility = .5 / max(nl * sqrt(a2 + (1 - a2) * nv * nv) + nv * sqrt(a2 + (1 - a2) * nl * nl), 1e-6);
  let d = 1 - nh * nh * (1 - a2);
  return visibility * a2 / (d * d * PI);
}

// The station seen in a surface, blurred by its roughness. Rough surfaces lean
// towards the light in front of them. The cube map is mirrored along x.
fn reflected_light(to_eye: vec3f, normal: vec3f, roughness: f32) -> vec3f {
  let r2 = roughness * roughness;
  let toward = normalize(mix(reflect(-to_eye, normal), normal, r2 * r2));
  let level = f32(textureNumLevels(reflections) - 1) * roughness * (2 - roughness);
  return textureSampleLevel(reflections, clamped, vec3f(-toward.x, toward.yz), level).rgb * frame.mirror;
}

struct Surface {
  position: vec3f,
  geometry_normal: vec3f, // Before normal mapping.
  normal: vec3f,
  color: vec3f,
  roughness: f32,
  metalness: f32,
  emission: vec3f,
}

// Light reflected once, and light bounced again between facets, by a surface
// lit evenly from all sides. After Fdez-Aguera.
struct Scattering {
  single: vec3f,
  multiple: vec3f,
}

fn scatter(f0: vec3f, dfg: vec2f) -> Scattering {
  let escaped = 1 - (dfg.x + dfg.y);
  let single = f0 * dfg.x + dfg.y;
  let average = f0 + (1 - f0) * .047619;
  return Scattering(single, single * average / (1 - escaped * average) * escaped);
}

// Sunlight reaching `position`, looking up the station's shadow at `shaded`.
fn sunlight(position: vec3f, shaded: vec3f, pixel: vec2f) -> vec3f {
  return frame.sun_power * train_shadow(position) * avatar_shadow(position) * station_shadow(shaded, pixel);
}

// `clip` is the fragment's position builtin, whose w holds the reciprocal of the
// distance in front of the eye.
fn add_fog(color: vec3f, clip: vec4f) -> vec3f {
  let depth = 1 / clip.w;
  return mix(color, frame.fog_color, 1 - exp(-frame.fog_density * frame.fog_density * depth * depth));
}

// Radiance leaving a surface towards the eye, after fog.
fn shade(s: Surface, clip: vec4f) -> vec3f {
  let sun = sunlight(s.position, s.position + s.normal * .008, clip.xy);
  return leaving(s, reflected(s, sun), clip);
}

// The same for a surface whose reflected light is known.
fn leaving(s: Surface, light: Lit, clip: vec4f) -> vec3f {
  if (s.position.y < frame.mirror_level) {
    discard;
  }
  return add_fog(eclipsed(s, light) + s.emission * electricity(s.position), clip);
}

// Light reflected towards the eye by daylight, in the sunlight `arriving`.
fn reflected(s: Surface, arriving: vec3f) -> Lit {
  return reflected_with(s, arriving, 1);
}

// The same with only `shine` of what the station itself would show in the surface.
fn reflected_with(s: Surface, arriving: vec3f, shine: f32) -> Lit {
  let bend = (frame.view * vec4f(s.geometry_normal, 0)).xyz;
  let curvature = max(abs(dpdx(bend)), abs(dpdy(bend)));
  let roughness = min(max(s.roughness, .045) + max(curvature.x, max(curvature.y, curvature.z)), 1.);
  let diffuse = s.color * (1 - s.metalness);
  let f0 = mix(vec3f(DIELECTRIC), s.color, s.metalness);

  let to_eye = normalize(frame.eye - s.position);
  let nv = saturate(dot(s.normal, to_eye));
  let dfg = textureSampleLevel(dfg_table, clamped, vec2f(roughness, nv), 0).xy;

  let nl = saturate(dot(s.normal, frame.sun));
  let half_way = normalize(frame.sun + to_eye);
  let vh = saturate(dot(to_eye, half_way));
  let grazing = exp2((-5.55473 * vh - 6.98316) * vh);
  let transmitted = 1 - mix(DIELECTRIC, 1., grazing);
  let sun = nl * arriving;
  let lobe = specular_lobe(roughness, nl, nv, saturate(dot(s.normal, half_way)));
  let repeated = 1 + f0 * (1 / (dfg.x + dfg.y) - 1);
  let direct = sun * (diffuse / PI * transmitted + mix(f0, vec3f(1), grazing) * lobe * repeated);

  let dielectric = scatter(vec3f(DIELECTRIC), dfg);
  let metal = scatter(s.color, dfg);
  let gain = select(1., 1.28, frame.is_future != 0);
  let indirect = gain * probe_light(s.position, s.normal) * (diffuse * (1 - dielectric.single - dielectric.multiple)
    + mix(dielectric.multiple, metal.multiple, s.metalness))
    + shine * (1 - .8 * concourse(s.position)) * reflected_light(to_eye, s.normal, roughness) * mix(dielectric.single, metal.single, s.metalness);
  return Lit(direct, indirect);
}
