// Sparks that rise during the eclipse and streak away as it ends. Where one is depends
// only on the time, so its trail is where it has just been.

struct Varyings {
  @builtin(position) clip: vec4f,
  @location(0) at: vec2f, // From the middle of the spark, half a unit to each side.
  @location(1) brightness: f32,
  @location(2) slant: f32,
}

// Share of the final gust that has arrived.
fn gust(t: f32) -> f32 {
  return smoothstep(10.93, 12.93, t);
}

fn whereabouts(ember: u32, origin: vec3f, t: f32) -> vec3f {
  let phase = f32(ember) * 2.413;
  let outside = smoothstep(3.9, 4.6, abs(origin.x));
  let age = t - .78 - origin.y * 3.42;
  let v = clamp(age * .19, 0., 1.);
  let rush = gust(t);
  let risen = v * v * (3 - v * 2) + rush;
  let y = origin.y * (3.6 + outside * 15) * risen;
  return vec3f(origin.x, y, origin.z) + risen * vec3f(
    sin(phase + age) * .43 + rush * 2.1,
    cos(phase + age * .81) * .26,
    sin(phase + age * .65) * .53 - t * .232 - rush * 4);
}

// How bright an ember is at `p`.
fn heat(ember: u32, origin: vec3f, p: vec3f) -> f32 {
  let d = distance(p, frame.eye);
  let rhythm = .61 + sin(f32(ember) * .98 + frame.seconds * 1.22) * .39;
  let visible = frame.night * (1 - smoothstep(6., 23., d)) * smoothstep(.21, 1., d) * smoothstep(.02, .49, p.y);
  return visible * rhythm * rhythm * (1.14 + origin.y * 5.2);
}

@vertex
fn vertex(@builtin(vertex_index) i: u32, @builtin(instance_index) ember: u32, @location(0) origin: vec3f) -> Varyings {
  var corners = array(vec2f(-.5, .5), vec2f(-.5, -.5), vec2f(.5, .5), vec2f(-.5, -.5), vec2f(.5, -.5), vec2f(.5, .5));
  let at = corners[i];
  let p = whereabouts(ember, origin, frame.seconds);
  let d = distance(p, frame.eye);
  let pixels = clamp((origin.y * 37 + 7) / max(d, .2), 3.1, 26.);
  var clip = project(p);
  clip += vec4f(at * pixels * 2 / frame.viewport * clip.w, 0, 0);
  return Varyings(clip, at, heat(ember, origin, p), 1 - gust(frame.seconds) * .79);
}

@fragment
fn fragment(in: Varyings) -> @location(0) vec4f {
  let r = length(in.at);
  let core = 1 - smoothstep(.011, .129, length(in.at * vec2f(1, in.slant)));
  let spark = vec3f(1, .283, .038) * (exp(r * -8) * .24 + core * 2.3);
  return vec4f(spark, in.brightness * (1 - smoothstep(.33, .5, r)));
}

struct Ribbon {
  @builtin(position) clip: vec4f,
  @location(0) across: f32, // From one edge at -1 to the other at 1.
  @location(1) brightness: f32,
}

const LINKS = 12; // As in debris.odin.
const LINGER = .55; // Seconds that a trail lasts.

// Two triangles for each link of a ribbon that faces the eye.
@vertex
fn trail(@builtin(vertex_index) i: u32, @builtin(instance_index) ember: u32, @location(0) origin: vec3f) -> Ribbon {
  var corners = array(vec2f(0, 1), vec2f(0, -1), vec2f(1, 1), vec2f(0, -1), vec2f(1, -1), vec2f(1, 1));
  let corner = corners[i % 6];
  let behind = (f32(i / 6) + corner.x) / LINKS; // From the ember at zero to the end.
  let t = frame.seconds - behind * LINGER;
  let head = whereabouts(ember, origin, frame.seconds);
  var here = project(whereabouts(ember, origin, t));
  let before = project(whereabouts(ember, origin, t - LINGER / LINKS));
  let end = project(whereabouts(ember, origin, frame.seconds - LINGER * (1 + 1. / LINKS)));
  // One that comes from behind the eye has no place on the screen.
  if (min(project(head).w, min(end.w, min(here.w, before.w))) < .15) {
    return Ribbon(vec4f(0, 0, 2, 1), 0, 0);
  }
  let way = (here.xy / here.w - before.xy / before.w) * frame.viewport;
  let side = vec2f(-way.y, way.x) / max(length(way), .0001);
  let pixels = clamp((origin.y * 13 + 5) / here.w, 1.4, 9.) * (1 - behind * .85);
  here += vec4f(side * corner.y * pixels / frame.viewport * here.w, 0, 0);
  let left = 1 - behind;
  return Ribbon(here, corner.y, heat(ember, origin, head) * left * left);
}

@fragment
fn trail_surface(in: Ribbon) -> @location(0) vec4f {
  let core = 1 - in.across * in.across;
  return vec4f(mix(vec3f(.9, .13, .015), vec3f(1, .36, .07), core), core * in.brightness * .95);
}
