// Ambient occlusion at half resolution, with the distance it was found at.

const RAYS = 18;

@fragment
fn fragment(@builtin(position) at: vec4f) -> @location(0) vec4f {
  let size = ceil(frame.viewport / 2);
  let place = flip(at.xy / size);
  let p = seen(place);
  return vec4f(openness(place, p, vec2f(at.x, size.y - at.y)), -p.z, 0, 1);
}

// From `p` to the surface seen `offset` pixels away.
fn towards(p: vec3f, place: vec2f, offset: vec2f) -> vec3f {
  let d = distance_at(texel_at(place) + vec2f(offset.x, -offset.y));
  return vec3f((place * 2 - 1 + offset * 2 / frame.viewport) * post.half_extent * d, -d) - p;
}

// How much of the surroundings of `p` are open, looking along a spiral of rays
// turned differently at each pixel.
fn openness(place: vec2f, p: vec3f, pixel: vec2f) -> f32 {
  if (-p.z > 40) {
    return 1;
  }
  // Slopes come from the nearer neighbor, so they do not cross an edge.
  let right = towards(p, place, vec2f(1, 0));
  let left = -towards(p, place, vec2f(-1, 0));
  let above = towards(p, place, vec2f(0, 1));
  let below = -towards(p, place, vec2f(0, -1));
  let normal = normalize(cross(
    select(left, right, abs(right.z) < abs(left.z)),
    select(below, above, abs(above.z) < abs(below.z))));

  let turn = pixel_noise(pixel) * 6.283;
  var direction = vec2f(cos(turn), sin(turn));
  let golden = mat2x2f(-.73737, -.67549, .67549, -.73737);
  let reach = min(128., .38 * frame.viewport.y / -p.z) / f32(RAYS * RAYS);
  var blocked = 0.;
  for (var i = 0; i < RAYS; i++) {
    let along = f32(i) + .5;
    let v = towards(p, place, round(direction * (1.5 + reach * along * along)));
    let squared = dot(v, v);
    let height = max(0., dot(normal, v) * inverseSqrt(max(squared, 1e-8)) - .075);
    blocked += height * max(0., 1 - squared * 3);
    direction = golden * direction;
  }
  let position = (post.camera * vec4f(p, 1)).xyz;
  // Splats are seen with their own shade, and their depth is rough.
  let is_splat = all(position > frame.splats_low) && all(position < frame.splats_high);
  return mix(clamp(1 - blocked * .128, .34, 1.), 1, max(soften(position, .85, .78), f32(is_splat)));
}
