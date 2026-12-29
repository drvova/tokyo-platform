@group(1) @binding(0) var<uniform> fly: FlyPose;

struct FlyVertex {
  @builtin(position) clip: vec4f,
  @location(0) color: vec3f,
  @location(1) local: vec3f,
  @location(3) @interpolate(flat) part: f32,
  @location(2) light: f32,
}

@vertex
fn vertex(@location(0) at: vec4f, @location(1) normal: vec3f) -> FlyVertex {
  var p = at.xyz;
  let part = abs(at.w);
  let travel = fly.travel;
  let depth = .145 - .5 * p.y;
  let tab = vec3f(0, fly.tab);
  var light = .48 + .52 * abs(dot(normal, normalize(vec3f(.35, .86, .4))));
  var tint = vec3f(.76, .70, .54);
  if (part == 1 || part == 5 || part == 7) {
    // Only teeth above the slider separate. Keep the outer seams fixed.
    let waistband = select(1., smoothstep(.035, .145 - .09 * pow(abs(p.x) / .225, 2.), p.z), part == 7);
    p.x += sign(at.w) * waistband * fly_spread(p.x, p.y, travel);
    if (fly.has_shorts > 0 && part != 5) { p = vec3f(0); }
    if (part == 5) {
      p.z += depth + .002;
    }
  } else if (part == 4) {
    p += tab + vec3f(0, .034, -.5 * (p.y + .034));
  } else if (part == 6) {
    tint = vec3f(.018, .021, .028);
  } else if (part == 2) {
    // Lift around the base while the supporting fingers close.
    let along = smoothstep(.145, .237, p.z);
    let lift = 1 - fly.grip;
    let angle = .65 * lift;
    let stem = p.yz - vec2f(-.106, .145);
    let rotated = mat2x2f(cos(angle), sin(angle), -sin(angle), cos(angle)) * stem;
    p = vec3f(p.x, vec2f(-.106, .145) + rotated);
    p.z -= .068 * lift * lift;
    tint = mix(vec3f(.6, .32, .215), vec3f(.54, .235, .17), smoothstep(.21, .225, at.z));
    let diffuse = dot(normal, normalize(vec3f(-.3, .85, .43)));
    light = (.56 + .4 * smoothstep(-.45, .95, diffuse)) * mix(.68, 1., along);
    if (fly.grip == 0) { p = vec3f(0); }
  } else {
    p *= fly.flow;
    tint = vec3f(.84, .68, .28);
  }
  let position = fly_position(p, fly);
  return FlyVertex(project(position), tint * light, at.xyz, part, light);
}

@fragment
fn fragment(in: FlyVertex) -> @location(0) vec4f {
  // Match the bundled VRoid outfit in undeformed garment coordinates.
  let part = in.part;
  let p = in.local;
  let charcoal = vec3f(.024, .023, .029);
  let trim = vec3f(.105, .092, .089);
  let coral = vec3f(.76, .32, .225);
  let ivory = vec3f(.78, .71, .64);
  let accent = vec3f(.81, .145, .049);
  var fabric = charcoal;
  if (part == 1 || part == 7) {
    let x = p.x;
    let down = select(.145 - .09 * pow(x / .225, 2.) - p.z, p.y, part == 7);
    fabric = vec3f(.014, .015, .022);
    // The two halves of the harness part with the fly.
    let belt = down - .24 * x;
    let strap = down + .38 * x + .116;
    if (abs(belt) < .021 || abs(strap) < .018) {
      fabric = trim;
      if (abs(belt) > .018 && abs(strap) > .015) { fabric = charcoal; }
      if (abs(abs(x) - .084) < .018) {
        fabric = select(vec3f(.28, .255, .22), charcoal, abs(abs(x) - .084) < .011 && min(abs(belt),abs(strap)) < .012);
      }
    }
    if (part == 7 && down > .065) {
      fabric = select(coral, ivory, x > -.055 && x < .068);
      if (down < .079) { fabric = charcoal; }
    }
    if (x < -.101 && x > -.13 && down > -.075 && down < -.013) {
      fabric = select(charcoal, accent, abs(x + .115) < .006);
    }
  } else {
    return vec4f(in.color, 1);
  }
  return vec4f(fabric * (.24 + .74 * in.light), 1);
}
