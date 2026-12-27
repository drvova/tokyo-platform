// How plants bend, from their resting `position` in world space.

// Leaves in the breeze. `v` runs from the root to the tip, over a sheet of two rows.
fn flutter(position: vec3f, v: f32, time: f32) -> vec3f {
  let stem = fract(v * 2);
  let wave = sin(position.x * 2.48 + position.z * 1.76 + time * 2.3);
  let ripple = sin(position.z * 4.61 - time * 4.1);
  return position + stem * vec3f(
    wave * .014 + ripple * .008,
    wave * .006,
    .012 * cos(position.x + position.z + time * 2));
}

// How far a plant bends away from who stands in it at `feet`, and down. `v` is as in `flutter`.
fn make_way(position: vec3f, v: f32, feet: vec3f) -> vec3f {
  const WIDTH = .52;
  const HEIGHT = 1.1; // Up to the hips.
  let away = position - feet;
  let apart = length(away.xz);
  if (apart > WIDTH || away.y < -.1 || away.y > HEIGHT) {
    return vec3f();
  }
  let near = 1 - apart / WIDTH;
  let push = fract(v * 2) * near * (2 - near) * (1 - smoothstep(.6, HEIGHT, away.y));
  let aside = away.xz / max(apart, .02) * .26 * push;
  return vec3f(aside.x, -max(away.y, 0.) * .55 * push, aside.y);
}

// Pondweed in the current, bending along the track with its root held.
fn stream(position: vec3f, v: f32, time: f32) -> vec3f {
  let phase = position.z * 2.1 + time * 1.66 + position.x * .71;
  return position + v * v * vec3f(.032 * sin(phase), 0, .046 * cos(phase * .75));
}

// The crown of a tree, which leans as a whole while the tips of its sprays shake.
fn rustle(position: vec3f, v: f32, time: f32) -> vec3f {
  let gust = sin(position.x * .19 + position.z * .13 + time * .9);
  let shake = sin(position.x * 2.1 + position.y * 1.7 + time * 3.1) + sin(position.z * 2.9 - time * 4.3);
  return position + vec3f(gust * .08 + v * shake * .03, v * shake * .018, gust * .05);
}
