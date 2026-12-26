// What the full-screen passes share. A place on the screen runs from 0 to 1,
// rightwards and upwards. A pixel's distance is measured along the view's axis.

struct Post {
  camera: mat4x4f, // From view to world space.
  previous: mat4x4f, // From world to the clip space of the last frame.
  view_to_sun: mat4x4f, // Into the shadow map's texture coordinates and depth.
  sun_direction: vec3f, // In view space.
  time: f32, // Seconds.
  sun_place: vec3f, // On the screen, then in front of the eye if positive.
  elapsed: f32, // Seconds since the last frame.
  half_extent: vec2f, // Of the view, one meter ahead.
  depth_to_nearness: vec2f, // Scale and offset from stored depth to 1 / distance.
  jitter: vec2f, // Of the drawn scene, in clip space.
  walking: f32, // The viewer's speed.
  train_speed: f32,
  is_first: u32, // Whether there is no last frame to draw on.
  is_moving: u32, // Whether the viewer or the train has moved since.
}

@group(1) @binding(0) var<uniform> post: Post;
@group(1) @binding(1) var depth: texture_depth_2d;

const TRAIN_X = -5.99;

@vertex
fn vertex(@builtin(vertex_index) i: u32) -> @builtin(position) vec4f {
  return vec4f(f32(i & 1) * 4 - 1, f32(i >> 1) * 4 - 1, 0, 1);
}

// Between places on the screen and texture coordinates, either way.
fn flip(place: vec2f) -> vec2f {
  return vec2f(place.x, 1 - place.y);
}

fn distance_at(texel: vec2f) -> f32 {
  let stored = textureLoad(depth, vec2u(clamp(texel, vec2f(), frame.viewport - 1)), 0);
  return 1 / (stored * post.depth_to_nearness.x + post.depth_to_nearness.y);
}

// Pixels of the smaller images are centered on a corner of the canvas's, where
// rounding would otherwise pick a neighbor at random.
fn texel_at(place: vec2f) -> vec2f {
  return floor(flip(place) * frame.viewport + .001);
}

// The surface seen at `place`, in view space.
fn seen(place: vec2f) -> vec3f {
  let d = distance_at(texel_at(place));
  return vec3f((place * 2 - 1) * post.half_extent * d, -d);
}

// Where the last frame drew what is now at `position` in view space.
fn previous_clip(position: vec3f) -> vec4f {
  var world = (post.camera * vec4f(position, 1)).xyz;
  if (abs(world.x - TRAIN_X) < 1.55 && world.y > -.9 && world.y < 3.99
    && world.z < frame.train_nose && world.z > frame.train_nose - TRAIN_LENGTH) {
    world.z -= post.train_speed * post.elapsed;
  }
  return post.previous * vec4f(world, 1);
}
