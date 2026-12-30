// Ambient occlusion at half resolution, with the distance it was found at.

const RAYS = 18;

@fragment
fn fragment(@builtin(position) at: vec4f) -> @location(0) vec4f {
  let size = ceil(frame.viewport / 2);
  let place = flip(at.xy / size);
  let p = seen(place);
  return vec4f(openness(place, p, vec2f(at.x, size.y - at.y)), -p.z, 0, 1);
}

// How much of the surroundings of `p` are open, looking along a spiral of rays
// turned differently at each pixel.
fn openness(place: vec2f, p: vec3f, pixel: vec2f) -> f32 {
  if (-p.z > 40) {
    return 1;
  }
  let normal = facing(place, p);

  let turn = pixel_noise(pixel) * 6.283;
  var direction = vec2f(cos(turn), sin(turn));
  var blocked = 0.;
  for (var i = 0; i < RAYS; i++) {
    let offset = stationRay_0(direction, f32(i), frame.viewport.y, -p.z);
    blocked += stationBlock_0(normal, towards(p, place, offset));
    direction = stationTurn_0(direction);
  }
  let position = (post.camera * vec4f(p, 1)).xyz;
  // Splats are seen with their own shade, and their depth is rough.
  let is_splat = all(position > frame.splats_low) && all(position < frame.splats_high);
  return stationOpen_0(blocked, max(soften(position, .85, .78), f32(is_splat)));
}
