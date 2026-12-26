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
  let measured = textureSample(roughness_map, texels, in.uv).g;
  let glow = textureSample(glow_map, texels, in.uv).rgb * in.glow;
  let roughness = finish.roughness * measured * mix(1, base.a, finish.packed_roughness);
  return Surface(in.position, geometry_normal, normal, base.rgb * finish.tint, roughness, finish.metalness, glow);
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
  // Stems painted into the texture are redder than leaves, and block light.
  let stem = 1 - smoothstep(-.005, .04, base.g - base.r);
  let thickness = 1.04 - smoothstep(.04, .45, base.g) * .51 + stem * 4;
  let depth = vec3f(.82, .73, 1.95) * thickness;
  let pigment = saturate(s.color);
  let transmission = mix(pigment, sqrt(pigment), .54) * exp(-depth);

  // Leaves are flat, so shadows are looked up on their sunward side.
  let sun = sunlight(s.position, s.position + frame.sun * .019, in.clip.xy);
  let behind = -dot(s.normal, frame.sun);
  let ahead = -dot(normalize(frame.eye - s.position), frame.sun);
  // Henyey-Greenstein scattering, mostly forwards.
  let phase = (1 - .52 * .52) * pow(max(.01, 1 + .52 * .52 - ahead * 2 * .52), -1.5);
  let filtered = transmission * exp(-depth * .42 * (1 - abs(behind)));
  var light = reflected(s, sun);
  light.key += sun / PI * filtered * max(0., (behind + .24) / 1.24) * (.63 + phase * .33);
  light.bounce += probe_light(s.position, -s.normal) * transmission * .46;
  let color = leaving(s, light, in.clip);
  if (base.a <= finish.cutoff) {
    discard;
  }
  return vec4f(color, 1);
}
