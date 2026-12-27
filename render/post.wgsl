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
  is_moving: u32, // Whether the viewer, the train or a drink has moved since.
  age: f32, // From 0 in 2026 to 1 in 2126.
  opacity: f32, // Of the avatar.
  head_motion: mat4x4f, // From where the avatar's head is to where it was.
  head: vec3f, // Its middle.
  bounces: u32, // Whether bounces.wgsl has added its light.
  drink_motion: mat4x4f, // The same of what the player holds, or far below without.
  drink: vec3f,
  drink_radius: f32,
}

@group(1) @binding(0) var<uniform> post: Post;
@group(1) @binding(1) var depth: texture_depth_2d;

const TRAIN_X = -5.99;

@vertex
fn vertex(@builtin(vertex_index) i: u32) -> @builtin(position) vec4f {
  return corner(i);
}

fn corner(i: u32) -> vec4f {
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

// Display encoding, sRGB.
fn encode(light: vec3f) -> vec3f {
  return select(pow(light, vec3f(.41666)) * 1.055 - .055, light * 12.92, light <= vec3f(.0031308));
}

// Blends the four nearest texels of a smaller image, favoring those whose distance,
// kept in `channel`, is close to `away`.
fn enlarge(small: texture_2d<f32>, channel: u32, place: vec2f, away: f32, nearest: f32, softness: f32, sharpness: f32) -> vec3f {
  let size = vec2f(textureDimensions(small));
  let f = flip(place) * size - .5;
  let base = floor(f);
  let part = f - base;
  var sum = vec3f();
  var weights = 0.;
  for (var i = 0; i < 4; i++) {
    let corner = vec2f(f32(i & 1), f32(i >> 1));
    let s = textureLoad(small, vec2u(clamp(base + corner, vec2f(), size - 1)), 0);
    let gap = abs(s[channel] - away) / max(away, nearest);
    let share = mix(1 - part, part, corner);
    let weight = share.x * share.y / (softness + gap * gap * sharpness);
    sum += s.rgb * weight;
    weights += weight;
  }
  return sum / weights;
}

// Bright pixels are lit directly, so nothing around them takes their light.
fn occluded(occlusion: texture_2d<f32>, place: vec2f, away: f32, color: vec3f) -> vec3f {
  let brightness = dot(color, vec3f(.33));
  if (brightness >= 1 || away > 40) {
    return color;
  }
  let found = enlarge(occlusion, 1, place, away, .15, .002, 180).r;
  // Those keep it from corners as well, all but the finest.
  let open = mix(found, 1., select(0., .75, post.bounces != 0));
  return color * mix(open, 1., smoothstep(.35, 1., brightness));
}

// Where the last frame drew what is now at `position` in view space.
fn previous_clip(position: vec3f) -> vec4f {
  let now = (post.camera * vec4f(position, 1)).xyz;
  // The face moves almost rigidly with the head, and less so towards the collar.
  let on_head = 1 - smoothstep(.145, .235, distance(now, post.head));
  var world = mix(now, (post.head_motion * vec4f(now, 1)).xyz, on_head);
  if (frame.is_future == 0 && abs(now.x - TRAIN_X) < 1.55 && now.y > -.9 && now.y < 3.99
    && now.z < frame.train_nose && now.z > frame.train_nose - TRAIN_LENGTH) {
    world.z -= post.train_speed * post.elapsed;
  }
  if (distance(now, post.drink) < post.drink_radius) {
    world = (post.drink_motion * vec4f(now, 1)).xyz;
  }
  return post.previous * vec4f(world, 1);
}
