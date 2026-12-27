// What a vending machine sells: the parts of it that nothing is seen through, and its cap.

const RINGS = 16;

// Matches `Drink_Uniform` in drink.odin.
struct Drink {
  places: array<mat4x4f, 2>,
  to_drink: mat4x4f,
  surface: vec4f,
  clear: vec3f,
  cloud: f32,
  color: vec3f,
  rings: array<vec4f, RINGS>,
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
  return vec4f(shade(Surface(in.position, normal, normal, color, in.paint.a, in.metalness, vec3f()), in.clip), 1);
}
