// The scans of model/scans.odin, two to a layer. Whoever includes this declares `scans`.

const SCAN_SPAN = 1.4; // Meters until it repeats.
const SCAN_TEXEL = 1 / 384.;
const SCAN_FINER = 4.3; // How much smaller the other scan of the layer lies in the first. It never lines up.
// The first of `Sculpt` in model/scans.odin. In 2126 the fifth and sixth take the place of the two before.
const SCAN_SCULPTED = 105u;

// How a picture that repeats differs from place to place: which two parts of it meet there, how much of
// the second shows, and how deep it is.
struct Variation {
  first: vec2f,
  second: vec2f,
  share: f32,
  depth: f32,
}

// `at` is in meters on the body that the surface moves with. `kind` tells materials apart.
fn varied(at: vec3f, kind: f32) -> Variation {
  let v = stationVariation_0(at, kind, SEED);
  return Variation(stationSeeded_0(vec2f(v.x, kind)).xy, stationSeeded_0(vec2f(v.x + 1, kind)).xy, v.y, v.z);
}

fn scan_at(uv: vec2f, varies: Variation, layer: u32, channel: u32, dx: vec2f, dy: vec2f) -> f32 {
  var first = 0.;
  var second = 0.;
  if (varies.share < 1) {
    first = textureSampleGrad(scans, repeating, uv + varies.first, layer, dx, dy)[channel];
  }
  if (varies.share > 0) {
    second = textureSampleGrad(scans, repeating, uv + varies.second, layer, dx, dy)[channel];
  }
  return mix(first, second, varies.share);
}

fn reliefRead_0(uv: vec2f, dx: vec2f, dy: vec2f, selector: vec3f, shifts: vec4f) -> f32 {
  let varies = Variation(shifts.xy, shifts.zw, selector.z, 1);
  return scan_at(uv, varies, u32(selector.x), u32(selector.y), dx, dy);
}

// `kind` is a scan that counts from one, and zero is none. `at` is where the
// surface is on the body that it moves with. From nearby it has depth: the view goes on below
// the surface to what it meets there, and finer detail comes in. `varies` is from `varied`.
fn scanned(s: Surface, at: vec3f, kind: u32, full_strength: f32, varies: Variation) -> Surface {
  let is_sculpted = kind >= SCAN_SCULPTED;
  let scan = kind + select(0u, 2u, frame.is_future != 0 && (kind - SCAN_SCULPTED) / 2 == 1);
  let facing = abs(s.geometry_normal);
  let is_flat = facing.y > .62;
  let right = select(vec3f(1, 0, 0), vec3f(0, 0, 1), facing.x > .7 && !is_flat);
  let up = select(vec3f(0, 1, 0), vec3f(0, 0, 1), is_flat);
  var uv = vec2f(dot(at, right), dot(at, up)) / SCAN_SPAN;
  let dx = dpdx(uv);
  let dy = dpdy(uv);
  if (scan == 0) {
    return s;
  }
  let layer = (scan - 1) / 2;
  let channel = (scan - 1) % 2;
  let strength = full_strength * varies.depth;

  // By the size of a pixel, so that a longer lens and a larger screen see it from farther.
  let pixel = min(length(dx), length(dy)) * SCAN_SPAN;
  let near = select(1 - smoothstep(.0025, .01, pixel), 0., is_reflection());
  // Metal is only scratched.
  let relief = stationRelief_0(f32(scan));
  let depth = stationDepth_0(strength, near, relief, s.metalness);
  let to_eye = normalize(frame.eye - s.position);
  let hit = stationScanDepth_0(uv, dx, dy,
    vec3f(dot(to_eye, right), dot(to_eye, up), dot(to_eye, s.geometry_normal)),
    vec3f(dot(frame.sun, right), dot(frame.sun, up), dot(frame.sun, s.geometry_normal)),
    depth, near, is_sculpted, vec3f(f32(layer), f32(channel), varies.share), vec4f(varies.first, varies.second));
  uv = hit.xy;
  relief_light = hit.z;

  let texel = vec2f(SCAN_TEXEL, 0);
  let here = scan_at(uv, varies, layer, channel, dx, dy);
  let beside = scan_at(uv + texel, varies, layer, channel, dx, dy);
  let over = scan_at(uv + texel.yx, varies, layer, channel, dx, dy);
  var finer = vec3f(.5);
  if (!is_sculpted && near > 0) {
    let fine = uv * SCAN_FINER;
    let fine_dx = dx * SCAN_FINER;
    let fine_dy = dy * SCAN_FINER;
    let fine_here = textureSampleGrad(scans, repeating, fine, layer, fine_dx, fine_dy)[1 - channel];
    let fine_beside = textureSampleGrad(scans, repeating, fine + texel, layer, fine_dx, fine_dy)[1 - channel];
    let fine_over = textureSampleGrad(scans, repeating, fine + texel.yx, layer, fine_dx, fine_dy)[1 - channel];
    finer = vec3f(fine_here, fine_beside, fine_over);
  }
  let relief_sample = stationScan_0(f32(scan), vec3f(here, beside, over), finer, strength, near, s.metalness, s.roughness);
  var out = s;
  out.color *= relief_sample.z;
  out.roughness = relief_sample.w;
  out.normal = normalize(s.normal - right * relief_sample.x - up * relief_sample.y);
  return out;
}
