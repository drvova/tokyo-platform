// Floods the tracks, the hollows of the paving and the concourse in 2126, over the drawn scene. Every
// pixel also takes its ambient occlusion here, wet or dry, so that it is seen through
// the water rather than laid over it. Alpha keeps the distance to the surface.

@group(1) @binding(2) var dry: texture_2d<f32>;
@group(1) @binding(3) var occlusion: texture_2d<f32>;
@group(1) @binding(4) var waves: texture_2d<f32>;
@group(1) @binding(5) var<uniform> footsteps: array<vec4f, 6>; // Where in x and z, then when.
@group(1) @binding(6) var mirrors: texture_2d_array<f32>; // The tracks' or the concourse's, then the paving's.

// Match water.odin.
const TRACK_LEVEL = -.5;
const PUDDLE_LEVEL = .008;
const HALL_LEVEL = -4.55;
const EXTINCTION = vec3f(.66, .28, .19);

fn place_of(v: vec3f) -> vec2f {
  return v.xy * .5 / post.half_extent / max(-v.z, .001) + .5;
}

fn is_lit(position: vec3f) -> f32 {
  let clip = (sun_projection * vec4f(position, 1)).xyz;
  return textureSampleCompareLevel(shadow_map, shadow_sampler, vec2f(clip.x, -clip.y) * .5 + .5, clip.z)
    * avatar_shadow(position) * cloud_shade(position);
}

// How far the surface seen where `p` lands on the screen is in front of it.
fn gap(p: vec3f) -> f32 {
  let place = p.xy * .5 / post.half_extent / -p.z + .5;
  return -distance_at(floor(flip(place) * frame.viewport)) - p.z;
}

// What a reflected ray from `origin` meets on the screen, as its place and how far to
// trust it. Follows 40 ever longer steps, then narrows down the one that went behind.
fn trace(origin: vec3f, direction: vec3f) -> vec3f {
  var last = 0.;
  var was_in_front = true;
  for (var i = 1; i <= 40; i++) {
    let j = f32(i);
    let t = .018 + j * (.042 + j * (.011 + j * .00062));
    let p = origin + direction * t;
    var place = p.xy * .5 / post.half_extent / max(-p.z, .05) + .5;
    if (p.z >= -.05 || any(place < vec2f()) || any(place > vec2f(1))) {
      break;
    }
    var behind = gap(p);
    if (was_in_front && behind >= 0) {
      var low = last;
      var high = t;
      for (var k = 0; k < 5; k++) {
        let middle = (low + high) * .5;
        let q = origin + direction * middle;
        let d = gap(q);
        if (d >= 0) {
          high = middle;
          behind = d;
          place = q.xy * .5 / post.half_extent / -q.z + .5;
        } else {
          low = middle;
        }
      }
      let thickness = .04 - (origin.z + direction.z * high) * .012;
      if (behind < thickness) {
        let border = min(place, 1 - place);
        return vec3f(place, smoothstep(.003, .054, min(border.x, border.y)) * (1 - smoothstep(thickness * .24, thickness, behind)));
      }
    }
    was_in_front = behind < 0;
    last = t;
  }
  return vec3f();
}

// The scene on the screen where the ray meets it, or else the station's reflections. In the
// concourse that is its dim ceiling, as the sky is out of sight.
fn mirrored(origin: vec3f, direction: vec3f, is_hall: bool) -> vec3f {
  const CEILING = vec3f(.03, .046, .044);
  var hit = vec3f();
  if (direction.y > 0) {
    hit = trace(origin, (vec4f(direction, 0) * post.camera).xyz);
  }
  let seen_there = textureSampleLevel(dry, clamped, flip(hit.xy), 0).rgb;
  let around = textureSampleLevel(reflections, clamped, vec3f(-direction.x, direction.yz), .95).rgb;
  return mix(select(around, CEILING, is_hall), seen_there, hit.z);
}

// The scene in the mirror of that level where the camera would see `direction`, turned
// upside down. As the mirror is flat, that is as good as following the ray.
fn mirrored_flat(direction: vec3f, is_first: bool) -> vec3f {
  let size = vec2f(textureDimensions(mirrors));
  let used = size * select(frame.mirror_share, vec2f(1), is_first);
  let camera = mat3x3f(post.camera[0].xyz, post.camera[1].xyz, post.camera[2].xyz);
  // The image is upside down as well, so its rows run upwards.
  let at = clamp(place_of((direction * vec3f(1, -1, 1)) * camera) * used, vec2f(.5), used - .5);
  return textureSampleLevel(mirrors, clamped, at / size, select(1, 0, is_first), 0).rgb;
}

// Whether something is at the bottom of the concourse, which matches model/concourse.odin.
fn in_hall(p: vec3f) -> bool {
  return p.y < HALL_LEVEL && p.x > -5.7 && p.x < 3.8 && p.z > -38.5 && p.z < -20;
}

// Share of the water at `at`, on the level of the tracks or of the paving.
fn wetness(at: vec2f, bottom: vec3f, is_flooded: bool) -> f32 {
  let place = abs(at);
  let depth = puddle_margin(at);
  if (is_flooded) {
    // Nobody sees them from the stairs.
    return f32(frame.eye.y > TRACK_LEVEL && place.x < 8.35 && place.y < 177 && (place.x > 4.25 || place.y > 54));
  }
  let is_paving = bottom.y < PUDDLE_LEVEL && bottom.y > -.014 && place.x < 4.25 && place.y < 54;
  return select(0., smoothstep(-.018, .026, depth), is_paving);
}

@fragment
fn fragment(@builtin(position) at: vec4f) -> @location(0) vec4f {
  let place = flip(at.xy / frame.viewport);
  let p = seen(place);
  let camera = mat3x3f(post.camera[0].xyz, post.camera[1].xyz, post.camera[2].xyz);
  let delta = camera * p;
  let bottom = frame.eye + delta;
  let is_hall = in_hall(bottom);
  let is_flooded = bottom.y < TRACK_LEVEL && !is_hall;
  let level = select(select(PUDDLE_LEVEL, TRACK_LEVEL, is_flooded), HALL_LEVEL, is_hall);
  // Where the line of sight enters the water, as a share of the way to the bottom.
  let share = (level - frame.eye.y) / min(delta.y, -.0001);
  let hit = frame.eye + delta * share;
  let wet = select(wetness(hit.xz, bottom, is_flooded), 1., is_hall);
  let is_deep = is_flooded || is_hall;
  if (wet <= 0) {
    return vec4f(occluded(occlusion, place, -p.z, dry_at(place)), max(1., -p.z));
  }

  let ray = normalize(delta);
  let range = distance(frame.eye, hit);
  let slope = water_slope(hit.xz, is_flooded) * (1 - smoothstep(6., 25., range) * .83);
  let normal = normalize(vec3f(slope.x, 1, slope.y));
  let bent = refract(ray, normal, .751);
  var seen_through = place;
  var bed_p = p;
  var bed = bottom;
  if (is_deep) {
    // Aiming at a level bed keeps a rail from splitting where the depth jumps.
    let aim = hit + bent * (select(.69, .16, is_hall) / max(-bent.y, .3)) - frame.eye;
    let there = mix(place, place_of(aim * camera), .24) + slope * .116;
    let candidate = seen(there);
    let world = frame.eye + camera * candidate;
    if (all(there > vec2f(.001)) && all(there < vec2f(.999)) && world.y < level && abs(world.x) <= 8.36) {
      seen_through = there;
      bed_p = candidate;
      bed = world;
    }
  }
  let base = occluded(occlusion, seen_through, -bed_p.z, dry_at(seen_through));

  let reflected_ray = reflect(ray, normal);
  var reflection: vec3f;
  if (frame.uses_mirrors != 0 && (!is_hall || frame.eye.y < 0)) {
    reflection = mirrored_flat(reflected_ray, is_deep);
  } else {
    reflection = mirrored(p * share, reflected_ray, is_hall);
  }
  let fresnel = .024 + pow(1 - saturate(dot(normal, -ray)), 4.7) * .957;
  let sun = is_lit(hit + vec3f(0, .019, 0));
  var color: vec3f;
  if (is_deep) {
    // Gathered light multiplies the bed's own color, so it does not bleach it.
    let depth = clamp(level - bed.y, 0., 2.);
    let gathered = min(2.6, caustic(bed.xz + frame.sun.xz * depth * .72) * 1.43);
    let shimmer = gathered * is_lit(bed + vec3f(0, .045, 0)) * smoothstep(0., .34, depth);
    let clear = exp(-EXTINCTION * depth / max(-bent.y, .3));
    let tint = textureSampleLevel(erosion, tiled, hit.xz * .123, 0).r;
    let cloudy = mix(vec3f(.009, .153, .205), vec3f(.016, .47, .54), sun)
      * mix(vec3f(.86, 1.17, .83), vec3f(.81, .82, 1.17), tint);
    let below = base * (.93 + shimmer) * clear + cloudy * (1 - clear) * (.74 + shimmer * .49);
    color = mix(below, reflection * vec3f(.88, .99, 1.04), min(.94, .047 + fresnel * .86));
  } else {
    let film = mix(base * vec3f(.53, .59, .61), reflection, min(.96, .25 + fresnel * .95));
    color = mix(base, film, wet);
  }
  let glint = max(dot(reflected_ray, frame.sun), 0.);
  color += vec3f(1, .99, .91) * sun * wet * (pow(glint, 1860.) * 17 + pow(glint, 140.) * .67);
  color = mix(color, frame.fog_color, 1 - exp(range * range * -.000045));
  return vec4f(color, max(1., -p.z * share));
}

fn dry_at(place: vec2f) -> vec3f {
  return textureSampleLevel(dry, clamped, flip(place), 0).rgb;
}
