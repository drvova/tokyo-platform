// The city beyond the last building of model/city.odin, up to where the fog leaves nothing but
// outlines. Each vertex works out from its number alone which box of which building it belongs to
// and where, so there is nothing to store or upload.

// Match skyline.odin.
const ACROSS = 34; // Blocks along each axis.
const BOXES = 12; // Of a building.
const CORNERS = BOXES * 30; // Four walls and a roof each.

const BLOCK = 24.;
const GROUND = -7.5;
// What the model itself fills.
const BUILT = vec2f(172, 256);

struct Varyings {
  @builtin(position) clip: vec4f,
  @location(0) position: vec3f,
  @location(1) @interpolate(flat) normal: vec3f,
  @location(2) @interpolate(flat) seed: f32,
  @location(3) @interpolate(flat) has_windows: f32,
}

fn random(block: vec2u, i: u32) -> f32 {
  var h = (block.x * 0x9e3779b1) ^ (block.y * 0x85ebca77) ^ (i * 0xc2b2ae3d);
  h = (h ^ (h >> 15)) * 0x2c1b3c6d;
  h = (h ^ (h >> 12)) * 0x297a2d39;
  return f32((h ^ (h >> 15)) >> 8) / 16777216.;
}

struct Box {
  middle: vec2f, // From that of the building.
  half: vec2f,
  low: f32, // Above the ground, as is `high`.
  high: f32,
  has_windows: bool,
}

// The parts of a building that is `half` of its size away from its middle to each side.
fn part(which: u32, block: vec2u, half: vec2f, height: f32) -> Box {
  let r = vec4f(random(block, 6), random(block, 7), random(block, 8), random(block, 9));
  let story = height + 3.6 * step(.35, r.x);
  switch which {
    // The tower itself, and what stands behind a terrace on top of it.
    case 0: { return Box(vec2f(0), half, 0, height, true); }
    case 1: { return Box((r.zw - .5) * half * .4, half * .74, height, story, true); }
    // Shops around its foot.
    case 2: { return Box(vec2f(0), half + 1.7 * r.y, 0, 5.5 + 3 * r.z, true); }
    // A machine room, a tank and a mast.
    case 3: { return Box((r.yx - .5) * half * .6, half * vec2f(.32, .4), story, story + 2.8, false); }
    case 4: { return Box((r.wz - .5) * half * .9, vec2f(1.1), story, story + 2 + r.w, false); }
    case 5: { return Box((r.yx - .5) * half * .6, vec2f(.13), story, story + 4 + 9 * r.z, false); }
    // Stairs and lifts on two of its sides.
    case 6: { return Box(vec2f(half.x, (r.x - .5) * half.y), vec2f(1.3, 1.9), 0, height + 2.2, false); }
    case 7: { return Box(vec2f((r.y - .5) * half.x, half.y), vec2f(2.4, .9), 0, height * .94, true); }
    case 8: { return Box(vec2f((r.z - .5) * half.x, -half.y), vec2f(2.4, .9), 0, height * .94, true); }
    // Ledges, and the parapet.
    case 9, 10: {
      let y = height * select(.36, .68, which == 10);
      return Box(vec2f(0), half + .45, y, y + .55, false);
    }
    default: { return Box(vec2f(0), half + .3, height - .8, height + .5, false); }
  }
}

@vertex
fn vertex(@builtin(vertex_index) i: u32) -> Varyings {
  let number = i / CORNERS;
  let block = vec2u(number % ACROSS, number / ACROSS);
  let seed = random(block, 0);
  let middle = (vec2f(block) + .5 - ACROSS / 2.) * BLOCK + (vec2f(random(block, 1), random(block, 2)) - .5) * 8;
  let far = length(middle);
  let extent = vec2f(5 + 5 * random(block, 3), 5 + 5 * random(block, 4));
  // A few stand out, and all sink into the haze before the far plane cuts them off.
  var height = 13 + 26 * seed * seed + 24 * step(.93, random(block, 5));
  height *= 1 - smoothstep(330., 400., far);
  if (all(abs(middle) - extent < BUILT) || far > 400) {
    height = 0;
  }

  let box = part(i % CORNERS / 30, block, extent, height);
  let face = i % 30 / 6;
  let u = array(-1., 1., -1., -1., 1., 1.)[i % 6];
  let v = array(-1., -1., 1., 1., -1., 1.)[i % 6];
  var normal = vec3f(0, 1, 0);
  var at = vec3f(u, 1, -v);
  if (face < 4) {
    let turn = array(vec2f(0, 1), vec2f(1, 0), vec2f(0, -1), vec2f(-1, 0))[face];
    normal = vec3f(turn.x, 0, turn.y);
    at = vec3f(turn.x + turn.y * u, v, turn.y - turn.x * u);
  }
  let flat = middle + box.middle + at.xz * box.half;
  let position = vec3f(flat.x, GROUND + mix(box.low, box.high, at.y * .5 + .5), flat.y);
  // Nothing is left of a building without a height.
  return Varyings(select(vec4f(0, 0, 0, 1), project(position), height > 0), position, normal, seed, f32(box.has_windows));
}

@fragment
fn fragment(in: Varyings) -> @location(0) vec4f {
  let along = select(in.position.x, in.position.z, abs(in.normal.x) > .5);
  // No two have the same windows.
  let style = fract(in.seed * vec3f(37, 91, 53));
  let cell = vec2f(along / mix(2.3, 4.4, style.x), (in.position.y - GROUND) / mix(2.9, 3.9, style.y));
  let frames = mix(.12, .28, style.z);
  let blur = fwidth(cell);
  let to_edge = .5 - abs(fract(cell) - .5);
  let glass = smoothstep(vec2f(frames) - blur, vec2f(frames) + blur, to_edge);
  let windows = mix(pow(1 - 2 * frames, 2.), glass.x * glass.y, 1 - smoothstep(.3, .8, max(blur.x, blur.y))) * (1 - in.normal.y) * in.has_windows;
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
