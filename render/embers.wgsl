// Sparks that rise during the eclipse and streak away as it ends.

struct Varyings {
  @builtin(position) clip: vec4f,
  @location(0) at: vec2f, // From the middle of the spark, half a unit to each side.
  @location(1) brightness: f32,
  @location(2) slant: f32,
}

@vertex
fn vertex(@builtin(vertex_index) i: u32, @builtin(instance_index) ember: u32, @location(0) origin: vec3f) -> Varyings {
  var corners = array(vec2f(-.5, .5), vec2f(-.5, -.5), vec2f(.5, .5), vec2f(-.5, -.5), vec2f(.5, -.5), vec2f(.5, .5));
  let at = corners[i];
  let t = frame.seconds;
  let phase = f32(ember) * 2.413;
  let outside = smoothstep(3.9, 4.6, abs(origin.x));
  let age = t - .78 - origin.y * 3.42;
  let v = clamp(age * .19, 0., 1.);
  let rush = smoothstep(10.93, 12.93, t);
  let risen = v * v * (3 - v * 2) + rush;
  let y = origin.y * (3.6 + outside * 15) * risen;
  let p = vec3f(origin.x, y, origin.z) + risen * vec3f(
    sin(phase + age) * .43 + rush * 2.1,
    cos(phase + age * .81) * .26,
    sin(phase + age * .65) * .53 - t * .232 - rush * 4);
  let d = distance(p, frame.eye);
  let rhythm = .61 + sin(f32(ember) * .98 + t * 1.22) * .39;
  let visible = frame.night * (1 - smoothstep(6., 23., d)) * smoothstep(.21, 1., d) * smoothstep(.02, .49, y);
  let brightness = visible * rhythm * rhythm * (1.14 + origin.y * 5.2);
  let pixels = clamp((origin.y * 37 + 7) / max(d, .2), 3.1, 26.);
  var clip = project(p);
  clip += vec4f(at * pixels * 2 / frame.viewport * clip.w, 0, 0);
  return Varyings(clip, at, brightness, 1 - rush * .79);
}

@fragment
fn fragment(in: Varyings) -> @location(0) vec4f {
  let r = length(in.at);
  let core = 1 - smoothstep(.011, .129, length(in.at * vec2f(1, in.slant)));
  let spark = vec3f(1, .283, .038) * (exp(r * -8) * .24 + core * 2.3);
  return vec4f(spark, in.brightness * (1 - smoothstep(.33, .5, r)));
}
