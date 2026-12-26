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
}
@group(1) @binding(0) var<uniform> finish: Finish;
@group(1) @binding(1) var color_map: texture_2d<f32>;
@group(1) @binding(2) var normal_map: texture_2d<f32>;
@group(1) @binding(3) var roughness_map: texture_2d<f32>; // In green.
@group(1) @binding(4) var glow_map: texture_2d<f32>;
@group(1) @binding(5) var texels: sampler;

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
  return Varyings(project(world), world, normal.xyz, uv, glow);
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
  let s = Surface(in.position, geometry_normal, normal, base.rgb * finish.tint, roughness, metalness, glow);
  if (finish.wear == 0) {
    return s;
  }
  return ruined(s, finish.wear == 2);
}

@fragment
fn solid(in: Varyings, @builtin(front_facing) front: bool) -> @location(0) vec4f {
  let base = textureSample(color_map, texels, in.uv);
  return vec4f(shade(surface(in, base, front), in.clip), base.a * finish.opacity);
}

@fragment
fn cut_out(in: Varyings, @builtin(front_facing) front: bool) -> @location(0) vec4f {
  let base = textureSample(color_map, texels, in.uv);
  let color = shade(surface(in, base, front), in.clip);
  if (base.a <= finish.cutoff) {
    discard;
  }
  return vec4f(color, 1);
}

// Cut-out leaves that also let light through from behind.
@fragment
fn leaves(in: Varyings, @builtin(front_facing) front: bool) -> @location(0) vec4f {
  let base = textureSample(color_map, texels, in.uv);
  let s = surface(in, base, front);
  let color = shade_leaf(s, twig_thickness(base), 0, in.clip);
  if (base.a <= finish.cutoff) {
    discard;
  }
  return vec4f(color, 1);
}
