// Ivy, grass, branches, pondweed and lilies in 2126, tinted by their vertices.

struct Finish {
  kind: u32,
  roughness: f32,
  cutoff: f32, // Negative without a color map.
}
@group(1) @binding(0) var<uniform> finish: Finish;
@group(1) @binding(1) var color_map: texture_2d<f32>;
@group(1) @binding(2) var texels: sampler;

// Match `Plant_Kind` in plants.odin.
const GROUND_COVER = 0;
const BRANCH = 1;
const PONDWEED = 2;
const POND = 3;

struct Varyings {
  @builtin(position) clip: vec4f,
  @location(0) position: vec3f,
  @location(1) normal: vec3f,
  @location(2) uv: vec2f,
  @location(3) color: vec3f,
}

@vertex
fn vertex(@location(0) position: vec3f, @location(1) normal: vec4f, @location(2) uv: vec2f,
          @location(3) color: vec3f) -> Varyings {
  var world: vec3f;
  if (finish.kind == PONDWEED) {
    world = stream(position, uv.y, frame.time);
  } else {
    world = flutter(position, uv.y, frame.time);
    if (finish.kind == GROUND_COVER) {
      let now = make_way(position, uv.y, frame.feet);
      let before = make_way(position, uv.y, frame.wake) * .7;
      world += select(before, now, dot(now, now) > dot(before, before));
    }
  }
  return Varyings(project(world), world, normal.xyz, uv, color);
}

// Ground cover comes from a sheet of ivy, broad leaves, ferns and, in the last
// quarter, blades of grass.
fn sheet_thickness(uv: vec2f, base: vec4f) -> f32 {
  let local = fract(uv * 2);
  let off_center = abs(local.x - .5);
  let rib = 1 - smoothstep(.005, .026, off_center);
  let tip = smoothstep(.04, .93, local.y);
  let veins = smoothstep(.66, .93, base.r);
  let leaf = .98 - tip * .34 - off_center * .35 + rib * .64 + veins * .34;
  return mix(leaf, mix(1.28, .32, tip), step(.5, uv.x) * step(uv.y, .5));
}

@fragment
fn fragment(in: Varyings, @builtin(front_facing) front: bool) -> @location(0) vec4f {
  let base = textureSample(color_map, texels, in.uv);
  let blotches = textureSample(erosion, tiled, in.position.xz * 4.47).rb;
  let normal = normalize(in.normal) * select(-1., 1., front);
  var s = Surface(in.position, normal, normal, base.rgb * in.color, finish.roughness, 0, vec3f());
  var thickness: f32;
  switch finish.kind {
    case GROUND_COVER: {
      thickness = sheet_thickness(in.uv, base);
    }
    case BRANCH: {
      thickness = twig_thickness(base);
    }
    case PONDWEED: {
      thickness = mix(1.48, .49, in.uv.y);
    }
    default: {
      thickness = in.uv.x;
      let speck = smoothstep(.64, .88, blotches.x + blotches.y * .09);
      s.color *= .69 + blotches.x * .48 + blotches.y * .12 + vec3f(.37, -.45, -.26) * speck;
      s.roughness = .37 + blotches.x * .26;
    }
  }
  let color = shade_leaf(s, thickness, select(0., 1., finish.kind >= PONDWEED), in.clip);
  if (base.a <= finish.cutoff) {
    discard;
  }
  return seen_surface(color, s, in.clip);
}
