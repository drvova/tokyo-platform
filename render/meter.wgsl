// Auto-exposure: what the eye makes of how bright the picture is, blended bit by bit into the
// single texel that film.wgsl reads.

@group(1) @binding(2) var scene: texture_2d<f32>;

const ACROSS = 16;
const UP = 10;
// Log-average brightness of the platform in each year, for which the grades of film.wgsl are made.
const USUAL = vec2f(-2.7, -3.5);
// The eye gives way only so far, so that the dark stays dark.
const STRENGTH = .35;
const PER_SECOND = 1.5;

@fragment
fn fragment() -> @location(0) vec4f {
  var sum = 0.;
  var weights = 0.;
  for (var i = 0; i < ACROSS * UP; i++) {
    let at = (vec2f(f32(i % ACROSS), f32(i / ACROSS)) + .5) / vec2f(ACROSS, UP);
    let aside = (at - .5) * 2;
    let weight = exp(-dot(aside, aside));
    let light = dot(textureSampleLevel(scene, clamped, at, 0).rgb, vec3f(.2126, .7152, .0722));
    sum += log2(clamp(light, .002, 8.)) * weight;
    weights += weight;
  }
  let gap = USUAL[frame.is_future] - sum / weights;
  // The eclipse is meant to be dark.
  let exposure = exp2(clamp(gap * STRENGTH, -.5, .7) * (1 - frame.night));
  return vec4f(vec3f(exposure), 1 - exp(-PER_SECOND * clamp(post.elapsed, 0., .5)));
}
