// Lays the picture without the avatar over the one with it, so that the avatar fades
// as a whole. Fading its materials would show the eyes through the hair.

@group(1) @binding(2) var without: texture_2d<f32>;

@fragment
fn fragment(@builtin(position) at: vec4f) -> @location(0) vec4f {
  return vec4f(textureLoad(without, vec2u(at.xy), 0).rgb, 1 - post.opacity);
}
