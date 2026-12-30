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

@fragment
fn fragment(in: Varyings, @builtin(front_facing) front: bool) -> @location(0) vec4f {
  let base = textureSample(color_map, texels, in.uv);
  let blotches = textureSample(erosion, tiled, in.position.xz * 4.47).rb;
  let normal = normalize(in.normal) * select(-1., 1., front);
  var s = Surface(in.position, normal, normal, base.rgb * in.color, finish.roughness, 0, vec3f());
  let thickness = stationThickness_0(f32(finish.kind), in.uv, base.rgb);
  if (finish.kind == POND) {
    let lily = stationLily_0(s.color, blotches);
    s.color = lily.rgb;
    s.roughness = lily.a;
  }
  let color = shade_leaf(s, thickness, select(0., 1., finish.kind >= PONDWEED), in.clip);
  if (base.a <= finish.cutoff) {
    discard;
  }
  return seen_surface(color, s, in.clip);
}
