// A clear bottle and the liquid in it. Each ray is followed through both in the bottle's own
// space, in meters, and then looked up in the picture of what is behind. The wall is too thin to
// bend light by itself.

@group(2) @binding(0) var behind: texture_2d<f32>;

const WATER = 1.333; // Its index of refraction.

struct Wall {
  distance: f32,
  normal: vec3f, // Outwards.
}

// Where a ray from inside leaves the bottle.
fn leave(start: vec3f, along: vec3f) -> Wall {
  const LEAST = 1e-4;
  let top = drink.rings[RINGS - 1].x;
  var wall = Wall(1., vec3f(0, sign(along.y), 0));
  if (abs(along.y) > 1e-5) {
    wall.distance = max((select(0., top, along.y > 0) - start.y) / along.y, 0.);
  }
  for (var i = 1; i < RINGS; i++) {
    let low = drink.rings[i - 1].xy;
    let high = drink.rings[i].xy;
    // A cone, whose radius changes by `slope` along Y.
    let slope = (high.y - low.y) / (high.x - low.x);
    let radius = low.y + slope * (start.y - low.x);
    let bend = slope * along.y;
    let a = dot(along.xz, along.xz) - bend * bend;
    let b = dot(start.xz, along.xz) - radius * bend;
    let c = dot(start.xz, start.xz) - radius * radius;
    let root = b * b - a * c;
    if (root < 0 || abs(a) < 1e-7) {
      continue;
    }
    for (var way = -1.; way < 2; way += 2) {
      let t = (-b + way * sqrt(root)) / a;
      let y = start.y + along.y * t;
      if (t > LEAST && t < wall.distance && y >= low.x && y <= high.x) {
        let at = start.xz + along.xz * t;
        wall = Wall(t, normalize(vec3f(at.x, -slope * length(at), at.y)));
      }
    }
  }
  return wall;
}

// What a ray that leaves the bottle meets.
fn seen(start: vec3f, along: vec3f) -> vec3f {
  const AWAY = 1.; // Most of it is far behind.
  let toward = normalize((drink.places[0] * vec4f(along, 0)).xyz);
  let around = textureSampleLevel(reflections, clamped, vec3f(-toward.x, toward.yz), 1).rgb * frame.mirror * (1 - .9 * frame.night);
  let at = project((drink.places[0] * vec4f(start, 1)).xyz + toward * AWAY);
  if (at.w <= 0 || is_reflection()) {
    return around;
  }
  let uv = vec2f(at.x, -at.y) / at.w * .5 + .5;
  let edge = min(min(uv.x, uv.y), min(1 - uv.x, 1 - uv.y));
  return mix(around, textureSampleLevel(behind, clamped, uv, 0).rgb, smoothstep(0., .06, edge));
}

fn fresnel(cosine: f32) -> f32 {
  return .02 + .98 * pow(1 - saturate(cosine), 5.);
}

@fragment
fn bottle(in: Varyings, @builtin(front_facing) is_front: bool) -> @location(0) vec4f {
  const PLASTIC = .97; // What is left of light after two walls.
  let facing = select(-1., 1., is_front);
  let normal = normalize(in.normal) * facing;
  let eye = (drink.to_drink * vec4f(frame.eye, 1)).xyz;
  let up = drink.surface.xyz;

  var at = in.on_drink;
  var along = normalize(at - eye);
  var is_wet = above_liquid(at) < 0;
  var crossed = 0.; // Meters of liquid.
  var through = 1.;
  var added = vec3f();
  if (is_front) {
    if (is_wet) {
      along = refract(along, normalize(in.normal_on_drink), 1 / WATER);
    }
  } else if (is_wet && dot(along, up) < 0) {
    // In through the mouth, and through the surface before it got here.
    at -= along * (above_liquid(at) / dot(along, up));
    along = refract(along, up, 1 / WATER);
  }
  for (var i = 0; i < 4; i++) {
    let wall = leave(at, along);
    let climb = dot(along, up);
    let surface = -above_liquid(at) / select(climb, 1e-6, abs(climb) < 1e-6);
    let meets_surface = surface > 1e-4 && surface < wall.distance;
    let step = select(wall.distance, surface, meets_surface);
    at += along * step;
    crossed += select(0., step, is_wet);
    if (meets_surface) {
      let inwards = up * -sign(climb);
      let bent = refract(along, inwards, select(1 / WATER, WATER, is_wet));
      if (dot(bent, bent) == 0) {
        along = reflect(along, inwards); // A mirror from below.
        continue;
      }
      if (!is_wet) {
        let mirrored = fresnel(-dot(along, inwards));
        added += through * mirrored * seen(at, reflect(along, inwards));
        through *= 1 - mirrored;
      }
      along = bent;
      is_wet = !is_wet;
      continue;
    }
    if (is_wet) {
      let bent = refract(along, -wall.normal, WATER);
      if (dot(bent, bent) == 0 && i < 3) {
        along = reflect(along, -wall.normal);
        continue;
      }
      along = select(bent, along, dot(bent, bent) == 0);
    }
    break;
  }

  // After Beer and Lambert, for a color that is known all across the bottle.
  let widths = crossed / (2 * drink.rings[5].y);
  let left = pow(max(drink.clear, vec3f(1e-4)), vec3f(widths));
  let scattered = 1 - pow(max(1 - drink.cloud, 1e-4), widths);
  let passed = (seen(at, along) * through * left + added) * PLASTIC * (1 - scattered);
  let nv = dot(normal, normalize(frame.eye - in.position));
  let s = Surface(in.position, normal, normal, drink.color * scattered, .07, 0, vec3f());
  let light = sheltered(s, in.clip);
  if (in.position.y < frame.mirror_level) {
    discard;
  }
  var color = eclipsed(s, light) + s.color * tray_lamp(normal) + passed * (1 - fresnel(nv));
  if (drink.age > 0) {
    // Scratched and yellowed, with dust and moss on it.
    let w = weather(in.on_drink, in.normal_on_drink, in.position.y - drink.places[0][3].y);
    let film = Surface(in.position, normal, normal, mix(mix(vec3f(.34, .31, .2), vec3f(.1, .075, .045), w.dirty) * (.5 + w.grain), w.moss, w.grown), .8, 0, vec3f());
    color = mix(color * vec3f(.9, .84, .62), eclipsed(film, sheltered(film, in.clip)), max(.35 + .45 * w.dirty, w.grown));
  }
  return vec4f(add_fog(color, in.position), 1);
}
