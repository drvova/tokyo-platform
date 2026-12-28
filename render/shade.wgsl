// The shade of a drink that is left somewhere, on what it stands or lies on. The shadow map of the
// station is too coarse for something this small, and drawn only once.

struct Shade_Corner {
  @builtin(position) clip: vec4f,
  @location(0) position: vec3f,
}

const DRINK_RADIUS = .032; // As in vending.odin.

fn drink_axis() -> vec3f {
  return drink.places[0][1].xyz;
}

fn drink_lies() -> bool {
  return drink_axis().y < .5;
}

fn floor_normal() -> vec3f {
  return select(drink_axis(), vec3f(0, 1, 0), drink_lies());
}

// How far it can reach.
fn shade_size() -> f32 {
  return select(.2, .55, drink.places[0][3].y < .1);
}

@vertex
fn shade_corner(@builtin(vertex_index) i: u32) -> Shade_Corner {
  const LIFT = .0015;
  let normal = floor_normal();
  let foot = drink.places[0][3].xyz;
  let size = shade_size();
  let corner = vec2f(vec2u(i % 2, u32(i == 2 || i == 3 || i == 5))) * 2 - 1;
  let across = normalize(cross(normal, vec3f(0, 0, 1)));
  var at = foot + normal * (LIFT - select(0., DRINK_RADIUS, drink_lies()));
  at += size * (corner.x * across + corner.y * cross(across, normal));
  // It is drawn that much nearer, over what curves up.
  let nearer = select(.06, .002, foot.y < .1);
  return Shade_Corner(project(at + nearer * normalize(frame.eye - at)), at);
}

@fragment
fn contact_shade(in: Shade_Corner) -> @location(0) vec4f {
  let normal = floor_normal();
  let foot = drink.places[0][3].xyz;
  let axis = drink_axis();
  let height = drink.mouth.w;

  // Next to it, less of the sky is seen.
  let offset = in.position - foot;
  let nearest = axis * clamp(dot(offset, axis), 0., height);
  let gap = max(length(offset - nearest) - DRINK_RADIUS * .8, 0.);
  let hidden = .7 * exp(-gap / .022);

  // How close the way to the sun gets to its axis.
  let b = dot(frame.sun, axis);
  let along = clamp((dot(offset, axis) - b * dot(offset, frame.sun)) / max(1 - b * b, 1e-4), 0., height);
  let way = max(dot(axis * along - offset, frame.sun), 0.);
  let miss = length(offset + frame.sun * way - axis * along);
  let soft = .003 + way * SUN_RADIUS * 2;
  let fade = 1 - smoothstep(.55, 1., length(offset) / shade_size());
  let covered = .85 * fade * (1 - smoothstep(DRINK_RADIUS - soft, DRINK_RADIUS + soft, miss));

  let sun = luminance_of(sunlight(in.position, in.position + normal * .008, in.clip.xy)) * saturate(dot(normal, frame.sun)) / PI;
  let sky = luminance_of(probe_light(in.position, normal));
  let left = (sky * (1 - hidden) + sun * (1 - covered)) / max(sky + sun, 1e-4);
  return vec4f(0, 0, 0, 1 - left);
}

fn luminance_of(color: vec3f) -> f32 {
  return dot(color, vec3f(.2126, .7152, .0722));
}
