// Untextured paint and metal, weathered by grime projected from world axes.
// The train carries its grime along.

@group(1) @binding(0) var abrasions: texture_2d<f32>;
@group(1) @binding(1) var scans: texture_2d_array<f32>;

struct Varyings {
  @builtin(position) clip: vec4f,
  @location(0) position: vec3f,
  @location(1) normal: vec3f,
  @location(2) color: vec3f,
  @location(3) finish: vec2f, // Roughness, metalness.
  @location(4) glow: f32,
  @location(5) @interpolate(flat) scan: u32,
}

// Moves the button that the player presses.
fn pressed(position: vec3f) -> vec3f {
  const DEEP = .03;
  let away = abs(position - frame.button);
  let is_button = away.x < DEEP && all(away.zy * frame.button_per < vec2f(1));
  return position - vec3f(select(0., frame.button_travel, is_button), 0, 0);
}

fn painted(position: vec3f, normal_metalness: vec4f, color_roughness: vec4f, glow: f32) -> Varyings {
  let world = pressed(position + placement.origin);
  return Varyings(project(world), world, normal_metalness.xyz, color_roughness.rgb,
    vec2f(color_roughness.a, normal_metalness.w), max(glow, 0), u32(max(-glow, 0) + .5));
}

@vertex
fn vertex(@location(0) position: vec3f, @location(5) normal_metalness: vec4f,
          @location(6) color_roughness: vec4f, @location(7) glow: f32) -> Varyings {
  return painted(position, normal_metalness, color_roughness, glow);
}

@vertex
fn stud(@location(0) position: vec3f, instance: Instance, @location(5) normal_metalness: vec4f,
        @location(6) color_roughness: vec4f, @location(7) glow: f32) -> Varyings {
  return painted(place(position, instance), vec4f(turn(normal_metalness.xyz, instance), normal_metalness.w),
    color_roughness, glow);
}

// What is under a clear coat, and the coat's own sharp reflections. `strength` is how much of the
// surface has one.
fn coated(s: Surface, sun: vec3f, strength: f32) -> Lit {
  const GLOSS = .2;
  var light = reflected(s, sun);
  if (strength > 0) {
    let to_eye = normalize(frame.eye - s.position);
    let normal = s.geometry_normal;
    let half_way = normalize(to_eye + frame.sun);
    let nv = saturate(dot(normal, to_eye));
    let nl = saturate(dot(normal, frame.sun));
    let fresnel = strength * (DIELECTRIC + (1 - DIELECTRIC) * pow(1 - nv, 5.));
    let glint = strength * (DIELECTRIC + (1 - DIELECTRIC) * pow(1 - saturate(dot(to_eye, half_way)), 5.));
    let shine = reflected_light(to_eye, normal, GLOSS) * (1 - .8 * concourse(s.position))
      * seen_shine(s.position, reflect(-to_eye, normal), 1);
    light.key = light.key * (1 - fresnel) + sun * nl * glint * specular_lobe(GLOSS, nl, nv, saturate(dot(normal, half_way)));
    light.bounce = light.bounce * (1 - fresnel) + shine * fresnel;
  }
  return light;
}

@fragment
fn hide() {}

@fragment
fn fragment(in: Varyings, @builtin(front_facing) front: bool) -> @location(0) vec4f {
  let normal = normalize(in.normal) * select(-1., 1., front);
  let plain = Surface(in.position, normal, normal, in.color, in.finish.x, in.finish.y, vec3f());
  let is_enamel = in.scan > SCAN_LAST_METAL && in.scan <= SCAN_LAST_ENAMEL;
  let is_plastic = in.scan <= SCAN_LAST_METAL && in.finish.y <= .2;
  // Coats of paint fill bark and rock until little of them shows.
  let is_filled = in.scan > SCAN_LAST_ENAMEL && in.scan <= SCAN_LAST_MINERAL;
  // Steel that hands and cloths keep smooth shows fine scratches, and rough iron all of its wear.
  let is_smooth = in.scan <= SCAN_LAST_METAL && in.finish.x < .5;
  let wear = select(select(select(1., .5, is_enamel || is_plastic), .3, is_smooth), .2, is_filled);
  let varies = varied(in.position - placement.origin, f32(in.scan));
  let s = scanned(plain, in.position - placement.origin, in.scan, select(wear, 1., frame.is_future != 0), varies);
  if (frame.is_future != 0) {
    let old = ruined(s, RUINED);
    return seen_surface(shade(old, in.clip), old, in.clip);
  }
  let facing = abs(normal);
  let along = in.position.z - placement.origin.z;
  let wall = select(in.position.xy, vec2f(along, in.position.y), facing.x > .7);
  let at = select(wall, vec2f(in.position.x, along), facing.y > .62);
  let fine = textureSample(asphalt, repeating, at * .78).g;
  let stains = textureSample(asphalt, repeating, at * vec2f(.21, .094)).g * varies.depth;
  let cracks = textureSample(abrasions, repeating, at * .4).r;

  var color = s.color;
  var roughness = s.roughness;
  let metalness = in.finish.y;
  // Lamps and lit panels stay clean.
  if (in.glow == 0) {
    let splash = 1 - smoothstep(.018, .51, abs(in.position.y));
    let patina = clamp(.86 + min(.31, fine) * .84 + (stains - .11) * .66, .54, 1.23);
    // The station is looked after. What is coated wipes clean and does not rust.
    let bare = smoothstep(.46, .7, in.finish.x);
    let pitting = smoothstep(.21, .52, fine * 1.2 + stains * .3) * bare * .6;
    color *= mix(1, patina * (.74 + cracks * .26), .45 + .55 * bare);
    color *= 1 - splash * (.14 + stains * .46);
    color = mix(color, vec3f(.106, .056, .027), pitting * .4 * (1 - metalness * .6));
    roughness = clamp(roughness + pitting * .25 + (1 - cracks) * .22, .08, .98);
  }
  let worn = Surface(in.position, normal, s.normal, color, roughness, metalness, in.color * in.glow);
  // Plastic and lacquered steel, but not bare metal.
  let coat = (1 - smoothstep(.3, .4, metalness)) * (1 - smoothstep(.42, .52, in.finish.x)) * f32(in.glow == 0);
  let sun = sunlight(worn.position, worn.position + normal * .008, in.clip.xy);
  return seen_surface(leaving(worn, coated(worn, sun, coat)), worn, in.clip);
}
