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
const HALL_LEVEL = -4.55;

fn place_of(v: vec3f) -> vec2f {
  return v.xy * .5 / post.half_extent / max(-v.z, .001) + .5;
}

fn is_lit(position: vec3f) -> f32 {
  let clip = (sun_projection * vec4f(position, 1)).xyz;
  return textureSampleCompareLevel(shadow_map, shadow_sampler, vec2f(clip.x, -clip.y) * .5 + .5, clip.z)
    * avatar_shadow(position) * cloud_shade(position);
}

fn screenDistance_0(place: vec2f) -> f32 {
  return distance_at(floor(flip(place) * frame.viewport));
}

// The scene on the screen where the ray meets it, or else the station's reflections. In the
// concourse that is its dim ceiling, as the sky is out of sight.
fn mirrored(origin: vec3f, direction: vec3f, is_hall: bool) -> vec3f {
  var hit = vec3f();
  if (direction.y > 0) {
    hit = stationTrace_0(origin, (vec4f(direction, 0) * post.camera).xyz, 1 / post.half_extent);
  }
  let seen_there = textureSampleLevel(dry, clamped, flip(hit.xy), 0).rgb;
  let around = textureSampleLevel(reflections, clamped, vec3f(-direction.x, direction.yz), .95).rgb;
  return stationReflected_0(around, seen_there, hit.z, is_hall);
}

// The scene in the mirror of that level where the camera would see `direction`, turned
// upside down. As the mirror is flat, that is as good as following the ray.
fn mirrored_flat(direction: vec3f, is_first: bool) -> vec3f {
  let size = vec2f(textureDimensions(mirrors));
  let used = select(frame.mirror_share, vec2f(1), is_first);
  let camera = mat3x3f(post.camera[0].xyz, post.camera[1].xyz, post.camera[2].xyz);
  // The image is upside down as well, so its rows run upwards.
  let uv = stationMirrorUV_0(place_of((direction * vec3f(1, -1, 1)) * camera), size, used);
  return textureSampleLevel(mirrors, clamped, uv, select(1, 0, is_first), 0).rgb;
}

@fragment
fn fragment(@builtin(position) at: vec4f) -> @location(0) vec4f {
  let place = flip(at.xy / frame.viewport);
  let p = seen(place);
  let camera = mat3x3f(post.camera[0].xyz, post.camera[1].xyz, post.camera[2].xyz);
  let delta = camera * p;
  let bottom = frame.eye + delta;
  let crossing = stationCrossing_0(frame.eye, delta, vec2f(TRACK_LEVEL, HALL_LEVEL));
  let level = crossing.x;
  let share = crossing.y;
  let is_flooded = crossing.z > 0;
  let is_hall = crossing.w > 0;
  let hit = frame.eye + delta * share;
  let wet = stationWet_0(crossing, hit.xz, frame.eye.y, bottom.y, puddle_margin(hit.xz));
  let is_deep = is_flooded || is_hall;
  if (wet <= 0) {
    return vec4f(occluded(occlusion, place, -p.z, dry_at(place)), max(1., -p.z));
  }

  let ray = normalize(delta);
  let range = distance(frame.eye, hit);
  let normal = stationWaterNormal_0(water_slope(hit.xz, is_flooded), range);
  let slope = normal.xz / normal.y;
  let bent = stationBend_0(ray, normal, is_hall);
  var seen_through = place;
  var bed_p = p;
  var bed = bottom;
  if (is_deep) {
    // Aiming at a level bed keeps a rail from splitting where the depth jumps.
    let aim = hit + bent - frame.eye;
    let there = stationThrough_0(place, place_of(aim * camera), slope);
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
  let sun = is_lit(hit + vec3f(0, .019, 0));
  var below = base;
  if (is_deep) {
    // Gathered light multiplies the bed's own color, so it does not bleach it.
    let depth = clamp(level - bed.y, 0., 2.);
    let gathered = min(2.6, caustic(bed.xz + frame.sun.xz * depth * .72) * 1.43);
    let lit = gathered * is_lit(bed + vec3f(0, .045, 0));
    let tint = textureSampleLevel(erosion, tiled, hit.xz * .123, 0).r;
    below = stationBed_0(base, depth, bent, lit, sun, tint);
  }
  let color = stationWater_0(below, reflection, ray, normal, frame.sun, sun, wet, is_deep, range, frame.fog_color);
  return vec4f(color, max(1., -p.z * share));
}

fn dry_at(place: vec2f) -> vec3f {
  return textureSampleLevel(dry, clamped, flip(place), 0).rgb;
}
