// The scans of model/scans.odin, two to a layer. Whoever includes this declares `scans`.

const SCAN_SPAN = 1.4; // Meters until it repeats.
const SCAN_TEXEL = 1 / 384.;

// `scan` counts from one, and zero is none. `at` is where the surface is on the body that it moves with.
fn scanned(s: Surface, at: vec3f, scan: u32, strength: f32) -> Surface {
  let facing = abs(s.geometry_normal);
  let is_flat = facing.y > .62;
  let right = select(vec3f(1, 0, 0), vec3f(0, 0, 1), facing.x > .7 && !is_flat);
  let up = select(vec3f(0, 1, 0), vec3f(0, 0, 1), is_flat);
  let uv = vec2f(dot(at, right), dot(at, up)) / SCAN_SPAN;
  let i = max(scan, 1) - 1;
  let here = textureSample(scans, repeating, uv, i / 2)[i % 2];
  let beside = textureSample(scans, repeating, uv + vec2f(SCAN_TEXEL, 0), i / 2)[i % 2];
  let above = textureSample(scans, repeating, uv + vec2f(0, SCAN_TEXEL), i / 2)[i % 2];
  let detail = select((here - .5) * 2 * strength, 0., scan == 0);
  let slope = select(vec2f(beside, above) - here, vec2f(), scan == 0) * strength * (1 - s.metalness * .6);

  var out = s;
  out.color *= 1 + detail * .75;
  out.roughness = clamp(s.roughness - detail * .3, .06, 1.);
  out.normal = normalize(s.normal - (right * slope.x + up * slope.y) * .9);
  return out;
}
