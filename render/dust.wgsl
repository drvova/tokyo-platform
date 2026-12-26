// Specks adrift between the eye and the sun. Only what the station leaves in the light
// shows them. In the concourse, the lamps do.

struct Varyings {
  @builtin(position) clip: vec4f,
  @location(0) at: vec2f, // From the middle of the speck, half a unit to each side.
  @location(1) brightness: f32,
  @location(2) shadow: vec3f, // Texture coordinates in the shadow map, then depth.
  @location(3) lamplight: f32,
}

@vertex
fn vertex(@builtin(vertex_index) i: u32, @builtin(instance_index) speck: u32, @location(0) origin: vec3f) -> Varyings {
  var corners = array(vec2f(-.5, .5), vec2f(-.5, -.5), vec2f(.5, .5), vec2f(-.5, -.5), vec2f(.5, -.5), vec2f(.5, .5));
  let at = corners[i];
  let t = frame.dust_time * .45 + f32(speck) * 2.684;
  let p = origin + vec3f(cos(t) * .22, sin(t * 1.5) * .092, sin(t * .57) * .46);
  let away = p - frame.eye;
  let d = length(away);
  // Brightest when looking into the sun.
  let scattered = .031 + pow(max(0., dot(away / d, frame.sun)), 9.) * .65;
  let visible = (1 - smoothstep(3., 10., d)) * smoothstep(.15, 1.15, d);
  let twinkle = .7 + sin(t * 5) * .3;
  let pixels = clamp(3.6 / max(.15, d), 1.3, 6.);
  var clip = project(p);
  clip += vec4f(at * pixels * 2 / frame.viewport * clip.w, 0, 0);
  let sun = (sun_projection * vec4f(p, 1)).xyz;
  return Varyings(clip, at, scattered * visible * twinkle, vec3f(vec2f(sun.x, -sun.y) * .5 + .5, sun.z),
    lamplight(p, vec3f(), 1).g * .11 * visible * twinkle);
}

@fragment
fn fragment(in: Varyings) -> @location(0) vec4f {
  let glow = 1 - smoothstep(0., .5, length(in.at));
  let lit = textureSampleCompareLevel(shadow_map, shadow_sampler, in.shadow.xy, in.shadow.z);
  return vec4f(vec3f(1, .821, .59) * in.brightness * lit + vec3f(.94, 1, .95) * in.lamplight, glow);
}
