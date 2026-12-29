// The water that runs in the toilets, thin enough to see through. It follows station.wgsl.

const JET = 0u;
const POOL = 1u;
const BOWL = 2u;
const SHEET = 3u;

struct Water {
  at: vec3f,
  shape: u32,
  size: vec3f,
  flow: f32, // Its sign is the way along X that the fixture faces.
}
@group(1) @binding(0) var<uniform> waters: array<Water, 48>;

struct Running {
  @builtin(position) clip: vec4f,
  @location(0) position: vec3f,
  @location(1) normal: vec3f,
  @location(2) at: vec2f, // Around or across, and along the flow, from 0 to 1.
  @location(3) @interpolate(flat) index: u32,
}

@vertex
fn vertex(@builtin(vertex_index) index: u32, @builtin(instance_index) which: u32) -> Running {
  const AROUND = 24u;
  const ALONG = 6.;
  let corners = array(vec2u(0, 0), vec2u(1, 0), vec2u(0, 1), vec2u(0, 1), vec2u(1, 0), vec2u(1, 1));
  let cell = index / 6;
  let corner = corners[index % 6];
  let at = vec2f(vec2u(cell % AROUND, cell / AROUND) + corner) / vec2f(f32(AROUND), ALONG);
  let water = waters[which];
  let flow = abs(water.flow);
  let angle = at.x * 2 * PI;
  let ring = vec2f(cos(angle), sin(angle));
  // Across, up, and out of the wall.
  var p: vec3f;
  var n: vec3f;
  switch water.shape {
    case JET: {
      // It narrows as it falls, and wavers more the farther down it is.
      let radius = water.size.x * flow * (1 - .3 * at.y) * (1 + .1 * sin(at.y * 21 - frame.time * 31 + angle * 2));
      let waver = .0016 * at.y * vec2f(sin(frame.time * 13), cos(frame.time * 17));
      p = vec3f(ring.x * radius + waver.x, -at.y * water.size.y, ring.y * radius + waver.y);
      n = vec3f(ring.x, 0, ring.y);
    }
    case POOL: {
      let out = at.y * (.6 + .4 * flow);
      let ripple = sin(at.y * 19 - frame.time * 17) * .0015 * flow * (1 - at.y);
      p = vec3f(ring.x * water.size.x * out, ripple, ring.y * water.size.z * out);
      n = vec3f(0, 1, 0);
    }
    case BOWL: {
      let narrowing = mix(1., .56, at.y);
      p = vec3f(ring.x * water.size.x, 0, ring.y * water.size.z) * narrowing - vec3f(0, at.y * water.size.y, 0);
      n = normalize(vec3f(-ring.x, .5, -ring.y));
    }
    default: {
      p = vec3f((at.x * 2 - 1) * water.size.x * (.75 + .25 * at.y), -at.y * water.size.y * min(1., flow * 1.5), 0);
      n = vec3f(0, 0, 1);
    }
  }
  // As `restroom.place` turns it.
  let out = sign(water.flow);
  let position = water.at + vec3f(out * p.z, p.y, -out * p.x);
  return Running(project(position), position, vec3f(out * n.z, n.y, -out * n.x), at, which);
}

@fragment
fn fragment(in: Running) -> @location(0) vec4f {
  let water = waters[in.index];
  let flow = abs(water.flow);
  // Streaks run with the water, and round and round in a pool. Whole turns keep the seam closed.
  var along = vec2f(in.at.x * 3, in.at.y * .5 - frame.time * 1.7);
  if (water.shape == POOL) {
    along = vec2f(in.at.x * 2 + in.at.y * .8 - frame.time * .9, in.at.y * .5);
  } else if (water.shape == BOWL) {
    along = vec2f(in.at.x * 4 + in.at.y * .5 - frame.time * .35, in.at.y * .22 - frame.time * .8);
  }
  let streak = textureSampleLevel(erosion, tiled, along, 1).r;
  let grain = textureSampleLevel(erosion, tiled, along * 2 + .37, 1).g;
  if (is_reflection() && is_cut(in.position)) {
    discard;
  }

  let to_eye = normalize(frame.eye - in.position);
  let tilt = vec3f(streak - .5, 0, grain - .5) * select(.9, .35, water.shape == JET);
  var normal = normalize(in.normal + tilt);
  normal = select(-normal, normal, dot(normal, to_eye) > 0);
  let fresnel = .02 + .98 * pow(1 - saturate(dot(normal, to_eye)), 5.);
  // Air is whipped into it where it lands: around the foot of a jet, and all over a flush.
  let landing = select(0., 1 - smoothstep(.1, .55, in.at.y), water.shape == POOL);
  let churn = select(0., .3, water.shape == BOWL || water.shape == SHEET);
  let foam = saturate(smoothstep(.3, .62, streak * .6 + grain * .4) * .8 + landing * (.35 + grain) + churn) * flow;
  let light = lamplight(in.position, normal, .6) + probe_light(in.position, normal);
  let shine = lampshine(Surface(in.position, in.normal, normal, vec3f(), .16, 0, vec3f()), to_eye, vec3f(.02), .16);
  let color = light * mix(vec3f(.42, .6, .66), vec3f(1.15), foam) + shine * 4;

  var cover = saturate(.34 + .6 * foam + .6 * fresnel) * flow;
  switch water.shape {
    case POOL: { cover *= 1 - smoothstep(.75, 1., in.at.y); }
    case SHEET: { cover *= smoothstep(0., .14, in.at.x) * smoothstep(1., .86, in.at.x) * smoothstep(0., .08, in.at.y) * (.35 + streak); }
    case BOWL: { cover *= smoothstep(0., .1, in.at.y) * (.4 + streak); }
    default: {}
  }
  return vec4f(color, saturate(cover));
}
