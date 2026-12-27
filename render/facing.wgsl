// Surfaces as the depth buffer has them, for passes at half resolution.

// From `p` to the surface seen `offset` pixels away.
fn towards(p: vec3f, place: vec2f, offset: vec2f) -> vec3f {
  let d = distance_at(texel_at(place) + vec2f(offset.x, -offset.y));
  return vec3f((place * 2 - 1 + offset * 2 / frame.viewport) * post.half_extent * d, -d) - p;
}

// How far away a surface is and for how many frames, up to `OLDEST`, its light has been gathered,
// in a whole number that half a float holds exactly.
const OLDEST = 7u;

fn remember(away: f32, age: u32) -> f32 {
  return floor(log2(1 + min(away, 90.) * 8) * 24) * 8 + f32(age);
}

fn remembered(packed: f32) -> vec2f {
  let step = floor(packed / 8);
  return vec2f((exp2((step + .5) / 24) - 1) / 8, packed - step * 8);
}

// Which way the surface at `p` faces, in view space.
fn facing(place: vec2f, p: vec3f) -> vec3f {
  // Slopes come from the nearer neighbor, so they do not cross an edge.
  let right = towards(p, place, vec2f(1, 0));
  let left = -towards(p, place, vec2f(-1, 0));
  let above = towards(p, place, vec2f(0, 1));
  let below = -towards(p, place, vec2f(0, -1));
  return normalize(cross(
    select(left, right, abs(right.z) < abs(left.z)),
    select(below, above, abs(above.z) < abs(below.z))));
}
