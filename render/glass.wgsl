// The mirror on the wall that is in view. It follows station.wgsl.

struct Pane {
  low: vec3f,
  high: vec3f,
}
@group(1) @binding(0) var<uniform> pane: Pane;
@group(1) @binding(1) var behind: texture_2d<f32>; // The scene from there, mirrored from left to right.

struct Seen {
  @builtin(position) clip: vec4f,
  @location(0) position: vec3f,
}

@vertex
fn vertex(@builtin(vertex_index) index: u32) -> Seen {
  let corners = array(vec2f(0, 0), vec2f(1, 0), vec2f(0, 1), vec2f(0, 1), vec2f(1, 0), vec2f(1, 1));
  let position = vec3f(pane.low.x, mix(pane.low.yz, pane.high.yz, corners[index]));
  return Seen(project(position), position);
}

@fragment
fn fragment(in: Seen) -> @location(0) vec4f {
  const SILVER = vec3f(.87, .91, .89);
  let place = in.clip.xy / frame.viewport;
  var color = textureSampleLevel(behind, clamped, vec2f(1 - place.x, place.y), 0).rgb * SILVER;
  if (frame.is_future != 0) {
    // A century eats the silver from the edges, and dust settles on what is left.
    let stain = textureSample(erosion, tiled, in.position.zy * .61).rg;
    let grain = textureSample(erosion, tiled, in.position.zy * 3.7).r;
    let edge = min(in.position.yz - pane.low.yz, pane.high.yz - in.position.yz);
    let bare = smoothstep(.12, -.04, min(edge.x, edge.y) - (stain.r - .4) * .3 - (grain - .5) * .05);
    let light = lamplight(in.position, vec3f(0, 1, 0), .5) + probe_light(in.position, vec3f(0, 1, 0));
    color = mix(mix(color * .6, vec3f(.16, .15, .11) * light, .2 + .4 * stain.g), vec3f(.05, .045, .035) * light, bare);
  }
  return vec4f(color, pack_color(vec3f(), in.clip.xy));
}
