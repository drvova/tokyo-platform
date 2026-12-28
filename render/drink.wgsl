// What a vending machine sells, also after a hundred years: the parts of it that nothing is seen
// through, and its cap or tab.

const RINGS = 16;

// Matches `Drink_Uniform` in drink.odin.
struct Drink {
  places: array<mat4x4f, 2>,
  to_drink: mat4x4f,
  surface: vec4f,
  clear: vec3f,
  cloud: f32,
  color: vec3f,
  torn: f32,
  mouth: vec4f, // Of a can, and how high the drink is.
  rings: array<vec4f, RINGS>,
  open: f32,
  lamp: f32,
  age: f32,
  seed: f32,
}
@group(1) @binding(0) var<uniform> drink: Drink;
@group(1) @binding(1) var labels: texture_2d<f32>;
@group(1) @binding(2) var label_texels: sampler;

struct Varyings {
  @builtin(position) clip: vec4f,
  @location(0) position: vec3f,
  @location(1) normal: vec3f,
  @location(2) uv: vec2f,
  @location(3) paint: vec4f, // And roughness.
  @location(4) metalness: f32,
  @location(5) on_drink: vec3f,
  @location(6) normal_on_drink: vec3f,
  @location(7) @interpolate(flat) is_cap: u32,
}

@vertex
fn vertex(@builtin(instance_index) copy: u32, @location(0) position: vec3f, @location(1) normal: vec4f,
          @location(2) uv: vec2f, @location(3) paint: vec4f) -> Varyings {
  let world = (drink.places[copy] * vec4f(position, 1)).xyz;
  let turned = (drink.places[copy] * vec4f(normal.xyz, 0)).xyz;
  return Varyings(project(world), world, turned, uv, paint, normal.w, position, normal.xyz, copy);
}

// What gets to the drink in the tray of a machine, or anywhere else.
fn sheltered(s: Surface, clip: vec4f) -> Lit {
  var light = reflected(s, sunlight(s.position, s.position + s.normal * .008, clip.xy));
  light.bounce *= drink.open;
  return light;
}

fn tray_lamp(normal: vec3f) -> f32 {
  return drink.lamp * (.35 + .65 * saturate(normal.y));
}

// How much of a drink that was left for a hundred years has bleached, rusted and grown over, for a
// point on it.
struct Weather {
  bleached: f32,
  dirty: f32,
  rusted: f32,
  grown: f32,
  rust: vec3f,
  moss: vec3f,
  grain: f32,
}

fn weather(at: vec3f, normal: vec3f, height: f32) -> Weather {
  const SCALE = 13.; // To the meter, for something this small.
  let side = abs(normal);
  let shift = drink.seed * vec2f(5.1, 3.7);
  // Around it, each picture repeats a whole number of times, so that none has a seam.
  let turns = atan2(at.x, at.z) / (2 * PI);
  let is_top = side.y > .8;
  let stain_uv = select(vec2f(2 * turns, at.y * SCALE * .6), at.xz * SCALE * .6, is_top) + shift;
  let grain_uv = select(vec2f(3 * turns, at.y * SCALE), at.xz * SCALE, is_top) + shift;
  let crust_uv = select(vec2f(2 * turns, at.y * SCALE * .8), at.xz * SCALE * .8, is_top) + shift;
  let pixel = length(fwidth(at)) * SCALE;
  let level = max(log2(pixel * 1024), 0.);
  let stain = textureSampleLevel(erosion, tiled, stain_uv, level).rgb;
  let grain = textureSampleLevel(asphalt, repeating, grain_uv, level).r;
  let upwards = (drink.places[0] * vec4f(normal, 0)).y;
  let low = 1 - smoothstep(.0, .05, height); // Where it stays wet.
  let blotch = stain.r * .6 + stain.g * .15 + grain * .5;
  return Weather(
    .72 + .2 * stain.r,
    smoothstep(.05, .5, blotch + .3 * low),
    smoothstep(.2, .42, blotch + .2 * low),
    smoothstep(.56, .78, blotch + .26 * low + .16 * upwards),
    textureSampleLevel(rust, repeating, crust_uv, level).rgb,
    textureSampleLevel(moss, repeating, crust_uv, level).rgb * vec3f(.9, 1.4, .7),
    grain,
  );
}

// The same for all of it that nothing is seen through.
fn aged(s: Surface, at: vec3f, normal: vec3f) -> Surface {
  let w = weather(at, normal, s.position.y - drink.places[0][3].y);
  let is_can = drink.mouth.y > 0;
  let metal = select(s.metalness, 1., is_can);
  let gray = dot(s.color, vec3f(.26, .6, .14));
  var out = s;
  out.color = mix(s.color, vec3f(gray * .6 + .14), w.bleached) * (.45 + w.grain * .9);
  out.color = mix(out.color, vec3f(.1, .075, .045) * (.5 + w.grain), .75 * w.dirty);
  out.color = mix(out.color, w.rust, w.rusted * metal);
  out.color = mix(out.color, w.moss, w.grown);
  out.roughness = mix(max(s.roughness, .55), .95, max(w.grown, w.rusted * metal));
  out.metalness = s.metalness * (1 - w.rusted) * (1 - w.grown) * .6;
  return out;
}

// How high a point is above the liquid.
fn above_liquid(at: vec3f) -> f32 {
  return dot(drink.surface.xyz, at) - drink.surface.w;
}

// Where a point on the lid of a can is in its mouth, which ends at 1.
fn in_mouth(at: vec2f) -> f32 {
  return length((at - vec2f(drink.mouth.x, 0)) / drink.mouth.yz);
}

struct Inside {
  normal: vec3f, // On the can.
  color: vec3f,
  roughness: f32,
  metalness: f32,
}

// What is seen through the mouth of a can at `at`: the piece of the lid that has swung in, the
// drink, or the wall.
fn look_in(at: vec3f, along: vec3f, metal: vec3f) -> Inside {
  const SWINGS = 1.35;
  const SHADE = .22; // What light gets in.
  const WALL = .0315;
  let angle = drink.torn * SWINGS;
  let piece = vec3f(cos(angle), -sin(angle), 0);
  let normal = vec3f(sin(angle), cos(angle), 0);
  let start = drink.mouth.x - drink.mouth.y; // It hangs on the edge by the tab.
  let to_piece = dot(vec3f(start, drink.mouth.w, 0) - at, normal) / dot(along, normal);
  let met = at + along * to_piece;
  let out = dot(met - vec3f(start, drink.mouth.w, 0), piece);
  if (to_piece >= 0 && in_mouth(vec2f(start + out, met.z)) < 1) {
    return Inside(normal, metal * mix(1., .5, drink.torn), .3, .7);
  }
  // From inside, the wall is met once.
  let a = max(dot(along.xz, along.xz), 1e-6);
  let b = dot(at.xz, along.xz);
  let to_wall = (-b + sqrt(max(b * b - a * (dot(at.xz, at.xz) - WALL * WALL), 0.))) / a;
  let to_foot = select(1., -at.y / along.y, along.y < 0);
  let to_drink = max(above_liquid(at) / max(-dot(along, drink.surface.xyz), 1e-5), 0.);
  if (to_drink < min(to_wall, to_foot)) {
    return Inside(drink.surface.xyz, drink.color, .08, 0);
  }
  let wall = at + along * to_wall;
  let inwards = select(vec3f(0, 1, 0), vec3f(-wall.x, 0, -wall.z) / WALL, to_wall < to_foot);
  return Inside(inwards, metal * SHADE, .6, .2);
}

@fragment
fn fragment(in: Varyings, @builtin(front_facing) is_front: bool) -> @location(0) vec4f {
  let printed = textureSample(labels, label_texels, in.uv).rgb;
  var normal = normalize(in.normal);
  var color = in.paint.rgb;
  if (in.uv.x >= 0) {
    // Its back is not printed.
    color *= select(vec3f(.7), printed, is_front);
  }
  if (in.is_cap != 0 && abs(in.normal_on_drink.y) < .3) {
    // Ribs for the fingers.
    let n = in.normal_on_drink;
    let across = normalize(cross(vec3f(0, 1, 0), n));
    let rib = .55 * cos(atan2(n.x, n.z) * 40);
    normal = normalize(normal + normalize((drink.places[1] * vec4f(across, 0)).xyz) * rib);
  }
  normal *= select(-1., 1., is_front);
  var roughness = in.paint.a;
  var metalness = in.metalness;
  if (in.is_cap == 0 && in.uv.x < 0 && in.normal_on_drink.y > .9 && abs(in.on_drink.y - drink.mouth.w) < 1e-4) {
    let edge = in_mouth(in.on_drink.xz);
    // Scored where it tears.
    color *= 1 - .5 * smoothstep(.1, .02, abs(edge - 1));
    if (edge < 1 && drink.torn > 0) {
      let eye = (drink.to_drink * vec4f(frame.eye, 1)).xyz;
      let inside = look_in(in.on_drink, normalize(in.on_drink - eye), color);
      normal = normalize((drink.places[0] * vec4f(inside.normal, 0)).xyz);
      color = inside.color;
      roughness = inside.roughness;
      metalness = inside.metalness;
    }
  }
  var s = Surface(in.position, normal, normal, color, roughness, metalness, color * tray_lamp(normal));
  if (drink.age > 0) {
    s = aged(s, in.on_drink, in.normal_on_drink);
  }
  return vec4f(leaving(s, sheltered(s, in.clip)), 1);
}
