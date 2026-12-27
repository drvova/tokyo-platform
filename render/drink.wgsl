// A bottle or can from a vending machine.

// Matches `Drink_Uniform` in drink.odin.
struct Drink {
  place: mat4x4f,
  top: f32,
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
  @location(5) height: f32, // On the drink.
}

@vertex
fn vertex(@location(0) position: vec3f, @location(1) normal: vec4f, @location(2) uv: vec2f,
          @location(3) paint: vec4f) -> Varyings {
  let world = (drink.place * vec4f(position, 1)).xyz;
  return Varyings(project(world), world, (drink.place * vec4f(normal.xyz, 0)).xyz, uv, paint, normal.w, position.y);
}

@fragment
fn fragment(in: Varyings) -> @location(0) vec4f {
  let normal = normalize(in.normal);
  let printed = textureSample(labels, label_texels, in.uv).rgb;
  if (in.height > drink.top) {
    discard;
  }
  let color = in.paint.rgb * select(printed, vec3f(1), in.uv.x < 0);
  return vec4f(shade(Surface(in.position, normal, normal, color, in.paint.a, in.metalness, vec3f()), in.clip), 1);
}
