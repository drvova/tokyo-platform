// The camera: motion blur, a wide lens, glare, exposure and grain, encoded as sRGB.

@group(1) @binding(2) var scene: texture_2d<f32>;
@group(1) @binding(3) var occlusion: texture_2d<f32>;
@group(1) @binding(4) var shafts: texture_2d<f32>;
@group(1) @binding(5) var bloom: texture_2d<f32>; // One level for each radius.

const EXPOSURE = 1.08;

fn scene_at(place: vec2f) -> vec3f {
  return textureSampleLevel(scene, clamped, flip(place), 0).rgb;
}

// Blends the four nearest texels of a smaller image, favoring those whose distance,
// kept in `channel`, is close to `away`.
fn enlarge(small: texture_2d<f32>, channel: u32, place: vec2f, away: f32, nearest: f32, softness: f32, sharpness: f32) -> vec3f {
  let size = vec2f(textureDimensions(small));
  let f = flip(place) * size - .5;
  let base = floor(f);
  let part = f - base;
  var sum = vec3f();
  var weights = 0.;
  for (var i = 0; i < 4; i++) {
    let corner = vec2f(f32(i & 1), f32(i >> 1));
    let s = textureLoad(small, vec2u(clamp(base + corner, vec2f(), size - 1)), 0);
    let gap = abs(s[channel] - away) / max(away, nearest);
    let share = mix(1 - part, part, corner);
    let weight = share.x * share.y / (softness + gap * gap * sharpness);
    sum += s.rgb * weight;
    weights += weight;
  }
  return sum / weights;
}

// Smears `color` along its path since the last frame, as far as the shutter is open.
fn blurred(place: vec2f, p: vec3f, color: vec3f) -> vec3f {
  let before = previous_clip(p);
  if (before.w < .01) {
    return color;
  }
  var smear = (place - (before.xy / before.w * .5 + .5)) * min(.72, .006 / max(.001, post.elapsed));
  let extent = length(smear * frame.viewport);
  if (extent < 1) {
    return color;
  }
  smear *= min(1., 11 / extent);
  var sum = vec3f();
  var weights = 0.;
  for (var i = -3; i <= 3; i++) {
    let along = place + smear * f32(i) * .16667;
    // Leave out what is in front of the surface or behind it.
    let weight = 1 - smoothstep(.01, .15, abs(distance_at(texel_at(along)) / -p.z - 1));
    sum += scene_at(along) * weight;
    weights += weight;
  }
  return mix(color, sum / max(weights, 1.), smoothstep(1., 3.5, extent) * .76);
}

// Bright pixels are lit directly, so nothing around them takes their light.
fn occluded(place: vec2f, away: f32, color: vec3f) -> vec3f {
  let brightness = dot(color, vec3f(.33));
  if (brightness >= 1 || away > 40) {
    return color;
  }
  let open = enlarge(occlusion, 1, place, away, .15, .002, 180).r;
  return color * mix(open, 1., smoothstep(.35, 1., brightness));
}

// Glare, a star and a faint ghost while the sun is in the picture and unobstructed.
fn glare(place: vec2f) -> vec3f {
  let sun = post.sun_place.xy;
  if (post.sun_place.z < .01 || max(abs(sun.x - .5), abs(sun.y - .5)) > .49) {
    return vec3f();
  }
  var visible = 0.;
  for (var i = 0; i < 5; i++) {
    let angle = f32(i) * 1.257;
    visible += step(392., distance_at(texel_at(sun + vec2f(cos(angle), sin(angle)) * .004))) * .2;
  }
  let v = (place - sun) * vec2f(frame.viewport.x / frame.viewport.y, 1);
  let l = length(v);
  let star = pow(abs(cos(atan2(v.y, v.x) * 5 + .325)), 68.) * exp(l * -47);
  let ghost = length(place - .5 + (sun - .5) * .64);
  let ring = smoothstep(.048, .072, ghost) * (1 - smoothstep(.072, .085, ghost));
  let halo = vec3f(1, .462, .104) * (exp(l * -4.9) * .128 + exp(l * -24) * .52) + vec3f(1, .77, .47) * star * 3.4;
  return (halo + vec3f(.002, .003, .001) * ring) * visible;
}

// Film's response to light, rolling off into white.
fn shoulder(light: vec3f) -> vec3f {
  let above = max(light - .004, vec3f());
  let y = dot(above, vec3f(.24, .68, .08));
  let x = mix(above, vec3f(y), smoothstep(1., 4., y) * .09);
  return saturate(x * (x * 2.46 + .04) / (x * (x * 2.43 + .76) + .147));
}

@fragment
fn fragment(@builtin(position) at: vec4f) -> @location(0) vec4f {
  let lens = flip(at.xy / frame.viewport) * 2 - 1;
  let edge = dot(lens, lens);
  let warped = lens * (.935 + edge * .032);
  var place = warped * .5 + .5;
  var fringe = warped * edge * (.00037 + post.walking * .00014);

  // A shock wave leaves the sun as the disk appears and as it collapses.
  var flash = 0.;
  if (frame.seconds > 0) {
    let since_reveal = frame.seconds - REVEAL;
    let age = select(since_reveal, frame.seconds - COLLAPSE, since_reveal > 6);
    let source = select(vec2f(.5), clamp(post.sun_place.xy, vec2f(-.3), vec2f(1.3)), post.sun_place.z > .04);
    let radial = place - source;
    let r = length(radial * vec2f(frame.viewport.x / frame.viewport.y, 1));
    flash = smoothstep(-.16, .012, age) * exp(max(0., age) * -6.8);
    let shell = exp(-abs((r - age * 2.76) * 11)) * smoothstep(-.04, .06, age) * (1 - smoothstep(.27, .82, age));
    place += radial * shell * .024 + lens * flash * .011 - lens * frame.disk * .008;
    fringe += radial * shell * .008 + lens * flash * .003;
  }

  var color = vec3f(scene_at(place + fringe).r, scene_at(place).g, scene_at(place - fringe).b);
  let p = seen(place);
  if (post.is_moving != 0) {
    color = blurred(place, p, color);
  }
  color = occluded(place, -p.z, color);

  // Nothing glows inside the black disk.
  var hole = 0.;
  if (frame.night > 0) {
    let ray = normalize((post.camera * vec4f(p, 0)).xyz);
    let center = normalize(frame.sun + vec3f(.041, .061, .03) * frame.disk);
    hole = frame.night * (1 - smoothstep(.099, .143, length(ray - center) / max(.001, frame.disk)));
  }
  var glow = vec3f();
  var strengths = array(.25, .23, .22, .3, .35);
  for (var i = 0; i < 5; i++) {
    glow += textureSampleLevel(bloom, clamped, flip(place), f32(i)).rgb * strengths[i];
  }
  let air = enlarge(shafts, 3, place, -p.z, .5, .004, 120);
  color += (1 - hole * .94)
    * (glow * (.105 + frame.night * .046) + air * mix(vec3f(1), vec3f(.42, .17, .074) * frame.disk, frame.night));
  color += (1 - frame.night) * glare(place) + vec3f(.19, .154, .102) * flash;
  color *= 1 - .204 * edge;

  var tone = shoulder(color * EXPOSURE);
  let luma = dot(tone, vec3f(.23, .69, .08));
  tone = mix(vec3f(luma), tone, .868) + vec3f(.0015, .006, .012) * (1 - smoothstep(0., .32, luma));
  tone = max(tone, vec3f());
  let encoded = select(pow(tone, vec3f(.41666)) * 1.055 - .055, tone * 12.92, tone <= vec3f(.0031308));
  let grain = pixel_noise(vec2f(at.x, frame.viewport.y - at.y) + fract(post.time * 13) * 243) - .5;
  return vec4f(encoded + grain * (.025 - luma * .012), 1);
}
