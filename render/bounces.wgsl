// Light that has bounced once more nearby, at half resolution: what the probes, half a meter
// apart, are too coarse for, and what moves. No triangles are traced. A ray first follows the
// screen, then goes on through the cubes of render/voxels, wider as it gets farther, and ends in
// the probes. What is kept is how much more or less light that is than the probes alone give.

@group(1) @binding(2) var drawn: texture_2d<f32>;
@group(1) @binding(3) var history: texture_2d<f32>;
@group(1) @binding(4) var cubes: texture_3d<f32>;

fn bounceDepth_0(uv: vec2f) -> f32 {
  return distance_at(texel_at(uv));
}

fn bounceRead_0(uv: vec2f) -> vec3f {
  let at = clamp(texel_at(uv), vec2f(), frame.viewport - 1);
  return textureLoad(drawn, vec2u(at), 0).rgb;
}

fn cubeRead_0(uv: vec3f, level: f32) -> vec4f {
  return textureSampleLevel(cubes, clamped, uv, level);
}

fn bounceSky_0(p: vec3f, n: vec3f) -> vec3f {
  return probe_light(p, n);
}

fn bounceLight_0(p: vec3f, n: vec3f) -> vec3f {
  let facing = saturate(dot(n, frame.sun));
  var sun = vec3f();
  if (facing > 0) {
    // A zero offset selects a single shadow comparison, independent of the pixel seed.
    sun = sunlight(p, p, vec2f()) * facing / PI * (1 - frame.night);
  }
  return sun + probe_light(p, n);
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
    return vec4f(0, 0, 0, stationRemember_0(away, 0));
  }
  let pixel = vec2f(at.x, size.y - at.y);
  let normal = facing(place, p);
  let normal_out = normalize((post.camera * vec4f(normal, 0)).xyz);
  // What is known about this place already.
  let before = previous_clip(p);
  let then = before.xy / max(before.w, .0001) * .5 + .5;
  var past = vec3f();
  var age = 0u;
  if (post.is_first == 0 && before.w > .01 && all(then > vec2f()) && all(then < vec2f(1))) {
    let source = flip(then);
    let known = stationRecall_0(textureLoad(history, vec2u(source * size), 0).a);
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
  let gain = select(1., 1.28, frame.is_future != 0);
  let start = position + normal_out * .375;
  var sum = vec3f();
  for (var i = 0; i < rays; i++) {
    // As many as leave a surface each way.
    let number = tick * 6 + f32(i);
    let one = fract(first + number * .7548777);
    let other = fract(second + number * .5698403);
    let direction = stationBounceRay_0(normal_out, vec2f(first, second), number);
    let toward = (vec4f(direction, 0) * post.camera).xyz;
    let offset = fract(one * 7.13 + other);
    var interval = vec2f();
    if (frame.is_future == 0) {
      interval = stationTrainRange_0(start, direction, frame.train_nose);
    }
    sum += stationFollow_0(p + normal * (.004 + away * .002), toward, start, direction,
      stationEntered_0(direction), offset, 1 / post.half_extent, interval, gain);
  }
  let more = sum / f32(rays) - gain * probe_light(position, normal_out);
  return vec4f(mix(past, more, 1 / (1 + f32(age) * 2.2)), stationRemember_0(away, f32(age)));
}
