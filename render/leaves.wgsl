// Leaves let light through from behind, except in the water's reflections. `thickness`
// is the tissue's optical one, and `mirror_shine` how much they shine there.

fn shade_leaf(s: Surface, thickness: f32, mirror_shine: f32, clip: vec4f) -> vec3f {
  // Leaves are flat, so shadows are looked up on their sunward side.
  let sun = sunlight(s.position, s.position + frame.sun * .019, clip.xy);
  if (is_reflection()) {
    return leaving(s, reflected_with(s, sun, mirror_shine));
  }

  let transmission = stationTransmission_0(s.color, thickness);
  let behind = -dot(s.normal, frame.sun);
  let ahead = dot(normalize(s.position - frame.eye), frame.sun);
  var light = reflected(s, sun);
  light.key += sun * stationLeaf_0(transmission, thickness, behind, ahead);
  light.bounce += probe_light(s.position, -s.normal) * transmission * .46;
  return leaving(s, light);
}
