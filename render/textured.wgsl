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
  wear: u32, // Matches `Wear` in textured.odin.
  packed_metalness: f32, // One when the roughness map keeps metalness in its blue.
  scan: u32,
}
@group(1) @binding(0) var<uniform> finish: Finish;
@group(1) @binding(1) var color_map: texture_2d<f32>;
@group(1) @binding(2) var normal_map: texture_2d<f32>;
@group(1) @binding(3) var roughness_map: texture_2d<f32>; // In green.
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

// The flap that a drink or a hand moves hangs from `frame.flap`, along the platform.
fn is_flap(position: vec3f) -> bool {
  let away = position - frame.flap;
  return all(abs(away) < vec3f(.0045, .14, .308)) && away.y < .002;
}

fn swing(v: vec3f) -> vec3f {
  let turn = frame.flap_turn;
  return v + vec3f(-turn.x * v.y - turn.y * v.x, turn.x * v.x - turn.y * v.y, 0);
}

fn surface(in: Varyings, base: vec4f, front: bool) -> Surface {
  let geometry_normal = normalize(in.normal) * select(-1., 1., front);
  let mapped = textureSample(normal_map, texels, in.uv).xy;
  let bumped = perturb_normal(geometry_normal, in.position, in.uv, mapped, finish.normal_strength);
  // White does not decode to a unit normal.
  let normal = select(bumped, geometry_normal, finish.normal_strength == 0);
  let measured = textureSample(roughness_map, texels, in.uv).gb;
  let glow = textureSample(glow_map, texels, in.uv).rgb * in.glow;
  let roughness = finish.roughness * measured.x * mix(1, base.a, finish.packed_roughness);
  let metalness = finish.metalness * mix(1, measured.y, finish.packed_metalness);
  let plain = Surface(in.position, geometry_normal, normal, base.rgb * finish.tint, roughness, metalness, glow);
  let s = scanned(plain, in.position - placement.origin, finish.scan, .8);
  if (finish.wear == 0) {
    return s;
  }
  return ruined(s, finish.wear == 2);
}

@fragment
fn solid(in: Varyings, @builtin(front_facing) front: bool) -> @location(0) vec4f {
  let s = surface(in, textureSample(color_map, texels, in.uv), front);
  return seen_surface(shade(s, in.clip), s, in.clip);
}

@fragment
fn glass(in: Varyings, @builtin(front_facing) front: bool) -> @location(0) vec4f {
  let base = textureSample(color_map, texels, in.uv);
  return vec4f(shade(surface(in, base, front), in.clip), base.a * finish.opacity);
}

@fragment
fn cut_out(in: Varyings, @builtin(front_facing) front: bool) -> @location(0) vec4f {
  let base = textureSample(color_map, texels, in.uv);
  let s = surface(in, base, front);
  let color = shade(s, in.clip);
  if (base.a <= finish.cutoff) {
    discard;
  }
  return seen_surface(color, s, in.clip);
}

// Cut-out leaves that also let light through from behind.
@fragment
fn leaves(in: Varyings, @builtin(front_facing) front: bool) -> @location(0) vec4f {
  let base = textureSample(color_map, texels, in.uv);
  var s = surface(in, base, front);
  // No two sprays are as old, or see as much of the sun.
  let age = textureSample(erosion, tiled, in.position.xz * .047 + in.position.yy * .031).r;
  s.color *= mix(vec3f(.62, .78, .55), vec3f(1.42, 1.16, .82), smoothstep(.15, .7, age));
  let color = shade_leaf(s, twig_thickness(base), 0, in.clip);
  if (base.a <= finish.cutoff) {
    discard;
  }
  return seen_surface(color, s, in.clip);
}

// Smooth noise from 0 to 1, with a value for each whole number.
fn speckle(at: vec2f) -> f32 {
  let cell = floor(at);
  let f = at - cell;
  let ease = f * f * (3 - 2 * f);
  let row = mix(vec2f(scramble(cell), scramble(cell + vec2f(0, 1))),
    vec2f(scramble(cell + vec2f(1, 0)), scramble(cell + vec2f(1, 1))), ease.x);
  return mix(row.x, row.y, ease.y);
}

fn scramble(cell: vec2f) -> f32 {
  var h = bitcast<vec2u>(vec2i(cell)) * vec2u(0x9e3779b1, 0x85ebca77);
  h.x = (h.x ^ h.y ^ (h.x >> 15)) * 0xc2b2ae3d;
  return f32((h.x ^ (h.x >> 13)) >> 8) / 16777215.;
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
    s = ruined(s, false);
  }
  s.emission = s.color * in.uv.y * LED;
  var light = reflected(s, sunlight(s.position, s.position + s.normal * .008, in.clip.xy));
  light.bounce *= in.uv.x;
  return seen_surface(leaving(s, light), s, in.clip);
}
