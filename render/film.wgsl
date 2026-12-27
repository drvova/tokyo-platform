// The camera: motion blur, a wide lens, glare, exposure and grain.

@group(1) @binding(2) var scene: texture_2d<f32>;
@group(1) @binding(3) var occlusion: texture_2d<f32>;
@group(1) @binding(4) var shafts: texture_2d<f32>;
@group(1) @binding(5) var bloom: texture_2d<f32>; // One level for each radius.
@group(1) @binding(6) var exposure: texture_2d<f32>; // One texel, from meter.wgsl.

// How each year is graded.
struct Grade {
  exposure: f32,
  bloom: f32,
  shafts: f32,
  glare: vec3f,
  vignette: f32,
  saturation: f32,
  shadows: vec3f, // Tints, by brightness.
  highlights: vec3f,
  lift: vec3f, // Added to the darkest tones.
  grain: f32,
}
const DAWN = Grade(1.82, .105, 1, vec3f(1), .204, .868, vec3f(1), vec3f(1), vec3f(.0015, .006, .012), .025);
const SUMMER = Grade(1.95, .063, .82, vec3f(.71, 1.26, 2.1), .109, 1.086, vec3f(.78, .996, 1.17),
  vec3f(1.014, 1.005, .978), vec3f(.0075, .018, .025), .016);

fn scene_at(place: vec2f) -> vec3f {
  return textureSampleLevel(scene, clamped, flip(place), 0).rgb;
}

// Contrast-adaptive sharpening of what the antialiasing has softened, after Lottes: by how much
// to brighten the picture at `place`, less where it has much contrast already.
fn crispness(place: vec2f) -> f32 {
  const STRENGTH = .7;
  let texel = 1 / frame.viewport;
  let middle = toned(place);
  let around = vec4f(toned(place + vec2f(texel.x, 0)), toned(place - vec2f(texel.x, 0)),
    toned(place + vec2f(0, texel.y)), toned(place - vec2f(0, texel.y)));
  let low = min(middle, min(min(around.x, around.y), min(around.z, around.w)));
  let high = max(middle, max(max(around.x, around.y), max(around.z, around.w)));
  let room = sqrt(saturate(min(low, 1 - high) / max(high, .001)));
  let sharp = clamp(middle + (middle - dot(around, vec4f(.25))) * room * STRENGTH, low * .94, min(high * 1.05, .99));
  return sharp * (1 - middle) / max(middle * (1 - sharp), .0001);
}

// Brightness below one.
fn toned(place: vec2f) -> f32 {
  let y = max(dot(scene_at(place), vec3f(.2126, .7152, .0722)), .0001);
  return y / (1 + y);
}

// Smears `color` along its path since the last frame, as far as the shutter is open.
fn blurred(place: vec2f, p: vec3f, color: vec3f) -> vec3f {
  let before = previous_clip(p);
  if (before.w < .01) {
    return color;
  }
  var smear = (place - (before.xy / before.w * .5 + .5)) * min(.72, .006 / max(.001, post.elapsed));
  let extent = length(smear * frame.viewport);
  if (extent < 1) {
    return color;
  }
  smear *= min(1., 11 / extent);
  var sum = vec3f();
  var weights = 0.;
  for (var i = -3; i <= 3; i++) {
    let along = place + smear * f32(i) * .16667;
    // Leave out what is in front of the surface or behind it.
    let weight = 1 - smoothstep(.01, .15, abs(distance_at(texel_at(along)) / -p.z - 1));
    sum += scene_at(along) * weight;
    weights += weight;
  }
  return mix(color, sum / max(weights, 1.), smoothstep(1., 3.5, extent) * .76);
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
  let v = (place - sun) * vec2f(frame.viewport.x / frame.viewport.y, 1);
  let l = length(v);
  let star = pow(abs(cos(atan2(v.y, v.x) * 5 + .325)), 68.) * exp(l * -47);
  let ghost = length(place - .5 + (sun - .5) * .64);
  let ring = smoothstep(.048, .072, ghost) * (1 - smoothstep(.072, .085, ghost));
  let halo = vec3f(1, .462, .104) * (exp(l * -4.9) * .128 + exp(l * -24) * .52) + vec3f(1, .77, .47) * star * 3.4;
  return (halo + vec3f(.002, .003, .001) * ring) * visible;
}

// The AgX display transform by Troy Sobotka, as fitted by Benjamin Wrensch: what is bright pales
// towards white like on film, rather than turning yellow or cyan as each channel clips by itself.
fn agx(light: vec3f) -> vec3f {
  const INSET = mat3x3f(.842479062, .0423282423, .0423756549, .0784336, .878468636, .0784336, .0792237451, .0791661275, .879142974);
  const OUTSET = mat3x3f(1.19687901, -.0528968518, -.0529716355, -.0980208811, 1.15190313, -.0980434501, -.0990297441, -.0989611768, 1.15107367);
  const DARKEST = -12.47393; // In stops.
  const BRIGHTEST = 4.026069;
  let x = saturate((log2(max(INSET * light, vec3f(1e-10))) - DARKEST) / (BRIGHTEST - DARKEST));
  let x2 = x * x;
  let x4 = x2 * x2;
  let curve = 15.5 * x4 * x2 - 40.14 * x4 * x + 31.96 * x4 - 6.868 * x2 * x + .4298 * x2 + .1191 * x - .00232;
  // More contrast and color, as a print has.
  let print = pow(saturate(curve), vec3f(1.36));
  let luma = dot(print, vec3f(.2126, .7152, .0722));
  return pow(saturate(OUTSET * max(mix(vec3f(luma), print, 1.3), vec3f())), vec3f(2.2));
}

struct Developed {
  color: vec3f,
  place: vec2f, // Where the lens took it from.
  grain: f32,
}

fn develop(at: vec2f, metered: f32) -> Developed {
  var grade = DAWN;
  if (frame.is_future != 0) {
    grade = SUMMER;
  }
  let lens = flip(at / frame.viewport) * 2 - 1;
  let edge = dot(lens, lens);
  let warped = lens * (.935 + edge * .032);
  var place = warped * .5 + .5;
  var fringe = warped * edge * (.00037 + post.walking * .00014);

  // A shock wave leaves the sun as the disk appears and as it collapses.
  var flash = 0.;
  if (frame.seconds > 0) {
    let since_reveal = frame.seconds - REVEAL;
    let age = select(since_reveal, frame.seconds - COLLAPSE, since_reveal > 6);
    let source = select(vec2f(.5), clamp(post.sun_place.xy, vec2f(-.3), vec2f(1.3)), post.sun_place.z > .04);
    let radial = place - source;
    let r = length(radial * vec2f(frame.viewport.x / frame.viewport.y, 1));
    flash = smoothstep(-.16, .012, age) * exp(max(0., age) * -6.8);
    let shell = exp(-abs((r - age * 2.76) * 11)) * smoothstep(-.04, .06, age) * (1 - smoothstep(.27, .82, age));
    place += radial * shell * .024 + lens * flash * .011 - lens * frame.disk * .008;
    fringe += radial * shell * .008 + lens * flash * .003;
  }

  var color = vec3f(scene_at(place + fringe).r, scene_at(place).g, scene_at(place - fringe).b);
  color *= crispness(place);
  let p = seen(place);
  if (post.is_moving != 0) {
    color = blurred(place, p, color);
  }
  // The water has already done this in 2126.
  if (frame.is_future == 0) {
    color = occluded(occlusion, place, -p.z, color);
  }

  // Nothing glows inside the black disk.
  var hole = 0.;
  if (frame.night > 0) {
    let ray = normalize((post.camera * vec4f(p, 0)).xyz);
    let center = normalize(frame.sun + vec3f(.041, .061, .03) * frame.disk);
    hole = frame.night * (1 - smoothstep(.099, .143, length(ray - center) / max(.001, frame.disk)));
  }
  var glow = vec3f();
  var strengths = array(.25, .23, .22, .3, .35);
  for (var i = 0; i < 5; i++) {
    glow += textureSampleLevel(bloom, clamped, flip(place), f32(i)).rgb * strengths[i];
  }
  let air = enlarge(shafts, 3, place, -p.z, .5, .004, 120);
  color += (1 - hole * .94)
    * (glow * (grade.bloom + frame.night * .046) + air * mix(vec3f(grade.shafts), vec3f(.42, .17, .074) * frame.disk, frame.night));
  color += (1 - frame.night) * glare(place) * grade.glare + vec3f(.19, .154, .102) * flash;
  color *= (1 - grade.vignette * edge) * metered;

  var tone = agx(color * grade.exposure);
  let luma = dot(tone, vec3f(.23, .69, .08));
  tone = mix(vec3f(luma), tone, grade.saturation) * mix(grade.shadows, grade.highlights, smoothstep(.03, .55, luma));
  tone += grade.lift * (1 - smoothstep(0., .32, luma));
  let grain = pixel_noise(vec2f(at.x, frame.viewport.y - at.y) + fract(post.time * 13) * 243) - .5;
  return Developed(max(tone, vec3f()), place, grain * (grade.grain - luma * .012));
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
