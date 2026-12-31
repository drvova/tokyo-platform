// Auto-exposure: what the eye makes of how bright the picture is, blended bit by bit into the
// single texel that film.wgsl reads.

@group(1) @binding(2) var scene: texture_2d<f32>;

fn meterRead_0(uv: vec2f) -> vec3f {
  return textureSampleLevel(scene, clamped, uv, 0).rgb;
}

@fragment
fn fragment() -> @location(0) vec4f {
  let reading = stationMeter_0(post.elapsed);
  let exposure = stationExposure_0(reading.x, frame.is_future != 0, frame.night);
  return vec4f(vec3f(exposure), reading.y);
}
