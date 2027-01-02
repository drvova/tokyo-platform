// Plants from far away, each `voxels.Cell` of them a square that faces the eye. It is as large
// as the leaves in the cell, half of which are seen edge on.

struct Varyings {
  @builtin(position) clip: vec4f,
  @location(0) position: vec3f,
  @location(1) @interpolate(flat) normal: vec3f,
  @location(2) @interpolate(flat) color: vec3f,
}

@vertex
fn vertex(@builtin(vertex_index) i: u32, @location(0) position: vec3f, @location(1) color_side: vec4f,
          @location(2) normal: vec4f) -> Varyings {
  // The rows of the view are the camera's axes in the world.
  let across = vec3f(frame.view[0].x, frame.view[1].x, frame.view[2].x);
  let up = vec3f(frame.view[0].y, frame.view[1].y, frame.view[2].y);
  let world = stationPlantCell_0(position, color_side.a, i, across, up);
  return Varyings(project(world), world, normal.xyz, color_side.rgb);
}

@fragment
fn fragment(in: Varyings) -> @location(0) vec4f {
  let normal = normalize(in.normal);
  let s = leaf_finish(Surface(in.position, normal, normal, in.color, 0, 0, vec3f()), 0., false, true);
  let optics = stationLeafOptics_0(0., vec2f(), in.color, true);
  return seen_surface(shade_leaf(s, optics.x, optics.y, in.clip), s, in.clip);
}
