// Return tickets that lift off the platform during the eclipse and fall as it ends.

@group(1) @binding(0) var print: texture_2d<f32>;
@group(1) @binding(1) var clamping: sampler;

const COLUMNS = 10;
const ROWS = 2;

struct Varyings {
  @builtin(position) clip: vec4f,
  @location(0) uv: vec2f,
  @location(1) light: vec3f,
}

fn turned(angle: f32) -> mat2x2f {
  let s = sin(angle);
  let c = cos(angle);
  return mat2x2f(c, s, -s, c);
}

// Turns about the ticket's own axes: across its face, then end over end, then
// about the vertical.
fn tumble(v: vec3f, spin: mat2x2f, roll: mat2x2f, yaw: mat2x2f) -> vec3f {
  let xy = spin * v.xy;
  let yz = roll * vec2f(xy.y, v.z);
  let xz = yaw * vec2f(xy.x, yz.y);
  return vec3f(xz.x, yz.x, xz.y);
}

// `seed` holds the ticket's place on the platform, x and z, and two random numbers.
@vertex
fn vertex(@builtin(vertex_index) i: u32, @builtin(instance_index) ticket: u32, @location(0) seed: vec4f) -> Varyings {
  var corners = array(vec2u(0, 0), vec2u(0, 1), vec2u(1, 0), vec2u(0, 1), vec2u(1, 1), vec2u(1, 0));
  let cell = vec2u(i / 6 % COLUMNS, i / 6 / COLUMNS);
  let uv = vec2f(0, 1) + vec2f(cell + corners[i % 6]) / vec2f(COLUMNS, -ROWS);
  let flat = (uv - .5) * vec2f(1, .5);

  let lag = clamp((seed.y - frame.crossing_z) * .021, -.5, .64);
  let t = frame.seconds - .86 - lag * .48 - seed.w * 2.16;
  let rise = smoothstep(0., 1.83 + seed.z * 1.7, t);
  let fall = max(0., frame.seconds - COLLAPSE + lag * .37 + seed.z * .28);
  let phase = seed.z * 161 + t * (.45 + seed.w * .8);
  let height = rise * (.36 + seed.z * 2.29 + sin(phase) * .175);
  var lift = max(0., height - fall * fall * 2.98);
  let free = rise * (1 - smoothstep(0., .96, fall));
  var center = vec3f(
    seed.x + free * (sin(phase) * .22 + cos(phase * 1.87) * .13),
    lift + .013,
    seed.y + free * (cos(phase) * .54 - t * .275));
  // The first ticket pauses on an updraft in front of where the viewer starts.
  let drift = frame.seconds - 5.12;
  if (ticket == 0) {
    center = vec3f(
      seed.x + sin(drift * 1.08) * .286,
      .014 + max(0., (1.49 + sin(drift * .67) * .45) * smoothstep(0., 1.46, t) - fall * fall * 2.98),
      seed.y - drift * .117 - max(0., drift - .97) * .43);
    lift = center.y - .014;
  }
  let fade = smoothstep(0., .53, t) * (1 - smoothstep(.24, 1.16, fall))
    * smoothstep(.25, .69, distance(frame.eye, center));

  // Paper curls once it is off the deck.
  let loose = smoothstep(0., .15, lift);
  let curve = loose * (sin(phase * 3) * .34 + .21);
  let paper = vec3f(flat, curve * flat.x * flat.x + flat.x * flat.y * loose * .078);
  let normal = vec3f(curve * flat.x * -2, flat.x * loose * -.078, 1);

  var spin = phase * 3 + seed.w * 7;
  var roll = -1.57 + loose * (1.37 + sin(phase * 1.81) * 1.23);
  var yaw = phase + seed.z * 32;
  if (ticket == 0) {
    spin = .26 + drift * .55;
    roll = -1.57 + loose * (1.42 + sin(drift * 3.7) * .29);
    yaw = .15 + drift * .53 + max(0., drift - .85) * 1.47;
  }
  let world = center + tumble(paper, turned(spin), turned(roll), turned(yaw)) * (.103 + seed.w * .088) * fade;
  let facing = dot(normalize(tumble(normal, turned(spin), turned(roll), turned(yaw))), normalize(vec3f(.55, .29, -.8)));
  let light = (vec3f(.145, .287, .364) + vec3f(1.41, .51, .109) * pow(abs(facing), 2.) * frame.disk) * mix(.4, 1., loose);
  return Varyings(project(world), uv, light);
}

@fragment
fn fragment(in: Varyings, @builtin(front_facing) front: bool) -> @location(0) vec4f {
  let ink = textureSample(print, clamping, in.uv).rgb;
  let back = vec3f(.26, .29, .3) * (.59 + ink * .4);
  return vec4f(select(back, ink, front) * in.light, 1);
}
