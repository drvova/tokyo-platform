// Sunlight scattered by the air at quarter resolution, with the distance to the
// surface behind it.

const STEPS = 32;

@fragment
fn fragment(@builtin(position) at: vec4f) -> @location(0) vec4f {
  let size = ceil(frame.viewport / 4);
  let p = seen(flip(at.xy / size));
  let away = length(p);
  let direction = p / max(away, .0001);
  let reach = min(39., away);
  let step = (post.view_to_sun * vec4f(direction * reach / f32(STEPS), 0)).xyz;
  let air = stationShafts_0(post.view_to_sun[3].xyz, step, vec2f(at.x, size.y - at.y),
    reach, dot(direction, post.sun_direction), frame.is_future != 0);
  let halfway = (post.camera * vec4f(direction * reach * .5, 1)).xyz;
  return vec4f(air * cloud_shade(halfway), -p.z);
}
