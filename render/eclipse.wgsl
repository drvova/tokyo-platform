// What the eclipse does to surfaces and lamps. It sweeps along the platform from
// where the train met the viewer.

// Seconds after the crossing starts. Match sim/timeline.odin.
const REVEAL = 2.05;
const COLLAPSE = 12.25;

// Light leaving a surface, by where it came from.
struct Lit {
  key: vec3f, // The sun.
  bounce: vec3f, // The station and sky.
}

// A surface's light as the eclipse passes: cold and dim, with a surge as the
// dark arrives and leaves.
fn eclipsed(s: Surface, light: Lit) -> vec3f {
  let t = frame.seconds;
  let full = light.bounce + light.key;
  if (t < 0) {
    return full;
  }
  let delay = clamp((s.position.z - frame.crossing_z) * .021, -.53, .61);
  let night = smoothstep(.46, 1., t - delay) * (1 - smoothstep(COLLAPSE, COLLAPSE + .46, t + delay * .46));
  let corona = frame.disk;
  let surge = exp(abs(t - (REVEAL + .21) - delay * .75) * -9) + exp(abs(t - COLLAPSE - delay * .39) * -7) * .84;

  var shade = light.bounce * vec3f(.036, .119, .211) * (.53 + corona * .62);
  let phase = sin(t * 3.04 + s.position.z * .23);
  shade += light.key * (vec3f(.26, .088, .028) * corona * (1 + phase * .071) + vec3f(.012, .035, .058));
  // Cool pools under the few tubes that keep their power, one pair every 12 m.
  let lamp = vec3f(sign(s.position.x) * 2.97, 3.2, floor((s.position.z - 4) / 12) * 12 + 10);
  let straight = lamp - s.position;
  let offset = vec3f(straight.xy, sign(straight.z) * max(0., abs(straight.z) - 1.28));
  let facing = max(0., dot(normalize(offset + .0001), s.normal));
  shade += vec3f(.057, .238, .385) * facing * s.color * corona / (1 + dot(offset, offset) * .15);

  return mix(full, shade, night) + surge * (light.key * vec3f(1.4, .96, .72) + s.color * vec3f(.63, .45, .26));
}

// Power left for lamps and lit signs. A third of the ceiling tubes burn on.
fn electricity(position: vec3f) -> vec3f {
  let t = frame.seconds;
  if (t < 0) {
    return vec3f(1);
  }
  let delay = clamp((position.z - frame.crossing_z) * .021, -.53, .61);
  let outage = smoothstep(.52, .596, t - delay) * (1 - smoothstep(COLLAPSE + .28, COLLAPSE + .38, t + delay * .78));
  let alive = step(1.5, wrap(floor(position.z * .25), 3));
  let is_tube = step(3.14, position.y) * step(position.y, 3.25);
  let tube = mix(vec3f(.045), vec3f(1.1, 2.77, 3.21), alive * frame.disk);
  return mix(vec3f(1), vec3f(.061, .118, .18), outage) * mix(vec3f(1), tube, outage * is_tube);
}

// Remainder with the sign of `size`, unlike `%`.
fn wrap(x: f32, size: f32) -> f32 {
  return x - size * floor(x / size);
}
