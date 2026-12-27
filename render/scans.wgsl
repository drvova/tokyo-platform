// The scans of model/scans.odin, two to a layer. Whoever includes this declares `scans`.

const SCAN_SPAN = 1.4; // Meters until it repeats.
const SCAN_TEXEL = 1 / 384.;
const SCAN_FINER = 4.3; // How much smaller the other scan of the layer lies in the first. It never lines up.
const SCAN_STEPS = 10;
const SCAN_SCULPTED_DEPTH = .012; // Meters from black to white, by scripts/relief.js.
// The last scan of Metal and of Enamel, by scan_counts in model/scans.odin.
const SCAN_LAST_METAL = 41u;
const SCAN_LAST_ENAMEL = 63u;
// The first of `Sculpt` in model/scans.odin. In 2126 the fifth and sixth take the place of the two before.
const SCAN_SCULPTED = 105u;

// How far brightness stands for height. Scratches and dust are marks on a smooth surface.
fn scan_relief(scan: u32) -> f32 {
  return select(select(1., .35, scan <= SCAN_LAST_ENAMEL), .06, scan <= SCAN_LAST_METAL);
}

// How much of the sun is hidden from a sculpt at `uv` with this `height`. `rise` is how far the
// sun's ray goes along the surface while it climbs from the lowest to the highest.
fn sunk(uv: vec2f, height: f32, rise: vec2f, layer: u32, channel: u32, dx: vec2f, dy: vec2f) -> f32 {
  const STEPS = 6;
  var most = 0.;
  for (var k = 1; k <= STEPS; k++) {
    let climb = (1 - height) * (f32(k) - .5) / f32(STEPS);
    let there = textureSampleGrad(scans, repeating, uv + rise * climb, layer, dx, dy)[channel];
    most = max(most, there - height - climb);
  }
  return smoothstep(.02, .12, most);
}

// `kind` is a scan that counts from one, and zero is none. `at` is where the
// surface is on the body that it moves with. From nearby it has depth: the view goes on below
// the surface to what it meets there, and finer detail comes in.
fn scanned(s: Surface, at: vec3f, kind: u32, strength: f32) -> Surface {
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

  // By the size of a pixel, so that a longer lens and a larger screen see it from farther.
  let pixel = min(length(dx), length(dy)) * SCAN_SPAN;
  let near = select(1 - smoothstep(.0025, .01, pixel), 0., is_reflection());
  // Metal is only scratched.
  let relief = scan_relief(scan);
  let depth = .011 * strength * near * relief * (1 - .85 * saturate(s.metalness * 1.6));
  let to_eye = normalize(frame.eye - s.position);
  // Where the surface is seen from the side, it would smear.
  let rise = max(dot(to_eye, s.geometry_normal), .3);
  if (depth > .0004) {
    let whole = -vec2f(dot(to_eye, right), dot(to_eye, up)) / rise * depth / SCAN_SPAN;
    let start = uv;
    var share = 0.;
    var above = 1 - textureSampleGrad(scans, repeating, start, layer, dx, dy)[channel];
    for (var k = 1; k <= SCAN_STEPS; k++) {
      let next = f32(k) / f32(SCAN_STEPS);
      let below = 1 - textureSampleGrad(scans, repeating, start + whole * next, layer, dx, dy)[channel] - next;
      if (below <= 0) {
        share = next - 1 / f32(SCAN_STEPS) * below / min(below - above, -.0001);
        break;
      }
      above = below;
    }
    uv = start + whole * share;
    if (is_sculpted) {
      let to_sun = vec2f(dot(frame.sun, right), dot(frame.sun, up));
      relief_light = 1 - near * sunk(uv, 1 - share, to_sun / max(dot(frame.sun, s.geometry_normal), .1) * depth / SCAN_SPAN, layer, channel, dx, dy);
    }
  }

  let texel = vec2f(SCAN_TEXEL, 0);
  let here = textureSampleGrad(scans, repeating, uv, layer, dx, dy)[channel];
  let beside = textureSampleGrad(scans, repeating, uv + texel, layer, dx, dy)[channel];
  let over = textureSampleGrad(scans, repeating, uv + texel.yx, layer, dx, dy)[channel];
  var detail = here - .5;
  var slope = (vec2f(beside, over) - here) * (.4 + near * relief * 1.6);
  if (is_sculpted) {
    slope = (vec2f(beside, over) - here) * SCAN_SCULPTED_DEPTH / (SCAN_SPAN * SCAN_TEXEL);
  } else if (near > 0) {
    let fine = uv * SCAN_FINER;
    let fine_dx = dx * SCAN_FINER;
    let fine_dy = dy * SCAN_FINER;
    let fine_here = textureSampleGrad(scans, repeating, fine, layer, fine_dx, fine_dy)[1 - channel];
    let fine_beside = textureSampleGrad(scans, repeating, fine + texel, layer, fine_dx, fine_dy)[1 - channel];
    let fine_over = textureSampleGrad(scans, repeating, fine + texel.yx, layer, fine_dx, fine_dy)[1 - channel];
    detail += (fine_here - .5) * .45 * near * relief;
    slope += (vec2f(fine_beside, fine_over) - fine_here) * .7 * near * relief;
  }
  slope *= strength * (1 - s.metalness * .6);
  // Little light gets into what lies deep.
  let hollow = 1 - near * relief * strength * .5 * smoothstep(.02, .3, -detail) * (1 - s.metalness * .7);

  // Scratches and dust show in how a surface shines, and hardly in its color.
  let is_scratched = scan <= SCAN_LAST_METAL;
  let color = select(select(1.7, .3, is_scratched), .25, is_sculpted);
  var out = s;
  out.color *= max(1 + detail * strength * color, .1) * hollow;
  out.roughness = clamp(s.roughness - detail * strength * select(.6, .9, is_scratched), .06, 1.);
  out.normal = normalize(s.normal - (right * slope.x + up * slope.y) * .95);
  return out;
}
