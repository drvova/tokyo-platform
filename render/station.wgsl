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
  uses_mirrors: u32, // Whether the water reflects those instead of what is on the screen.
  // Around the splats of the exhibit. Both are the same without any.
  splats_low: vec3f,
  splats_high: vec3f,
  // The button of a machine that the player looks at or presses, and how far it is in, along X.
  button: vec3f,
  button_travel: f32,
  button_light: vec3f,
  button_per: vec2f, // One over its size from the middle, along the platform and up.
  // The hinge of the flap that moves, and the sine and one minus the cosine of how far it is open.
  flap: vec3f,
  flap_turn: vec2f,
  // What the haze adds to its color towards the sun, and how fast it thins out with height.
  fog_glow: vec3f,
  fog_fall: f32,
  // What plants make way for: where the player stands, and a point that comes after.
  feet: vec3f,
  wake: vec3f,
  // The plane of the water or the mirror that this scene is reflected in: only what is at least `w`
  // along `xyz` shows. Zero without one.
  cut: vec4f,
}
@group(0) @binding(0) var<uniform> frame: Frame;
@group(0) @binding(1) var<uniform> sun_projection: mat4x4f;
@group(0) @binding(2) var shadow_map: texture_depth_2d;
@group(0) @binding(3) var shadow_sampler: sampler_comparison;
@group(0) @binding(4) var avatar_shadow_map: texture_depth_2d;
// A line of light, as in model/parts.odin. The list ends at one without color.
struct Lamp {
  start: vec3f,
  reach: f32,
  end: vec3f,
  is_day: u32, // Daylight, which still shines in 2126.
  color: vec3f,
}
const MOST_LAMPS = 24;
@group(0) @binding(5) var<uniform> lamps: array<Lamp, MOST_LAMPS>;

// The avatar's materials have too many maps to bind what follows as well.
@group(0) @binding(6) var probes: texture_3d<f32>;
@group(0) @binding(7) var dfg_table: texture_2d<f32>;
@group(0) @binding(8) var clamped: sampler;
@group(0) @binding(9) var reflections: texture_cube<f32>;

// Where the mesh being drawn stands.
struct Placement {
  origin: vec3f,
  is_train: u32,
}
@group(0) @binding(10) var<uniform> placement: Placement;

// What a century has left on the station. See ruin.wgsl and water.wgsl.
@group(0) @binding(11) var repeating: sampler; // For photographs.
@group(0) @binding(12) var erosion: texture_2d<f32>; // Stains, cracks and grain.
@group(0) @binding(13) var rust: texture_2d<f32>;
@group(0) @binding(14) var moss: texture_2d<f32>; // Its alpha is the height of old plaster.
@group(0) @binding(15) var mud: texture_2d<f32>; // With its height in alpha.
@group(0) @binding(16) var asphalt: texture_2d<f32>;
@group(0) @binding(17) var banks: texture_2d<f32>; // How far inside a puddle, in meters.
@group(0) @binding(18) var tiled: sampler; // For generated maps.

// A diffuse color as a whole number that half a float holds exactly, for bounces.wgsl to know
// what it lights. It goes in the alpha of what is drawn, which nothing else reads. One or less
// is for what has none. The noise hides the steps, as each frame has its own.
fn pack_color(color: vec3f, pixel: vec2f) -> f32 {
  let steps = vec3f(15, 15, 7);
  let c = floor(sqrt(saturate(color)) * steps + pixel_noise(pixel + 5.588238 * floor(fract(frame.time) * 60)));
  return dot(min(c, steps), vec3f(128, 8, 1));
}

fn unpack_color(packed: f32) -> vec3f {
  if (packed <= 1) {
    return vec3f();
  }
  let bits = u32(packed + .5);
  let c = vec3f(vec3u(bits >> 7, (bits >> 3) & 15, bits & 7)) / vec3f(15, 15, 7);
  return c * c;
}

// Interleaved gradient noise, which any few neighboring pixels spread evenly.
fn pixel_noise(pixel: vec2f) -> f32 {
  return fract(52.9829189 * fract(dot(pixel, vec2f(.06711056, .00583715))));
}

fn project(position: vec3f) -> vec4f {
  return frame.projection * (frame.view * vec4f(position, 1));
}

// Whether this scene is drawn for the water or a mirror to reflect, which spares some detail.
fn is_reflection() -> bool {
  return any(frame.cut.xyz != vec3f());
}

// Whether `position` is behind what reflects this scene.
fn is_cut(position: vec3f) -> bool {
  return dot(frame.cut.xyz, position) < frame.cut.w;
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
// Matches stairs/ and model/concourse.odin.
fn concourse(position: vec3f) -> f32 {
  const BEHIND_SHOP = 5.7; // The kiosk is cut into the left wall.
  let is_there = position.x < 3.8 && position.x > -BEHIND_SHOP && position.z < -12 && position.z > -38.5
    && position.y < -.7;
  let on_stairs = smoothstep(1.2, 3., -position.y);
  let roofed = max(1 - smoothstep(-21., -19.4, position.z), step(1.1, abs(position.x))) * step(position.y, -1.7);
  return select(0., max(on_stairs, roofed), is_there);
}

// What it gives off. In 2126 only the daylight of a green summer is left.
fn lamp_color(lamp: Lamp) -> vec3f {
  if (frame.is_future == 0) {
    return lamp.color;
  }
  return lamp.color * vec3f(.75, 1.25, 1.55) * f32(lamp.is_day);
}

// Light left at `offset` from a lamp. It falls with the square of the distance, and the
// rest of it fades out at the lamp's reach.
fn falloff(lamp: Lamp, offset: vec3f) -> f32 {
  let d2 = dot(offset, offset);
  let share = d2 / (lamp.reach * lamp.reach);
  let window = saturate(1 - share * share);
  return window * window / max(d2, .02);
}

// From `position` to the nearest point of a lamp.
fn reach_lamp(lamp: Lamp, position: vec3f) -> vec3f {
  let along = lamp.end - lamp.start;
  return lamp.start + along * saturate(dot(position - lamp.start, along) / dot(along, along)) - position;
}

const FOOT = -21.12; // Of the stairs, along Z, as in stairs/stairs.odin.

// The toilets are on either side of the stairs, at -1 and 1. All else is 0.
fn room_of(position: vec3f) -> f32 {
  return select(0., sign(position.x), abs(position.x) > 1.1 && position.z > FOOT);
}

// How much of a lamp's light gets to `position`. Between a toilet and the concourse, only what falls
// in at the doorway does.
fn passage(lamp: Lamp, position: vec3f) -> f32 {
  let start = room_of(lamp.start);
  let end = room_of(position);
  let is_next_door = start * end == 0 && abs(position.x) > 1.1 && (end != 0 || start * position.x > 0);
  let spill = select(0., .7 * (1 - smoothstep(0., 1.6, abs(position.z - FOOT))), is_next_door);
  return select(spill, 1., start == end);
}

// What the lamps of the concourse give a white surface. `wrap` is how far their light
// reaches around it, from zero for hard edges to one for something hanging in the air.
fn lamplight(position: vec3f, normal: vec3f, wrap: f32) -> vec3f {
  let inside = concourse(position);
  if (inside == 0) {
    return vec3f();
  }
  var sum = vec3f();
  for (var i = 0; i < MOST_LAMPS && lamps[i].color.g > 0; i++) {
    let offset = reach_lamp(lamps[i], position);
    let facing = saturate(mix(dot(normalize(offset), normal), 1, wrap));
    sum += lamp_color(lamps[i]) * facing * falloff(lamps[i], offset) * passage(lamps[i], position);
  }
  return sum * inside;
}

// The lamps seen in a surface. Each shines from the point nearest to the mirrored view,
// and rough surfaces draw it out. After Karis.
fn lampshine(s: Surface, to_eye: vec3f, f0: vec3f, roughness: f32) -> vec3f {
  let inside = concourse(s.position);
  if (inside == 0) {
    return vec3f();
  }
  let mirrored = reflect(-to_eye, s.normal);
  let nv = max(dot(s.normal, to_eye), .001);
  let alpha = roughness * roughness;
  var sum = vec3f();
  for (var i = 0; i < MOST_LAMPS && lamps[i].color.g > 0; i++) {
    let start = lamps[i].start - s.position;
    let along = lamps[i].end - lamps[i].start;
    let ahead = dot(mirrored, along);
    let nearest = (dot(mirrored, start) * ahead - dot(start, along)) / max(dot(along, along) - ahead * ahead, .0001);
    let offset = start + along * saturate(nearest);
    let toward = normalize(offset);
    let nl = dot(s.normal, toward);
    if (nl <= 0) {
      continue;
    }
    let spread = alpha / saturate(alpha + length(along) / (3 * length(offset)));
    let half_way = normalize(toward + to_eye);
    let fresnel = f0 + (1 - f0) * pow(1 - saturate(dot(to_eye, half_way)), 5.);
    let lobe = specular_lobe(roughness, nl, nv, saturate(dot(s.normal, half_way)));
    sum += lamp_color(lamps[i]) * fresnel * (PI * nl * lobe * spread * falloff(lamps[i], offset) * passage(lamps[i], s.position));
  }
  return sum * inside;
}

// Light arriving from each side of the cell, weighted by how far the normal
// faces it, fading to a sky gradient outside the station.
fn probe_light(position: vec3f, normal: vec3f) -> vec3f {
  let outdoors = smoothstep(6.4, 8., abs(position.x)) + smoothstep(51., 56., abs(position.z))
    + smoothstep(3.9, 5., position.y) + smoothstep(.3, 1.8, -position.y);
  var sky = mix(vec3f(.125, .098, .082), vec3f(.48, .57, .73), normal.y * .5 + .5);
  // What the lamps of the concourse light in turn lights the rest of it.
  var bounced = mix(vec3f(.2, .19, .17), vec3f(.17, .17, .16), normal.y * .5 + .5);
  if (frame.is_future != 0) {
    // Without lamps, only what falls down the stairs and in at the exits.
    let from_foot = select(max(-19.5 - position.z, 0.), 3 + position.z - FOOT, room_of(position) != 0);
    let from_day = min(from_foot, abs(position.z + 35.8));
    bounced = vec3f(.05, .068, .066) + vec3f(.11, .15, .14) * exp(-from_day * .3);
  }
  sky = mix(sky, bounced, concourse(position));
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

// How far a unit of distance to what blocks the sun widens the edge of its shadow, to each side.
const SUN_RADIUS = .00465;
const WIDEST_SHADE = .12; // Of an edge, in meters to each side.
const SHADE_TAPS = 8;

// Share of the sun left by the static station, by percentage-closer soft shadows: the farther
// away what blocks the sun, the softer its shadow. After Fernando. `lean` is along the normal of
// the surface or, for one that faces the sun as far as shadows go, along the sun. The taps follow
// the plane of the surface, so that low light does not shade it by itself. They are turned
// differently at each pixel so that banding becomes fine noise. Zero looks up a single one.
fn station_shadow(position: vec3f, lean: vec3f, pixel: vec2f) -> f32 {
  let clip = (sun_projection * vec4f(position, 1)).xyz;
  let at = vec2f(clip.x, -clip.y) * .5 + .5;
  if (any(at < vec2f()) || any(at > vec2f(1)) || clip.z > 1) {
    return 1;
  }
  const BIAS = .000013;
  if (dot(lean, lean) == 0) {
    return textureSampleCompareLevel(shadow_map, shadow_sampler, at, clip.z + BIAS);
  }
  // The sun's axes in the world are the rows of its projection, which stretches them.
  let axes = transpose(mat3x3f(sun_projection[0].xyz, sun_projection[1].xyz, sun_projection[2].xyz));
  let stretch = vec3f(length(axes[0]), length(axes[1]), length(axes[2]));
  let leaning = normalize(lean) * axes / stretch;
  let slope = -leaning.xy / max(leaning.z, .1) * stretch.z;
  let to_map = vec2f(stretch.x, -stretch.y) * .5;
  let size = vec2f(textureDimensions(shadow_map));
  let turn = pixel_noise(pixel) * 2 * PI;

  var found = 0.;
  var away = 0.;
  for (var i = 0; i < SHADE_TAPS; i++) {
    let offset = spiral(i, turn) * WIDEST_SHADE;
    let gap = textureLoad(shadow_map, vec2u(saturate(at + offset * to_map) * (size - 1)), 0)
      - clip.z - dot(slope, offset) - BIAS;
    if (gap > 0) {
      found += 1;
      away += gap / stretch.z;
    }
  }
  if (found == 0) {
    return 1;
  }
  if (found == f32(SHADE_TAPS)) {
    return 0;
  }
  let radius = clamp(away / found * SUN_RADIUS, .014, WIDEST_SHADE);
  var lit = 0.;
  for (var i = 0; i < SHADE_TAPS; i++) {
    let offset = spiral(i, turn) * radius;
    lit += textureSampleCompareLevel(shadow_map, shadow_sampler, at + offset * to_map, clip.z + dot(slope, offset) + BIAS);
  }
  return lit / f32(SHADE_TAPS);
}

// The place of a tap in a circle that they fill evenly.
fn spiral(i: i32, turn: f32) -> vec2f {
  let angle = f32(i) * 2.399963229728653 + turn;
  return vec2f(cos(angle), sin(angle)) * sqrt((f32(i) + .5) / f32(SHADE_TAPS));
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

// Specular occlusion: how much of what the cube map has that way is there to be seen at
// `position`, as the probes know it. The cube map was taken from one place in the light. Sharp
// reflections keep what they show.
fn seen_shine(position: vec3f, toward: vec3f, roughness: f32) -> f32 {
  const BRIGHTNESS = vec3f(.2126, .7152, .0722);
  let is_far = abs(position.x) > 7.6 || abs(position.z) > 55.5 || position.y > 4.4 || position.y < -.9;
  let rough = smoothstep(.12, .55, roughness);
  if (is_far || rough == 0) {
    return 1;
  }
  let whole = f32(textureNumLevels(reflections) - 1);
  let there = dot(textureSampleLevel(reflections, clamped, vec3f(-toward.x, toward.yz), whole).rgb, BRIGHTNESS);
  let here = dot(probe_light(position, toward), BRIGHTNESS);
  return mix(1., clamp(here / max(there, .001), .15, 1.), rough);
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

// Smooth noise from 0 to 1, with a value for each whole number.
fn speckle(at: vec2f) -> f32 {
  let cell = floor(at);
  let f = at - cell;
  let ease = f * f * (3 - 2 * f);
  let row = mix(vec2f(scramble(cell), scramble(cell + vec2f(0, 1))),
    vec2f(scramble(cell + vec2f(1, 0)), scramble(cell + vec2f(1, 1))), ease.x);
  return mix(row.x, row.y, ease.y);
}

// What has happened to each place of a repeating surface follows from this. Another number is another station.
const SEED = 2026.;

// Four numbers from 0 to 1 for a `cell`, for the price of one.
fn seeded(cell: vec2f) -> vec4f {
  return fract(scramble(cell + SEED) * vec4f(.9999, 57.31, 911.7, 7919.3));
}

fn scramble(cell: vec2f) -> f32 {
  var h = bitcast<vec2u>(vec2i(cell)) * vec2u(0x9e3779b1, 0x85ebca77);
  h.x = (h.x ^ h.y ^ (h.x >> 15)) * 0xc2b2ae3d;
  return f32((h.x ^ (h.x >> 13)) >> 8) / 16777215.;
}

// Share of the sun that the clouds of 2126 let through as they drift over.
fn cloud_shade(position: vec3f) -> f32 {
  if (frame.is_future == 0) {
    return 1;
  }
  let above = position.xz - frame.sun.xz / frame.sun.y * position.y + frame.time * vec2f(1.7, .8);
  let at = above / 44;
  let cover = speckle(at) * .6 + speckle(at * 2.3 + 17) * .28 + speckle(at * 5.1 + 5) * .12;
  return 1 - .6 * smoothstep(.5, .7, cover);
}

// Sunlight reaching `position`, looking up the station's shadow at `shaded`, off its surface.
fn sunlight(position: vec3f, shaded: vec3f, pixel: vec2f) -> vec3f {
  let lean = shaded - position;
  if (dot(lean, frame.sun) < 0) {
    return vec3f(); // It faces away.
  }
  return frame.sun_power * train_shadow(position) * avatar_shadow(position) * cloud_shade(position)
    * station_shadow(shaded, lean, pixel);
}

// The air between the eye and something.
struct Haze {
  clear: vec3f, // Share of the light that gets through it.
  light: vec3f, // What an endless depth of it looks like that way.
}

// Aerial perspective: haze that thins out with height and lets red through before blue. It
// scatters sunlight forwards, after Henyey and Greenstein.
fn haze(position: vec3f) -> Haze {
  const FORWARDS = .62;
  const BY_COLOR = vec3f(.84, 1, 1.22);
  let path = position - frame.eye;
  let away = length(path);
  let rise = path.y * frame.fog_fall;
  let along = select(1., (1 - exp(-rise)) / rise, abs(rise) > .001) * exp(-max(frame.eye.y, -2.) * frame.fog_fall);
  let depth = frame.fog_density * away;
  let ahead = dot(path, frame.sun) / max(away, .001);
  let phase = pow((1 - FORWARDS) * (1 - FORWARDS) / (1 + FORWARDS * FORWARDS - 2 * FORWARDS * ahead), 1.5);
  return Haze(exp(-depth * depth * along * BY_COLOR), frame.fog_color + frame.fog_glow * phase);
}

fn add_fog(color: vec3f, position: vec3f) -> vec3f {
  let air = haze(position);
  return mix(air.light, color, air.clear);
}

// Radiance leaving a surface towards the eye, after fog.
fn shade(s: Surface, clip: vec4f) -> vec3f {
  let sun = sunlight(s.position, s.position + s.normal * .008, clip.xy);
  return leaving(s, reflected(s, sun));
}

// The light of the pressed button at `position`, which shines a little around it.
fn button_light(position: vec3f) -> vec3f {
  const DEEP = .03;
  let away = position - frame.button;
  let across = away.zy * frame.button_per;
  return frame.button_light * exp(-dot(across, across)) * step(abs(away.x), DEEP);
}

// The same for a surface whose reflected light is known.
fn leaving(s: Surface, light: Lit) -> vec3f {
  if (is_cut(s.position)) {
    discard;
  }
  return add_fog(eclipsed(s, light) + (s.emission + button_light(s.position)) * electricity(s.position), s.position);
}

// What a surface looks like in `color`, with what the light around it can color. The highlight of
// smooth metal at a rounded edge is more than half a float holds, and an infinite pixel would
// spread over the picture through all that is filtered.
fn seen_surface(color: vec3f, s: Surface, clip: vec4f) -> vec4f {
  const BRIGHTEST_HIGHLIGHT = 128.;
  return vec4f(min(color, vec3f(BRIGHTEST_HIGHLIGHT)), pack_color(s.color * (1 - s.metalness), clip.xy));
}

// How much of the sun gets past the relief of the surface that is being shaded.
var<private> relief_light = 1.;

// Light reflected towards the eye by daylight, in the sunlight `arriving`.
fn reflected(s: Surface, arriving: vec3f) -> Lit {
  return reflected_with(s, arriving, 1);
}

// The same with only `shine` of what the station itself would show in the surface.
fn reflected_with(s: Surface, arriving: vec3f, shine: f32) -> Lit {
  let bend = (frame.view * vec4f(s.geometry_normal, 0)).xyz;
  let curvature = max(abs(dpdx(bend)), abs(dpdy(bend)));
  let rounded = min(max(s.roughness, .045) + max(curvature.x, max(curvature.y, curvature.z)), 1.);
  // Bumps finer than a pixel spread its highlight instead of sparkling. After Tokuyoshi and Kaplanyan.
  let across = dpdx(s.normal);
  let along = dpdy(s.normal);
  let spread = min(.5 * (dot(across, across) + dot(along, along)), .18);
  let roughness = sqrt(sqrt(min(pow(rounded, 4.) + spread, 1.)));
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
  let sun = nl * arriving * relief_light;
  let lobe = specular_lobe(roughness, nl, nv, saturate(dot(s.normal, half_way)));
  let repeated = 1 + f0 * (1 / (dfg.x + dfg.y) - 1);
  let direct = sun * (diffuse / PI * transmitted + mix(f0, vec3f(1), grazing) * lobe * repeated);

  let dielectric = scatter(vec3f(DIELECTRIC), dfg);
  let metal = scatter(s.color, dfg);
  // What a bump would mirror from inside the surface is dark.
  let mirrored = reflect(-to_eye, s.normal);
  let above = saturate(1 + 1.3 * dot(mirrored, s.geometry_normal));
  let open = above * above * (1 - .8 * concourse(s.position)) * seen_shine(s.position, mirrored, roughness);
  let gain = select(1., 1.28, frame.is_future != 0);
  let lit = gain * probe_light(s.position, s.normal) + lamplight(s.position, s.normal, 0);
  let indirect = lit * (diffuse * (1 - dielectric.single - dielectric.multiple)
    + mix(dielectric.multiple, metal.multiple, s.metalness))
    + shine * open * reflected_light(to_eye, s.normal, roughness) * mix(dielectric.single, metal.single, s.metalness)
    + lampshine(s, to_eye, f0, roughness);
  return Lit(direct, indirect);
}
