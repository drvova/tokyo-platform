// Layer numbers follow weather.slang. Sampling gradients are taken before the
// material branches so sparse patches keep the same level of detail.
fn weatherRead_0(layer: i32, at: vec2f, dx: vec2f, dy: vec2f) -> vec4f {
  switch layer {
    case 0: { return textureSampleGrad(mud, repeating, at, dx, dy); }
    case 1: { return textureSampleGrad(moss, repeating, at, dx, dy); }
    case 2: { return textureSampleGrad(rust, repeating, at, dx, dy); }
    case 3: { return textureSampleGrad(erosion, tiled, at, dx, dy); }
    case 4: { return textureSampleGrad(asphalt, repeating, at, dx, dy); }
    default: { return textureSampleLevel(banks, clamped, at, 0); }
  }
}

const RUINED = 1u;

fn weathered(s: Surface, wear: u32, paving: bool) -> Surface {
  let at = select(stationWeatherUV_0(s.position, s.geometry_normal), s.position.xz, paving);
  var finish: vec2f;
  let material = stationWeathered_0(s.position, s.geometry_normal, s.color, s.metalness,
    f32(wear), paving, at, dpdx(at), dpdy(at), &finish);
  let slope = vec2f(dpdx(material.a), dpdy(material.a));
  let bumped = stationEmboss_0(s.normal, dpdx(s.position), dpdy(s.position), slope);
  return Surface(s.position, s.geometry_normal, select(bumped, s.normal, is_reflection()),
    material.rgb, finish.x, finish.y, s.emission);
}
