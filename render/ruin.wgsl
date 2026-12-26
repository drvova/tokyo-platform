// A century of weather on every surface that is not alive: faded and flaking paint,
// rust, moss, and puddles in the paving.

// How far `ground` is inside a puddle, in meters. Negative on dry land.
fn puddle_margin(ground: vec2f) -> f32 {
  let depth = (textureSampleLevel(banks, clamped, ground / vec2f(8.5, 108) + .5, 0).r - .5) * 1.244;
  return select(depth, -.62, any(abs(ground) > vec2f(4.25, 54)));
}

// What both kinds of surface are stained by.
struct Decay {
  stain: f32,
  detail: vec3f,
  runs: f32, // Streaks down walls.
  grain: f32,
  seam: f32,
  damage: f32,
  paint_loss: f32,
  moss: vec3f,
}

fn decay(at: vec2f, metalness: f32) -> Decay {
  let stain = textureSample(erosion, tiled, at * .143).r;
  let detail = textureSample(erosion, tiled, at * .851).rgb;
  let runs = textureSample(erosion, tiled, at * vec2f(2.64, .149)).r;
  let seam = textureSample(erosion, tiled, at * .151).g;
  let grain = textureSample(asphalt, repeating, at * .7).r;
  let velvet = vec3f(.098, .233, .019) * (.26 + detail.r * .85 + grain * 2.24);
  let growth = mix(textureSample(moss, repeating, at * .39).rgb * vec3f(1.08, 1.77, .94), velvet, .43);
  let damage = stain * .58 + detail.r * .35 + runs * .26 + detail.b * .076 + .052 + grain * .63;
  let paint_loss = smoothstep(.77, 1.08, damage + smoothstep(.08, .52, metalness) * .078);
  return Decay(stain, detail, runs, grain, seam, damage, paint_loss, growth);
}

// Height of the flakes and cracks, in meters.
fn flakes(d: Decay) -> f32 {
  return d.grain * .002 + d.detail.r * .0014 + d.paint_loss * .00085 - d.seam * .002;
}

// Tilts `normal` along the slope of `height` across the screen, but not where it is only
// seen in the water.
fn embossed(normal: vec3f, position: vec3f, height: f32) -> vec3f {
  let across = dpdx(position);
  let along = dpdy(position);
  let a = cross(along, normal);
  let b = cross(normal, across);
  let area = dot(across, a);
  if (is_reflection()) {
    return normal;
  }
  return normalize(normal - sign(area) * (a * dpdx(height) + b * dpdy(height)) / max(abs(area), .000001));
}

fn overgrown(s: Surface) -> Surface {
  let at = s.position.xz;
  let d = decay(at, s.metalness);
  let fallen = textureSample(litter, repeating, at * .364).rgb;
  let edge = abs(at.x);
  let gutters = 1 - smoothstep(.21, 1.23, min(edge, abs(edge - 3.86)));
  let margin = puddle_margin(at);
  let shore = 1 - smoothstep(.015, .35, abs(margin));
  let growth = smoothstep(.623, .851, d.stain * .57 + d.detail.r * .46 + d.grain * .69 + gutters * .29 + shore * .31);
  let pool = smoothstep(-.022, .091, margin);
  let soil = mix(d.moss, fallen, smoothstep(.7, .95, d.stain) * .47);
  let color = mix(s.color * 1.27 * (.57 + d.detail.r), soil, growth * (1 - pool * .81)) * (1 - d.seam * .81);
  let height = (flakes(d) + growth * .006 + dot(color, vec3f(.3, .62, .08)) * .006 - d.seam * .009) * (1 - pool * .7);

  var out = s;
  out.color = color;
  out.roughness = .9;
  out.metalness *= .24 * (1 - d.paint_loss);
  out.normal = embossed(s.normal, s.position, height);
  return out;
}

// Enamel name plates keep more of their finish.
fn ruined(s: Surface, is_enamel: bool) -> Surface {
  let facing = abs(s.geometry_normal);
  let wall = select(s.position.xy, s.position.zy, facing.x > .7) * vec2f(1, -1);
  let at = select(wall, s.position.xz, facing.y > .68);
  var d = decay(at, s.metalness);
  let oxide = textureSample(rust, repeating, at * vec2f(.445, .42)).rgb;
  let solid = smoothstep(.08, .52, s.metalness);
  let worn = smoothstep(.47, .99, d.damage);

  var faded = mix(s.color, vec3f(dot(s.color, vec3f(.26, .6, .14))), .43);
  faded = pow(max(faded, vec3f(.001)), vec3f(.84)) * vec3f(.89, .93, .887);
  var corrosion = clamp(.07 + solid * .84 + step(2.8, s.position.y) * .26, 0., .89);
  if (is_enamel) {
    d.paint_loss *= .47;
    corrosion = .3;
    faded *= 1.14;
  }
  let bare = mix(vec3f(.115, .124, .103) * (d.grain * 4 + .5), oxide, corrosion);
  let shading = clamp(.89 + d.grain * .22 + d.detail.r * .26 - worn * .35 - d.seam * .25, .14, 1.05);
  let low = 1 - smoothstep(.05, .89, abs(s.position.y));
  let growth = smoothstep(.92, 1.21, d.damage + low * .348 + step(.68, facing.y) * .141);
  let color = mix(mix(faded, bare, d.paint_loss * .94) * shading, d.moss, growth * .94);

  var out = s;
  out.color = drowned(color, s, d, oxide);
  out.roughness = clamp(.66 + d.detail.r * .27 - solid * .14, .47, 1.);
  out.metalness *= .24 * (1 - d.paint_loss);
  out.normal = embossed(s.normal, s.position, flakes(d));
  return out;
}

// The track bed keeps its scanned gravel under the water, with rusty rails, streaked
// ties, and algae between the stones. `color` is for everything else.
fn drowned(color: vec3f, s: Surface, d: Decay, oxide: vec3f) -> vec3f {
  let x = abs(s.position.x);
  let share = smoothstep(.002, .03, min(x - 4.25, 8.35 - x));
  if (share <= 0 || s.position.y >= -1.07) {
    return color;
  }
  let from_center = abs(x - 5.99);
  var bed: vec3f;
  if (abs(from_center - .5675) < .083 && s.position.y > -1.27) {
    let steel = mix(vec3f(.17, .062, .019), vec3f(.51, .24, .078), d.detail.r * .66 + d.detail.b * .24);
    bed = mix(steel, oxide, .48) * (.74 + d.grain + d.stain * .24);
  } else {
    let algae = smoothstep(.54, .87, d.detail.r * .66 + d.stain * .41 + d.grain * .22);
    let is_tie = step(abs(fract(s.position.z / .625) - .5), .199) * step(from_center, 1.045);
    let stone = s.color * vec3f(1.47, 1.34, 1.14);
    let timber = mix(s.color * vec3f(1.37, 1.01, .76), oxide, .18) * (.58 + d.runs * .66 + d.detail.b * .16);
    bed = mix(mix(stone, timber, is_tie), d.moss * vec3f(.84, 1.17, .71), algae * .72);
  }
  return mix(color, bed, share);
}
