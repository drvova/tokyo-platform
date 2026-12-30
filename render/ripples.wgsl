// The water bindings supply the same tiled wave sheet and footfalls on both backends.
fn water_slope(at: vec2f, is_flooded: bool) -> vec2f {
  let uv = stationWaveUV_0(at, frame.time);
  let a = textureSampleLevel(waves, tiled, uv.xy, 0).rg - .5;
  let b = textureSampleLevel(waves, tiled, uv.zw, 0).gr - .5;
  let c = textureSampleLevel(waves, tiled, stationFineWaveUV_0(at, frame.time), 0).rg - .5;
  var slope = stationSlope_0(a, b, c, is_flooded, at, frame.time);
  if (!is_flooded) {
    for (var i = 0; i < 6; i++) {
      slope += stationFootRipple_0(at, frame.time, footsteps[i].xyz);
    }
  }
  return slope;
}

fn caustic(at: vec2f) -> f32 {
  let uv = stationCausticUV_0(at, frame.time);
  return stationCaustic_0(textureSampleLevel(waves, tiled, uv.xy, 0).b,
    textureSampleLevel(waves, tiled, uv.zw, 0).b);
}
