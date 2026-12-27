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
  var u = post.view_to_sun[3].xyz + step * pixel_noise(vec2f(at.x, size.y - at.y));
  var lit = 0.;
  for (var i = 0; i < STEPS; i++) {
    lit += textureSampleCompareLevel(shadow_map, shadow_sampler, u.xy, u.z);
    u += step;
  }
  let towards_sun = 1 / (.056 + max(0., 1 - dot(direction, post.sun_direction)));
  let air = lit / f32(STEPS) * reach * (.00052 + towards_sun * .0004);
  let tint = select(vec3f(1, .557, .187), vec3f(.94, .98, .89), frame.is_future != 0);
  let halfway = (post.camera * vec4f(direction * reach * .5, 1)).xyz;
  return vec4f(tint * air * cloud_shade(halfway), -p.z);
}
