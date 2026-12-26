// A glowing front turns 2026 into 2126. It reaches the skyline first and then runs
// down the platform towards the viewer.

@group(1) @binding(2) var before: texture_2d<f32>; // Distance in alpha.
@group(1) @binding(3) var after: texture_2d<f32>;

@fragment
fn fragment(@builtin(position) at: vec4f) -> @location(0) vec4f {
  let place = flip(at.xy / frame.viewport);
  let a = textureSampleLevel(before, clamped, at.xy / frame.viewport, 0);
  let b = textureSampleLevel(after, clamped, at.xy / frame.viewport, 0);
  let u = (place - .5) * vec2f(1.78, 1);
  let time = post.time;
  let clouds = textureSample(erosion, tiled, u * .59 + vec2f(time * .04, time * .012)).r;
  let grain = textureSample(erosion, tiled, u * 2.8 - vec2f(time * .02, time * .1)).r;

  // Nearer surfaces are farther from where the front starts.
  let nearness = exp(max(0., min(a.a, b.a)) * -.117);
  let start = nearness * .72 + length(u) * .18 + (clouds - .5) * .22 + (grain - .5) * .085 + .045;
  let passed = mix(-.28, 1.31, post.age) - start;
  let share = smoothstep(-.145, .145, passed);
  let glow = exp(abs(passed) * -16);
  let rim = exp(abs(passed) * -66);

  let shift = (.5 - place) * (glow * .041 + rim * .018) * (clouds + .8);
  var color = mix(
    textureSampleLevel(before, clamped, flip(place + shift), 0).rgb,
    textureSampleLevel(after, clamped, flip(place - shift), 0).rgb,
    share);
  color.r = mix(color.r, a.r, glow * .43 * (1 - share));
  color.b = mix(color.b, b.b, glow * .43 * share);
  color += vec3f(1, .68, .27) * (glow * .41 + rim * .51) * (.22 + grain * .8);
  color += vec3f(.055, .081, .093) * sin(post.age * PI) * (clouds + .65);
  return vec4f(encode(max(color, vec3f())), 1);
}
