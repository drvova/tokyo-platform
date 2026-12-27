// Light that has bounced once more nearby, at half resolution: what the probes, half a meter
// apart, are too coarse for, and what moves. No triangles are traced. A ray first follows the
// screen, then goes on through the cubes of render/voxels, wider as it gets farther, and ends in
// the probes. What is kept is how much more or less light that is than the probes alone give.

@group(1) @binding(2) var drawn: texture_2d<f32>;
@group(1) @binding(3) var history: texture_2d<f32>;
@group(1) @binding(4) var cubes: texture_3d<f32>;

// Match bounces.odin.
const CUBES_LOW = vec3f(-8, -1, -56);
const CUBES_COUNT = vec3f(64, 24, 448);
const CUBE = .25;
const MOST_GLOW = 8.;

const SCREEN_REACH = .9; // Meters.
const SCREEN_STEPS = 9;
const CUBE_STEPS = 9;
// How far from a surface the cubes it fills no longer reach, filtered as they are. What is nearer
// is left to the screen.
const CLEAR = CUBE * 1.5;
// Of a fragment that the sun hits full on, or shine, or the ray would find too seldom.
const BRIGHTEST = 3.;

struct Cube {
  color: vec4f, // Scaled by how much of the light is stopped, which is in alpha.
  glow: vec3f,
}

fn cube_at(position: vec3f, level: f32) -> Cube {
  let at = (position - CUBES_LOW) / (CUBES_COUNT * CUBE);
  if (any(at <= vec3f()) || any(at >= vec3f(1))) {
    return Cube();
  }
  // Two volumes stand side by side, and must not run into each other.
  let edge = .5 * exp2(ceil(level)) / CUBES_COUNT.x;
  let x = clamp(at.x, edge, 1 - edge) * .5;
  return Cube(textureSampleLevel(cubes, clamped, vec3f(x, at.yz), level),
    textureSampleLevel(cubes, clamped, vec3f(x + .5, at.yz), level).rgb * MOST_GLOW);
}

// How much brighter than baked station.wgsl has the probes. What is traced must be as well, or
// it would lose against them.
fn gain() -> f32 {
  return select(1., 1.28, frame.is_future != 0);
}

// Light that leaves a surface of `color` towards the side that `normal` faces. The train and the
// eclipse shade it as they shade everything.
fn light_on(position: vec3f, normal: vec3f, color: vec3f, pixel: vec2f) -> vec3f {
  let facing = saturate(dot(normal, frame.sun));
  var sun = vec3f();
  if (facing > 0) {
    sun = sunlight(position, position, pixel) * facing / PI * (1 - frame.night);
  }
  return color * gain() * (sun + probe_light(position, normal));
}

// The side of a box that a ray along `direction` comes in through.
fn entered(direction: vec3f) -> vec3f {
  let size = abs(direction);
  if (size.x > size.y && size.x > size.z) {
    return vec3f(-sign(direction.x), 0, 0);
  }
  return select(vec3f(0, 0, -sign(direction.z)), vec3f(0, -sign(direction.y), 0), size.y > size.z);
}

// Follow the screen from `p` in view space. Alpha is whether anything was met.
fn follow_screen(p: vec3f, direction: vec3f, offset: f32) -> vec4f {
  for (var i = 0; i < SCREEN_STEPS; i++) {
    let share = (f32(i) + offset) / f32(SCREEN_STEPS);
    let at = p + direction * (SCREEN_REACH * share * share + .012);
    if (at.z > -.06) {
      break;
    }
    let place = at.xy / (-at.z * post.half_extent) * .5 + .5;
    if (any(place <= vec2f()) || any(place >= vec2f(1))) {
      break;
    }
    let texel = texel_at(place);
    let behind = -at.z - distance_at(texel);
    // Thicker than that would be something in front.
    if (behind > .006 && behind < .05 + .3 * share) {
      return vec4f(min(textureLoad(drawn, vec2u(texel), 0).rgb, vec3f(BRIGHTEST)), 1);
    }
  }
  return vec4f();
}

// Follow the cubes from `start`, in the world.
fn follow_cubes(start: vec3f, direction: vec3f, offset: f32, pixel: vec2f) -> vec3f {
  var met = vec4f();
  var glow = vec3f();
  var middle = 0.;
  var t = CUBE * (.7 + offset * .6);
  for (var i = 0; i < CUBE_STEPS; i++) {
    let width = max(CUBE, t * .42);
    let cube = cube_at(start + direction * t, log2(width / CUBE));
    let open = 1 - met.a;
    met += cube.color * open;
    glow += cube.glow * open;
    middle += cube.color.a * open * t;
    if (met.a > .96) {
      break;
    }
    t += width;
  }
  var light = glow * gain();
  var reach = t;
  if (met.a > .02) {
    let there = start + direction * max(middle / met.a - CUBE, 0);
    light += light_on(there, entered(direction), met.rgb, pixel);
  }
  // The train is no part of the cubes, as it moves.
  if (frame.is_future == 0) {
    let a = (vec3f(-7.42, -.37, frame.train_nose - TRAIN_LENGTH) - start) / direction;
    let b = (vec3f(-4.56, 2.72, frame.train_nose) - start) / direction;
    let enter = max(min(a.x, b.x), max(min(a.y, b.y), min(a.z, b.z)));
    let leave = min(max(a.x, b.x), min(max(a.y, b.y), max(a.z, b.z)));
    if (enter > .05 && leave > enter && enter < reach) {
      let there = start + direction * (enter - .05);
      light += light_on(there, entered(direction), vec3f(.42), pixel) * (1 - met.a);
      return light;
    }
  }
  return light + gain() * probe_light(start + direction * reach, direction) * (1 - met.a);
}

@fragment
fn gather(@builtin(position) at: vec4f) -> @location(0) vec4f {
  let size = ceil(frame.viewport / 2);
  let place = flip(at.xy / size);
  let p = seen(place);
  let away = -p.z;
  let position = (post.camera * vec4f(p, 1)).xyz;
  // Only the station has probes and cubes.
  if (away > 90 || abs(position.x) > 7.6 || abs(position.z) > 55.5 || position.y > 4.8 || position.y < -.95) {
    return vec4f(0, 0, 0, remember(away, 0));
  }
  let pixel = vec2f(at.x, size.y - at.y);
  let normal = facing(place, p);
  let normal_out = normalize((post.camera * vec4f(normal, 0)).xyz);
  let across = normalize(cross(normal_out, select(vec3f(0, 1, 0), vec3f(1, 0, 0), abs(normal_out.y) > .7)));
  let along = cross(normal_out, across);

  // What is known about this place already.
  let before = previous_clip(p);
  let then = before.xy / max(before.w, .0001) * .5 + .5;
  var past = vec3f();
  var age = 0u;
  if (post.is_first == 0 && before.w > .01 && all(then > vec2f()) && all(then < vec2f(1))) {
    let source = flip(then);
    let known = remembered(textureLoad(history, vec2u(source * size), 0).a);
    if (abs(known.x - before.w) < .04 + before.w * .06) {
      past = textureSampleLevel(history, clamped, source, 0).rgb;
      age = min(u32(known.y) + 1, OLDEST);
    }
  }
  let rays = select(2, 6, age < 2);

  // Sequences that fill the square evenly over time as well as over neighbors.
  let first = pixel_noise(pixel);
  let second = pixel_noise(pixel.yx + vec2f(47, 17));
  let tick = floor(post.time * 60) % 64;
  var sum = vec3f();
  for (var i = 0; i < rays; i++) {
    // As many as leave a surface each way.
    let number = tick * 6 + f32(i);
    let one = fract(first + number * .7548777);
    let other = fract(second + number * .5698403);
    let radius = sqrt(one);
    let turn = other * 2 * PI;
    let direction = across * (radius * cos(turn)) + along * (radius * sin(turn)) + normal_out * sqrt(1 - one);
    let toward = (vec4f(direction, 0) * post.camera).xyz;
    let offset = fract(one * 7.13 + other);
    let near = follow_screen(p + normal * (.004 + away * .002), toward, offset);
    if (near.a > 0) {
      sum += near.rgb;
    } else {
      sum += follow_cubes(position + normal_out * CLEAR, direction, offset, at.xy);
    }
  }
  let more = sum / f32(rays) - gain() * probe_light(position, normal_out);
  return vec4f(mix(past, more, 1 / (1 + f32(age) * 2.2)), remember(away, age));
}
