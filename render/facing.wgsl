// Surfaces as the depth buffer has them, for passes at half resolution.

// From `p` to the surface seen `offset` pixels away.
fn towards(p: vec3f, place: vec2f, offset: vec2f) -> vec3f {
  let d = distance_at(texel_at(place) + vec2f(offset.x, -offset.y));
  return vec3f((place * 2 - 1 + offset * 2 / frame.viewport) * post.half_extent * d, -d) - p;
}

const OLDEST = 7u;

// Which way the surface at `p` faces, in view space.
fn facing(place: vec2f, p: vec3f) -> vec3f {
  // Slopes come from the nearer neighbor, so they do not cross an edge.
  let right = towards(p, place, vec2f(1, 0));
  let left = -towards(p, place, vec2f(-1, 0));
  let above = towards(p, place, vec2f(0, 1));
  let below = -towards(p, place, vec2f(0, -1));
  return stationFacing_0(left, right, above, below);
}
