// Leaves let light through from behind, except in the water's reflections. `thickness`
// is the tissue's optical one, and `mirror_shine` how much they shine there.

fn shade_leaf(s: Surface, thickness: f32, mirror_shine: f32, clip: vec4f) -> vec3f {
  // Leaves are flat, so shadows are looked up on their sunward side.
  let sun = sunlight(s.position, s.position + frame.sun * .019, clip.xy);
  if (is_reflection()) {
    return leaving(s, reflected_with(s, sun, mirror_shine), clip);
  }

  let depth = vec3f(.82, .73, 1.95) * thickness;
  let pigment = saturate(s.color);
  let transmission = mix(pigment, sqrt(pigment), .54) * exp(-depth);

  let behind = -dot(s.normal, frame.sun);
  let ahead = -dot(normalize(frame.eye - s.position), frame.sun);
  // Henyey-Greenstein scattering, mostly forwards.
  let phase = (1 - .52 * .52) * pow(max(.01, 1 + .52 * .52 - ahead * 2 * .52), -1.5);
  let filtered = transmission * exp(-depth * .42 * (1 - abs(behind)));
  var light = reflected(s, sun);
  light.key += sun / PI * filtered * max(0., (behind + .24) / 1.24) * (.63 + phase * .33);
  light.bounce += probe_light(s.position, -s.normal) * transmission * .46;
  return leaving(s, light, clip);
}

// For branches painted with their stems, which are redder than leaves and block light.
fn twig_thickness(base: vec4f) -> f32 {
  let stem = 1 - smoothstep(-.005, .04, base.g - base.r);
  return 1.04 - smoothstep(.04, .45, base.g) * .51 + stem * 4;
}
