fn leaf_finish(s: Surface, kind: f32, crown: bool, distant: bool) -> Surface {
  var variation = vec2f();
  if (!distant && (crown || kind == 3)) {
    variation = textureSample(erosion, tiled, stationLeafUV_0(s.position, crown)).rb;
  }
  let leaf = stationLeafFinish_0(s.color, s.roughness, kind, crown, distant, variation);
  var out = s;
  out.color = leaf.rgb;
  out.roughness = leaf.a;
  return out;
}

// Leaves let light through from behind, except in the water's reflections. `thickness`
// is the tissue's optical one, and `mirror_shine` how much they shine there.

fn shade_leaf(s: Surface, thickness: f32, mirror_shine: f32, clip: vec4f) -> vec3f {
  // Leaves are flat, so shadows are looked up on their sunward side.
  let sun = sunlight(s.position, s.position + frame.sun * .019, clip.xy);
  if (is_reflection()) {
    return leaving(s, reflected_with(s, sun, mirror_shine));
  }

  let ray = normalize(s.position - frame.eye);
  var light = reflected(s, sun);
  var bounce: vec3f;
  light.key += stationLeafLight_0(s.color, thickness, s.normal, frame.sun, ray, sun,
    probe_light(s.position, -s.normal), &bounce);
  light.bounce += bounce;
  return leaving(s, light);
}
