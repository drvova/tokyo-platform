@group(1) @binding(2) var eddies: texture_2d<f32>;

fn eddy_0(at: vec2f) -> vec4f {
  return textureSampleLevel(eddies, tiled, at / 256, 0);
}

fn cloudSample_0(at: vec2f) -> f32 {
  return textureSample(eddies, tiled, at / 256).r;
}
