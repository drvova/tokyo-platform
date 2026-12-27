// Platforms: photographed concrete cut into worn, bevelled tiles.

struct Finish {
  tint: vec3f,
  roughness: f32,
  tile: vec2f, // Metres.
  normal_strength: f32,
  first_scan: u32, // Of those that the tiles have.
  scan_count: u32,
}
@group(1) @binding(0) var<uniform> finish: Finish;
@group(1) @binding(1) var color_map: texture_2d<f32>; // Roughness in alpha.
@group(1) @binding(2) var normal_map: texture_2d<f32>;
@group(1) @binding(3) var abrasions: texture_2d<f32>;
@group(1) @binding(4) var scans: texture_2d_array<f32>;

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
  let ground = in.position.xz;
  let base = textureSample(color_map, repeating, in.uv);
  let pits = textureSample(asphalt, repeating, ground * .525).g;
  let dirt = textureSample(asphalt, repeating, ground * .089).g;
  let scuffs = textureSample(abrasions, repeating, ground * .126).r;

  let grid = ground / finish.tile;
  let random = fract(fract(dot(floor(grid), vec2f(.06711, .5306))) * 52.982);
  let blur = min(fwidth(grid), vec2f(.28));
  let from_center = fract(grid) - .5;
  let to_edge = .5 - abs(from_center);
  let gaps = 1 - smoothstep(vec2f(.003, .001) - blur * .5, vec2f(.009, .005) + blur * .5, to_edge);
  let grout = max(gaps.x, gaps.y);
  // Bevels vanish once a tile is too small on screen to resolve them.
  let bevel = (1 - smoothstep(vec2f(.002), vec2f(.019, .012) + blur * .45, to_edge))
    * (1 - smoothstep(vec2f(.024), vec2f(.097), blur));

  var color = finish.tint * base.rgb;
  color *= vec3f(.96, .99, 1) * (.875 + random * .2);
  color *= .97 + clamp((pits - .108) * 1.12, -.13, .21);
  color *= clamp(scuffs * 1.05 - .05, .28, 1.);
  color *= mix(.965, 1.125, smoothstep(.06, .29, dirt));
  color *= 1 - (1 - smoothstep(0., .43, abs(abs(ground.x) - 3))) * .22;
  color *= 1 - grout * .71;

  let roughness = clamp(finish.roughness * base.a - .105 + random * .072 + grout * .35
    + abs(pits - .09) * .34 + (1 - scuffs) * .36, .32, .94);

  let geometry_normal = normalize(in.normal);
  let mapped = perturb_normal(geometry_normal, in.position, in.uv,
    textureSample(normal_map, repeating, in.uv).xy, finish.normal_strength);
  let slope = sign(from_center) * bevel;
  let normal = normalize(mapped + vec3f(slope.x, 0, slope.y) * .184);

  var s = Surface(in.position, geometry_normal, normal, color, roughness, 0, vec3f());
  s = scanned(s, in.position, finish.first_scan + u32(random * f32(finish.scan_count)), .5);
  if (frame.is_future != 0) {
    s = overgrown(s);
  }
  return seen_surface(shade(s, in.clip), s, in.clip);
}
