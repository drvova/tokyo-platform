// Signs, photographed surfaces, facades, foliage and glass. A map that a
// material lacks is plain white.

struct Finish {
  tint: vec3f,
  opacity: f32,
  roughness: f32,
  metalness: f32,
  normal_strength: f32, // Zero without a normal map.
  cutoff: f32,
  packed_roughness: f32, // One when the color map keeps roughness in its alpha.
  wear: u32, // As in ruin.wgsl.
  packed_metalness: f32, // One when the roughness map keeps metalness in its blue.
  scan: u32,
  depth: f32, // Meters that the red of the roughness map goes down from white to black. Zero for none.
  slides: f32, // Pictures next to each other in the maps, shown in turn. Zero for a single one.
  cells: vec2f, // The columns and rows of tiles in the maps. Zero when they are of something else.
}
@group(1) @binding(0) var<uniform> finish: Finish;
@group(1) @binding(1) var color_map: texture_2d<f32>;
@group(1) @binding(2) var normal_map: texture_2d<f32>;
@group(1) @binding(3) var roughness_map: texture_2d<f32>; // In green. The height in red.
@group(1) @binding(4) var glow_map: texture_2d<f32>;
@group(1) @binding(5) var texels: sampler;
@group(1) @binding(6) var scans: texture_2d_array<f32>;

struct Varyings {
  @builtin(position) clip: vec4f,
  @location(0) position: vec3f,
  @location(1) normal: vec3f,
  @location(2) uv: vec2f,
  @location(3) glow: f32,
}

@vertex
fn vertex(@location(0) position: vec3f, @location(1) normal: vec4f, @location(2) uv: vec2f,
          @location(3) glow: f32) -> Varyings {
  let world = position + placement.origin;
  if (is_flap(world)) {
    let swung = frame.flap + swing(world - frame.flap);
    return Varyings(project(swung), swung, swing(normal.xyz), uv, glow);
  }
  return Varyings(project(world), world, normal.xyz, uv, glow);
}

// Leaves along the streets, in the breeze. They are lit where they rest, as the shadow map has them.
@vertex
fn rustling(@location(0) position: vec3f, @location(1) normal: vec4f, @location(2) uv: vec2f,
            @location(3) glow: f32) -> Varyings {
  let world = position + placement.origin;
  return Varyings(project(rustle(world, uv.y, frame.time)), world, normal.xyz, uv, glow);
}

// The flap that a drink or a hand moves hangs from `frame.flap`, along the platform.
fn is_flap(position: vec3f) -> bool {
  let away = position - frame.flap;
  return all(abs(away) < vec3f(.0045, .14, .308)) && away.y < .002;
}

fn swing(v: vec3f) -> vec3f {
  let turn = frame.flap_turn;
  return v + vec3f(-turn.x * v.y - turn.y * v.x, turn.x * v.x - turn.y * v.y, 0);
}

// What is seen of the maps.
struct Place {
  uv: vec2f,
  turn: vec2f, // Minus one for each axis along which they are mirrored.
  height: f32,
  depth: f32, // How much deeper than usual.
}

fn plain(uv: vec2f) -> Place {
  return Place(uv, vec2f(1), 1, 1);
}

// The picture that a screen shows now. The next one pushes it out to the left. In 2126 nothing moves.
fn slide(uv: vec2f) -> Place {
  const SHOWN = 6.; // Seconds.
  const PUSH = .7;
  let turn = select(frame.time / SHOWN, 0., frame.is_future != 0);
  let gone = floor(turn) + smoothstep(1 - PUSH / SHOWN, 1., fract(turn));
  return Place(vec2f(fract((uv.x + gone) / finish.slides), uv.y), vec2f(1 / finish.slides, 1), 1, 1);
}

// The part of a map with depth that belongs at `uv`. No two parts of a surface get the same. Of tiles,
// each is one from its row, mirrored and pressed into its bed in its own way. Of stones and bark,
// patches meet where one stands out over the other.
fn place_at(uv: vec2f, varies: Variation, dx: vec2f, dy: vec2f) -> Place {
  if (finish.cells.x > 0) {
    let grid = uv * finish.cells;
    let cell = floor(grid);
    let random = seeded(cell);
    let column = floor(random.x * finish.cells.x);
    let turn = sign(random.yz - .5);
    let own = (vec2f(column, cell.y) + (grid - cell - .5) * turn + .5) / finish.cells;
    let height = textureSampleGrad(roughness_map, texels, own, dx * turn, dy * turn).r;
    return Place(own, turn, height * mix(.86, 1., random.w), 1);
  }
  var first = Place(uv + varies.first, vec2f(1), -1, varies.depth);
  var second = Place(uv + varies.second, vec2f(1), -1, varies.depth);
  if (varies.share < 1) {
    first.height = textureSampleGrad(roughness_map, texels, first.uv, dx, dy).r;
  }
  if (varies.share > 0) {
    second.height = textureSampleGrad(roughness_map, texels, second.uv, dx, dy).r;
  }
  if (first.height + 1 - varies.share >= second.height + varies.share) {
    return first;
  }
  return second;
}

// Where the view meets the surface when that has depth. The sun goes on into it too.
fn sunk_in(in: Varyings) -> Place {
  const MOST_STEPS = 14.;
  const MOST_SUN_STEPS = 8.;
  let dx = dpdx(in.uv);
  let dy = dpdy(in.uv);
  let right = dpdx(in.position);
  let down = dpdy(in.position);
  if (finish.slides > 0) {
    return slide(in.uv);
  }
  if (finish.depth == 0) {
    return plain(in.uv);
  }
  var varies = Variation(vec2f(), vec2f(), 0, 1);
  if (finish.cells.x == 0) {
    varies = varied(in.position - placement.origin, 0);
  }
  let pixel = min(length(right), length(down));
  let near = select(1 - smoothstep(finish.depth * .3, finish.depth * .9, pixel), 0., is_reflection());
  let to_eye = normalize(frame.eye - in.position);
  let normal = faceForward(normalize(in.normal), -to_eye, in.normal);
  // How the maps move for each meter along the surface.
  let along = cross(down, normal);
  let across = cross(normal, right);
  let size = dot(right, along);
  if (near == 0 || abs(size) < 1e-12) {
    return place_at(in.uv, varies, dx, dy);
  }
  let u = (along * dx.x + across * dy.x) / size;
  let v = (along * dx.y + across * dy.y) / size;
  let depth = finish.depth * varies.depth * near;
  let ray = -to_eye / max(dot(to_eye, normal), .25) * depth;
  let whole = vec2f(dot(u, ray), dot(v, ray));
  // No more than the pixels that lie on the way.
  let steps = clamp(ceil(length(cross(ray, normal)) / pixel), 2., MOST_STEPS);
  var share = 1.;
  var above = 1 - place_at(in.uv, varies, dx, dy).height;
  for (var k = 1.; k <= steps; k += 1) {
    let next = k / steps;
    let below = 1 - place_at(in.uv + whole * next, varies, dx, dy).height - next;
    if (below <= 0) {
      share = next - 1 / steps * below / min(below - above, -.0001);
      break;
    }
    above = below;
  }
  let uv = in.uv + whole * share;
  let sun = dot(frame.sun, normal);
  if (sun > 0 && share > .02) {
    let beam = frame.sun / max(sun, .15) * depth;
    let rise = vec2f(dot(u, beam), dot(v, beam));
    let sun_steps = clamp(ceil(share * length(cross(beam, normal)) / pixel), 2., MOST_SUN_STEPS);
    var most = 0.;
    for (var k = .5; k < sun_steps; k += 1) {
      let climb = share * k / sun_steps;
      most = max(most, place_at(uv + rise * climb, varies, dx, dy).height - (1 - share) - climb);
    }
    relief_light = 1 - near * smoothstep(.02, .14, most);
  }
  return place_at(uv, varies, dx, dy);
}

// The color map where `sunk_in` has moved it.
fn color_at(in: Varyings, place: Place) -> vec4f {
  if (finish.depth == 0 && finish.slides == 0) {
    return textureSample(color_map, texels, place.uv);
  }
  return textureSampleGrad(color_map, texels, place.uv, dpdx(in.uv) * place.turn, dpdy(in.uv) * place.turn);
}

fn surface(in: Varyings, place: Place, base: vec4f, front: bool) -> Surface {
  let uv = place.uv;
  let dx = dpdx(in.uv) * place.turn;
  let dy = dpdy(in.uv) * place.turn;
  let geometry_normal = normalize(in.normal) * select(-1., 1., front);
  let mapped = (textureSampleGrad(normal_map, texels, uv, dx, dy).xy - .5) * place.turn + .5;
  let bumped = perturb_normal(geometry_normal, in.position, in.uv, mapped, finish.normal_strength * place.depth);
  // White does not decode to a unit normal.
  let normal = select(bumped, geometry_normal, finish.normal_strength == 0);
  let measured = textureSampleGrad(roughness_map, texels, uv, dx, dy).gb;
  let glow = textureSampleGrad(glow_map, texels, uv, dx, dy).rgb * in.glow;
  let roughness = finish.roughness * measured.x * mix(1, base.a, finish.packed_roughness);
  let metalness = finish.metalness * mix(1, measured.y, finish.packed_metalness);
  let bare = Surface(in.position, geometry_normal, normal, base.rgb * finish.tint, roughness, metalness, glow);
  var s = bare;
  if (finish.scan != 0) {
    let at = in.position - placement.origin;
    s = scanned(bare, at, finish.scan, .8, varied(at, f32(finish.scan)));
  }
  if (finish.wear == 0) {
    return s;
  }
  return ruined(s, finish.wear);
}

@fragment
fn solid(in: Varyings, @builtin(front_facing) front: bool) -> @location(0) vec4f {
  let place = sunk_in(in);
  let s = surface(in, place, color_at(in, place), front);
  return seen_surface(shade(s, in.clip), s, in.clip);
}

@fragment
fn glass(in: Varyings, @builtin(front_facing) front: bool) -> @location(0) vec4f {
  let base = textureSample(color_map, texels, in.uv);
  let s = surface(in, plain(in.uv), base, front);
  let lit = shade(s, in.clip);
  let opacity = base.a * finish.opacity;
  // A clear pane mirrors as much as any other. Only what is in it fades with its opacity.
  let to_eye = normalize(frame.eye - s.position);
  let polish = 1 - smoothstep(.2, .32, s.roughness);
  let face = DIELECTRIC + (1 - DIELECTRIC) * pow(1 - saturate(dot(s.normal, to_eye)), 5.);
  let fresnel = polish * 2 * face / (1 + face); // Off its front and its back, and all that goes between them.
  let mirrored = reflected_light(to_eye, s.normal, s.roughness) * (1 - .8 * concourse(s.position));
  let covered = opacity + fresnel * (1 - opacity);
  return vec4f((lit * opacity + mirrored * fresnel * (1 - opacity)) / max(covered, 1e-4), covered);
}

@fragment
fn cut_out(in: Varyings, @builtin(front_facing) front: bool) -> @location(0) vec4f {
  let base = textureSample(color_map, texels, in.uv);
  let s = surface(in, plain(in.uv), base, front);
  let color = shade(s, in.clip);
  if (base.a <= finish.cutoff) {
    discard;
  }
  return seen_surface(color, s, in.clip);
}

// The front of a building, with rooms behind its glass. `in.glow` is the number of the room, but for
// what interpolation leaves of it.
@fragment
fn rooms(in: Varyings) -> @location(0) vec4f {
  const TILES = 8.; // Along each side of the map. See `facade_tiles` in model/tiles.odin.
  const LAMPS = .86;
  let base = textureSample(color_map, texels, in.uv);
  let lit = textureSample(glow_map, texels, in.uv).r;
  let measured = textureSample(roughness_map, texels, in.uv);
  let across = fwidth(in.uv) * TILES;
  var s = surface(in, plain(in.uv), base, true);
  // Sills and heads lie flat, and are never glass.
  let glass = smoothstep(.25, .42, measured.b) * step(abs(s.geometry_normal.y), .5);
  if (glass > 0) {
    let normal = s.geometry_normal;
    let ray = normalize(s.position - frame.eye);
    let right = normalize(cross(vec3f(0, 1, 0), normal));
    let row = floor((1 - in.uv.y) * TILES);
    let is_office = row == 1 || row == 3 || row == 6;
    // Nobody is left in 2126.
    let is_lit = smoothstep(.02, .2, lit) * f32(finish.wear == 0);
    let room = room_behind(fract(in.uv * TILES), vec3f(dot(ray, right), ray.y, max(-dot(ray, normal), .02)),
      round(in.glow), is_office, is_lit, max(across.x, across.y));
    s.color = mix(s.color, room.color, glass);
    s.normal = normalize(mix(s.normal, normal, glass));
    s.roughness = mix(s.roughness, .1, glass);
    s.metalness *= 1 - glass;
    s.emission = room.light * glass * LAMPS;
  } else {
    s.emission = vec3f();
  }
  return seen_surface(shade(s, in.clip), s, in.clip);
}

// Cut-out leaves that also let light through from behind.
@fragment
fn leaves(in: Varyings, @builtin(front_facing) front: bool) -> @location(0) vec4f {
  let base = textureSample(color_map, texels, in.uv);
  var s = surface(in, plain(in.uv), base, front);
  // No two sprays are as old, or see as much of the sun.
  let age = textureSample(erosion, tiled, in.position.xz * .047 + in.position.yy * .031).r;
  s.color *= mix(vec3f(.62, .78, .55), vec3f(1.42, 1.16, .82), smoothstep(.15, .7, age));
  let color = shade_leaf(s, stationThickness_0(1., in.uv, base.rgb), 0, in.clip);
  if (base.a <= finish.cutoff) {
    discard;
  }
  return seen_surface(color, s, in.clip);
}

// Steel as it came to be: a belt has brushed it along the machine, and then drinks have slid down
// it and polished it. What is finer than a pixel fades to its average. `uv` is as in model/tray.odin.
@fragment
fn steel(in: Varyings) -> @location(0) vec4f {
  const LED = vec3f(.88, .97, 1) * 1.5;
  let normal = normalize(in.normal);
  let along = in.position.z;
  let across = in.position.y - in.position.x * sign(normal.x + .001); // Down the ramp and the walls.
  let pixel = max(fwidth(along), fwidth(across));
  let fine = speckle(vec2f(along * 9, across * 2900)) - .5;
  let broad = speckle(vec2f(along * 3.1 + 40, across * 460)) - .5;
  let lines = fine * (1 - smoothstep(.0001, .0004, pixel)) + broad * (1 - smoothstep(.0008, .003, pixel));
  let slid = smoothstep(.55, .85, speckle(vec2f(along * 95, across * 4 + 7))) * smoothstep(.3, .9, normal.y);
  let dull = speckle(in.position.zy * 31 + in.position.xx * 31);

  var s = Surface(in.position, normal, normal, finish.tint * (1 + .16 * lines + .22 * slid - .12 * dull),
    finish.roughness + .12 * dull + .08 * lines - .1 * slid, finish.metalness, vec3f());
  s.normal = normalize(normal + cross(vec3f(0, 0, 1), normal) * lines * .16);
  if (finish.wear != 0) {
    s = ruined(s, RUINED);
  }
  s.emission = s.color * in.uv.y * LED;
  var light = reflected(s, sunlight(s.position, s.position + s.normal * .008, in.clip.xy));
  light.bounce *= in.uv.x;
  return seen_surface(leaving(s, light), s, in.clip);
}
