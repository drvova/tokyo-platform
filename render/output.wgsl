// Encodes the linear scene as sRGB with one triangle over the canvas.

@group(0) @binding(0) var scene: texture_2d<f32>;

@vertex
fn vertex(@builtin(vertex_index) i: u32) -> @builtin(position) vec4f {
  return vec4f(f32(i & 1) * 4 - 1, f32(i >> 1) * 4 - 1, 0, 1);
}

@fragment
fn fragment(@builtin(position) at: vec4f) -> @location(0) vec4f {
  let color = max(textureLoad(scene, vec2u(at.xy), 0).rgb, vec3f());
  return vec4f(select(pow(color, vec3f(.41666)) * 1.055 - .055, color * 12.92, color <= vec3f(.0031308)), 1);
}
