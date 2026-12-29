// Both offline meshes carry a signed part number in the fourth position lane.
struct FlyPose {
  waist: vec3f,
  travel: f32,
  forward: vec2f,
  flow: f32,
  grip: f32,
  tab: vec2f,
  has_shorts: f32,
}

fn fly_spread(x: f32, y: f32, travel: f32) -> f32 {
  return .038 * smoothstep(0., .045, travel + y) * smoothstep(0., .06, travel)
    * (1 - smoothstep(.01, .18, abs(x)));
}

fn fly_position(p: vec3f, pose: FlyPose) -> vec3f {
  let right = vec2f(-pose.forward.y, pose.forward.x);
  let xz = p.x * right + p.z * pose.forward;
  return pose.waist + vec3f(xz.x, p.y, xz.y);
}
