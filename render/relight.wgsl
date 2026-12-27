// Adds the light of bounces.wgsl to what is drawn.

@group(1) @binding(2) var drawn: texture_2d<f32>;
@group(1) @binding(3) var bounces: texture_2d<f32>;

// Smooths the noise over what lies at the same distance.
fn bounced(place: vec2f, away: f32) -> vec3f {
  let size = vec2f(textureDimensions(bounces));
  let middle = floor(flip(place) * size);
  // What has just come into view is noisier.
  let age = textureLoad(bounces, vec2u(clamp(middle, vec2f(), size - 1)), 0).a % 8;
  let stride = 1 + (f32(OLDEST) - age) * .3;
  let slope = max(fwidth(away) * 2, away * .012);
  var sum = vec3f();
  var weights = 0.;
  for (var y = -2; y <= 2; y++) {
    for (var x = -2; x <= 2; x++) {
      let texel = clamp(middle + round(vec2f(f32(x), f32(y)) * stride), vec2f(), size - 1);
      let s = textureLoad(bounces, vec2u(texel), 0);
      let gap = (-seen(flip((texel + .5) / size)).z - away) / (slope * stride);
      let weight = exp(-gap * gap - f32(x * x + y * y) * .22);
      sum += s.rgb * weight;
      weights += weight;
    }
  }
  return sum / max(weights, .001);
}

@fragment
fn fragment(@builtin(position) at: vec4f) -> @location(0) vec4f {
  let here = textureLoad(drawn, vec2u(at.xy), 0);
  let place = flip(at.xy / frame.viewport);
  let away = distance_at(floor(at.xy));
  let more = unpack_color(here.a) * bounced(place, away);
  let clear = exp(-frame.fog_density * frame.fog_density * away * away);
  // Something always gets in.
  return vec4f(max(here.rgb + more * clear * (1 - .9 * frame.night), here.rgb * .2), 1);
}
