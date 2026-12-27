// The city beyond the last building of model/city.odin, up to where the fog leaves nothing but
// outlines. Each vertex works out from its number alone which box it belongs to and where, so
// there is nothing to store or upload.

// Match skyline.odin.
const ACROSS = 34; // Blocks along each axis.
const CORNERS = 30; // Four walls and a roof.

const BLOCK = 24.;
const GROUND = -7.5;
// What the model itself fills.
const BUILT = vec2f(172, 256);

struct Varyings {
  @builtin(position) clip: vec4f,
  @location(0) position: vec3f,
  @location(1) @interpolate(flat) normal: vec3f,
  @location(2) @interpolate(flat) seed: f32,
}

fn random(block: vec2u, i: u32) -> f32 {
  var h = (block.x * 0x9e3779b1) ^ (block.y * 0x85ebca77) ^ (i * 0xc2b2ae3d);
  h = (h ^ (h >> 15)) * 0x2c1b3c6d;
  h = (h ^ (h >> 12)) * 0x297a2d39;
  return f32((h ^ (h >> 15)) >> 8) / 16777216.;
}

@vertex
fn vertex(@builtin(vertex_index) i: u32) -> Varyings {
  let number = i / CORNERS;
  let block = vec2u(number % ACROSS, number / ACROSS);
  let seed = random(block, 0);
  let middle = (vec2f(block) + .5 - ACROSS / 2.) * BLOCK + (vec2f(random(block, 1), random(block, 2)) - .5) * 8;
  let far = length(middle);
  let half = vec2f(5 + 5 * random(block, 3), 5 + 5 * random(block, 4));
  // A few stand out, and all sink into the haze before the far plane cuts them off.
  var height = 13 + 26 * seed * seed + 24 * step(.93, random(block, 5));
  height *= 1 - smoothstep(330., 400., far);
  if (all(abs(middle) - half < BUILT) || far > 400) {
    height = 0;
  }

  let face = i % CORNERS / 6;
  let u = array(-1., 1., -1., -1., 1., 1.)[i % 6];
  let v = array(-1., -1., 1., 1., -1., 1.)[i % 6];
  var normal = vec3f(0, 1, 0);
  var at = vec3f(u, 1, -v);
  if (face < 4) {
    let turn = array(vec2f(0, 1), vec2f(1, 0), vec2f(0, -1), vec2f(-1, 0))[face];
    normal = vec3f(turn.x, 0, turn.y);
    at = vec3f(turn.x + turn.y * u, v, turn.y - turn.x * u);
  }
  let position = vec3f(middle.x + at.x * half.x, GROUND + (at.y * .5 + .5) * height, middle.y + at.z * half.y);
  // Nothing is left of a box without a height.
  return Varyings(select(vec4f(0, 0, 0, 1), project(position), height > 0), position, normal, seed);
}

@fragment
fn fragment(in: Varyings) -> @location(0) vec4f {
  let along = select(in.position.x, in.position.z, abs(in.normal.x) > .5);
  let cell = vec2f(along / 3.1, (in.position.y - GROUND) / 3.2);
  let blur = fwidth(cell);
  let to_edge = .5 - abs(fract(cell) - .5);
  let glass = smoothstep(vec2f(.2) - blur, vec2f(.2) + blur, to_edge);
  let windows = mix(.36, glass.x * glass.y, 1 - smoothstep(.3, .8, max(blur.x, blur.y))) * (1 - in.normal.y);
  var wall = mix(vec3f(.42, .4, .37), vec3f(.3, .22, .18), step(.8, in.seed)) * (.7 + .5 * in.seed);
  if (frame.is_future != 0) {
    wall *= vec3f(.55, .66, .45);
  }
  let color = mix(wall, vec3f(.07, .09, .11), windows);
  // Some are at home, and behind some the blinds are down.
  let room = vec2u(vec2i(floor(cell)) + 4096);
  let owner = random(room, u32(in.seed * 65535));
  let is_lit = step(.86, owner) * f32(frame.is_future == 0);
  let glow = windows * is_lit * vec3f(1, .68, .36) * .8;
  let blinds = windows * step(owner, .3) * .16;
  let s = Surface(in.position, in.normal, in.normal, color + blinds, mix(.85, .16, windows), 0, glow);
  return seen_surface(shade(s, in.clip), s, in.clip);
}
