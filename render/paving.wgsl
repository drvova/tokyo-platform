// Platforms: photographed concrete on sculpted tiles.

struct Finish {
  tint: vec3f,
  roughness: f32,
  tile: vec2f, // Metres.
  normal_strength: f32,
  span: f32, // Metres until the photograph repeats.
}
@group(1) @binding(0) var<uniform> finish: Finish;
@group(1) @binding(1) var color_map: texture_2d<f32>; // Roughness in alpha.
@group(1) @binding(2) var normal_map: texture_2d<f32>;
@group(1) @binding(3) var abrasions: texture_2d<f32>;
@group(1) @binding(4) var tiles: texture_2d<f32>; // Sculpted: the height, and how open to the sky.

const TILE_DEPTH = .012; // Metres from the lowest to the highest, by scripts/relief.js.
const TILE_SIDE = 4.; // Tiles along each side of their picture.
const TILE_TEXEL = 1. / 512; // Of one tile.
const TILE_STEPS = 12;

fn tile_random(cell: vec2f) -> f32 {
  return fract(fract(dot(cell, vec2f(.06711, .5306))) * 52.982);
}

// The sculpt at `grid`, which counts tiles. Each place has one of them, always the same, and mirrored
// and pressed into its bed in its own way.
fn tile_at(grid: vec2f, dx: vec2f, dy: vec2f) -> vec2f {
  let cell = floor(grid);
  let own = seeded(cell);
  let pick = floor(own.x * TILE_SIDE * TILE_SIDE);
  let corner = vec2f(pick % TILE_SIDE, floor(pick / TILE_SIDE));
  let turn = sign(own.yz - .5);
  let inside = (grid - cell - .5) * turn + .5;
  return textureSampleGrad(tiles, repeating, (corner + inside) / TILE_SIDE, dx * turn / TILE_SIDE, dy * turn / TILE_SIDE).rg
    * vec2f(mix(.94, 1., own.w), 1);
}

struct Varyings {
  @builtin(position) clip: vec4f,
  @location(0) position: vec3f,
  @location(1) normal: vec3f,
  @location(2) uv: vec2f,
}

@vertex
fn vertex(@location(0) position: vec3f, @location(1) normal: vec3f, @location(2) uv: vec2f) -> Varyings {
  return Varyings(project(position), position, normal, uv);
}

@fragment
fn fragment(in: Varyings) -> @location(0) vec4f {
  let flat_ground = in.position.xz;
  let grid_dx = dpdx(flat_ground) / finish.tile;
  let grid_dy = dpdy(flat_ground) / finish.tile;
  let uv_dx = dpdx(in.uv);
  let uv_dy = dpdy(in.uv);
  let pixel = min(length(dpdx(flat_ground)), length(dpdy(flat_ground)));
  let near = select(1 - smoothstep(.002, .009, pixel), 0., is_reflection());

  // From nearby the view goes on into the joints and what has broken, and so does the sun.
  var ground = flat_ground;
  if (near > 0) {
    let to_eye = normalize(frame.eye - in.position);
    let whole = -to_eye.xz / max(to_eye.y, .25) * TILE_DEPTH * near;
    var share = 1.;
    var above = 1 - tile_at(ground / finish.tile, grid_dx, grid_dy).x;
    for (var k = 1; k <= TILE_STEPS; k++) {
      let next = f32(k) / f32(TILE_STEPS);
      let below = 1 - tile_at((ground + whole * next) / finish.tile, grid_dx, grid_dy).x - next;
      if (below <= 0) {
        share = next - 1 / f32(TILE_STEPS) * below / min(below - above, -.0001);
        break;
      }
      above = below;
    }
    ground += whole * share;
    const SUN_STEPS = 8;
    let rise = frame.sun.xz / max(frame.sun.y, .1) * TILE_DEPTH;
    var most = 0.;
    for (var k = 1; k <= SUN_STEPS; k++) {
      let climb = share * (f32(k) - .5) / f32(SUN_STEPS);
      most = max(most, tile_at((ground + rise * climb) / finish.tile, grid_dx, grid_dy).x - (1 - share) - climb);
    }
    relief_light = 1 - near * smoothstep(.02, .12, most);
  }
  let grid = ground / finish.tile;
  let sculpt = tile_at(grid, grid_dx, grid_dy);
  let moved = (ground - flat_ground) / finish.span;
  // Each tile was cast from another part of the concrete. The joints hide where they meet.
  let cell = floor(grid);
  let cast_from = seeded(cell).zw;
  let uv = in.uv + vec2f(moved.x, -moved.y) + cast_from;
  let base = textureSampleGrad(color_map, repeating, uv, uv_dx, uv_dy);
  let pits = textureSampleGrad(asphalt, repeating, flat_ground * .525 + cast_from, dpdx(flat_ground) * .525, dpdy(flat_ground) * .525).g;
  let dirt = textureSample(asphalt, repeating, flat_ground * .089).g;
  let scuffs = textureSample(abrasions, repeating, flat_ground * .126).r;

  let random = tile_random(cell);
  let grout = stationGrout_0(grid, abs(grid_dx) + abs(grid_dy));
  let tile = stationPaving_0(finish.tint * base.rgb, finish.roughness * base.a, ground.x,
    random, grout, pits, dirt, scuffs, sculpt.xy);

  let geometry_normal = normalize(in.normal);
  let mapped = perturb_normal(geometry_normal, in.position, in.uv,
    textureSampleGrad(normal_map, repeating, uv, uv_dx, uv_dy).xy, finish.normal_strength);
  // Over a pixel at least, as the picture is as coarse.
  let reach = max(vec2f(TILE_TEXEL), max(abs(grid_dx), abs(grid_dy)));
  let heights = vec3f(sculpt.x, tile_at(grid + vec2f(reach.x, 0), grid_dx, grid_dy).x,
    tile_at(grid + vec2f(0, reach.y), grid_dx, grid_dy).x);
  let slope = stationTileSlope_0(heights, reach, finish.tile);
  let normal = normalize(mapped - vec3f(slope.x, 0, slope.y));

  var s = Surface(in.position, geometry_normal, normal, tile.rgb, tile.a, 0, vec3f());
  if (frame.is_future != 0) {
    s = overgrown(s);
  }
  return seen_surface(shade(s, in.clip), s, in.clip);
}
