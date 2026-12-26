// The black disk that eats the sun: a lensed night sky, and a glowing ring of gas
// whose far side bends over and below the shadow.

@group(1) @binding(2) var eddies: texture_2d<f32>; // Noise.
@group(1) @binding(3) var repeating: sampler;

fn noise(at: vec2f) -> vec4f {
  return textureSampleLevel(eddies, repeating, at / 256, 0);
}

// Needs derivatives, so call it under uniform control flow.
fn cloud(start: vec2f) -> f32 {
  let spin = mat2x2f(1.73, -1.27, 1.27, 1.73);
  var p = start;
  var v = 0.;
  for (var i = 0; i < 6; i++) {
    v += textureSample(eddies, repeating, p / 256).r * exp2(f32(i) * -.8);
    p = spin * p + vec2f(4.7, 3.2);
  }
  return v * .457;
}

fn stars(at: vec2f) -> vec3f {
  let tile = floor(at);
  let s = noise(vec2f(wrap(tile.x, 256), wrap(tile.y, 256)) + .5);
  let d = fract(at) - .14 - s.xy * .72;
  let magnitude = pow(s.z, 26.) * exp(dot(d, d) * -116);
  return mix(vec3f(.33, .66, 1), vec3f(1, .74, .57), s.w) * magnitude * 2.6;
}

// Gas in orbit. Outer rings turn more slowly, which shears it into streamers.
fn plasma(r: f32, phi: f32, t: f32, strength: f32) -> vec3f {
  let inner = smoothstep(1.42, 1.84, r);
  let outer = exp(max(0., r - 2.18) * -.43) * (1 - smoothstep(7., 11., r));
  let orbit = phi - t * 3.8 * pow(max(r, 1.35), -1.29);
  let p = vec2f(cos(orbit), sin(orbit));
  let jitter = noise(p * r * 1.42 + 9).r - .5;
  let band = log(max(1., r)) + jitter * .042;
  let f = vec2f(band * 69, p.x * 4 + p.y * 3);
  let gas = noise(f).r * .5 + noise(f * 3.3 + vec2f(0, t * .38)).g * .3 + noise(f * 8.7).b * .2;
  let edge = .67 + exp(abs(r - 1.86) * -2.6) * 2.4;
  let e = inner * outer * edge * strength * (.27 + gas * gas * 3.7);
  return mix(vec3f(1, .158, .024), vec3f(1, .74, .4), smoothstep(.25, 3.9, e)) * e;
}

// The sky towards `ray`, darkening from `daylight`. Call it only at night.
fn eclipsed_sky(ray: vec3f, daylight: vec3f) -> vec3f {
  let t = frame.seconds;
  let size = frame.disk;
  let center = normalize(frame.sun + vec3f(.041, .061, .03) * size);
  let east = normalize(cross(center, vec3f(0, 1, 0)));
  let up = cross(east, center);
  let side = dot(ray, center);
  let v = vec2f(dot(east, ray), dot(up, ray));
  let dist = length(v);
  let radius = size * .136;
  let bend = smoothstep(0., .8, side) * radius * radius / max(.0001, dist * dist);
  let bent = normalize(ray - (east * v.x + up * v.y) * bend);
  let sky = vec2f(atan2(bent.z, bent.x), asin(clamp(bent.y, -1., 1.)));

  let haze = cloud(sky * vec2f(4, 7) + vec2f(t * .024, 0));
  let wisps = cloud(sky * vec2f(11, 24) + haze * 2);
  var cold = mix(vec3f(.044, .129, .176), vec3f(.001, .004, .019), smoothstep(-.14, .56, ray.y));
  cold *= .62 + haze * .92;
  cold += vec3f(.017, .116, .173) * smoothstep(.43, .76, haze * .56 + wisps * .44);
  cold += (stars(sky * 114) + stars(sky * 232) * .44) * smoothstep(.07, .37, ray.y);
  cold *= .34 + size * .66;
  if (side <= 0 || size <= .003) {
    return mix(daylight, cold, frame.night);
  }

  // The ring's tilted plane, in units of the shadow's radius.
  let p = mat2x2f(.985, -.173, .173, .985) * v / max(radius, .0001);
  let d = max(.001, length(p));
  let rim = abs(d - 1);
  let east_glow = .93 - clamp(p.x * .51, -1., 1.) * .48;
  let cloud_light = .35 + wisps * .95 + haze * .45;
  let fire = vec3f(1, .292, .058);
  var color = cold;
  color += fire * cloud_light * (exp(rim * -1.91) * .35 + exp(d * -.6) * .095);
  color += vec3f(1, .45, .138) * .128 * exp(abs(p.y) * -4.6) * exp(abs(p.x) * -.21);

  // Inverting the distance to the shadow gives the ring's far side, squeezed
  // hardest underneath.
  let above = p.y > 0;
  let far = p * (1 - 1 / (d * d)) * vec2f(1, select(13., 5.3, above));
  let far_glow = east_glow * select(.42, 1.21, above);
  color += plasma(length(far), atan2(abs(far.y), far.x), t, far_glow) * smoothstep(1., 1.04, d);
  color *= smoothstep(.986, 1.009, d);
  let flare = textureSampleLevel(eddies, repeating, p * .054 + vec2f(t * .024, t * .006), 0).r;
  color += vec3f(1, .56, .227) * (.52 + flare) * east_glow * (exp(rim * -166) * 8.4 + exp(rim * -24) * .87);

  // The near side crosses in front of the shadow.
  let near = vec2f(p.x, (p.y + .015) * 8.7);
  let dust = plasma(length(near), atan2(near.y, near.x), t, east_glow * 1.97);
  color = mix(color, color * exp(dust.r * -.82) + dust, 1 - smoothstep(-.036, .022, p.y));
  color += fire * cloud_light * .077 * exp(abs(p.y + .18) * -2) * smoothstep(.8, 1.5, d);
  // A ring of light spreads as the disk appears.
  let pulse = t - REVEAL;
  color += fire * exp(abs(dist - pulse * .85) * -54) * exp(max(0., pulse) * -2) * 2.3;
  return mix(daylight, mix(cold, color, smoothstep(0., .59, side)), frame.night);
}
