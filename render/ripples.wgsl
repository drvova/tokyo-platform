// The slopes of moving water and the light it gathers below, from a repeating sheet
// of waves: slopes in red and green, light in blue.

// Slowly spreading rings. `v` points from their center.
fn ring(v: vec2f, age: f32, speed: f32) -> vec2f {
  let r = length(v);
  let u = r - age * speed;
  let band = exp(abs(u) * -11) + exp(abs(u + .19) * -6) * .44;
  let height = cos(u * 59) * band * smoothstep(0., .09, age) * (1 - smoothstep(.17, 1.68, age));
  return v * height / max(r, .014);
}

fn water_slope(at: vec2f, is_flooded: bool) -> vec2f {
  let drift = vec2f(.028, -.052) * frame.time;
  let a = textureSampleLevel(waves, tiled, at * vec2f(.33, .51) + drift, 0).rg - .5;
  let b = textureSampleLevel(waves, tiled, at.yx * vec2f(.61, .38) - drift * .77, 0).gr - .5;
  let c = textureSampleLevel(waves, tiled, at * vec2f(1.64, 2.1) + drift * 1.62, 0).rg - .5;
  var slope = (a * .047 + b * .031 + c * .015) * select(.33, 1., is_flooded);

  // A drop falls from the canopy into each cell, at its own time and place.
  let cell = floor(at * .48);
  let seed = pixel_noise(cell);
  let age = wrap(frame.time + seed * 24, 4.8);
  let origin = (cell + .3 + vec2f(seed, pixel_noise(cell + 16)) * .4) / .48;
  slope += ring(at - origin, age, .47) * .023;

  // Footsteps reach only the puddles they land in.
  if (!is_flooded) {
    for (var i = 0; i < 6; i++) {
      let since = frame.time - footsteps[i].z;
      if (since < 1.68) {
        slope += ring(at - footsteps[i].xy, since, .9) * .13;
      }
    }
  }
  return slope;
}

fn caustic(at: vec2f) -> f32 {
  let drift = vec2f(.019, -.031) * frame.time;
  let a = textureSampleLevel(waves, tiled, at * .446 + drift, 0).b;
  let b = textureSampleLevel(waves, tiled, at.yx * .446 * 1.38 - drift * .81, 0).b;
  return a * b * 1.8 + (a + b) * .54;
}
