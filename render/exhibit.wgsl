// What the visitor has put into the station, in its light. Follows the kernels of shapes/.

@group(1) @binding(0) var<storage, read> exhibited: array<Splat>;

fn exhibit_view() -> View {
  return View(frame.view, frame.projection, frame.viewport, .1, 0, frame.sun, 0);
}

// The splat at `index`, which is out of sight if it is below the water that reflects the scene.
fn place_splat(corner: u32, index: u32) -> Splat_Point {
  var point = splat_vertex(corner, exhibited[index], exhibit_view());
  if (exhibited[index].center.y < frame.mirror_level) {
    point.clip = vec4f(0, 0, 2, 1);
  }
  return point;
}

// Splats have no normals. Each is lit as if it were matte and leaned up and towards the eye,
// once for all of it, as many lie over each other at each pixel.
@vertex
fn splat_of_exhibit(@builtin(vertex_index) corner: u32, @location(0) index: u32) -> Splat_Point {
  var point = place_splat(corner, index);
  if (all(point.clip.xy == vec2f())) { // Out of sight.
    return point;
  }
  let splat = exhibited[index];
  let normal = normalize(normalize(frame.eye - splat.center) + vec3f(0, 1.001, 0));
  let surface = Surface(splat.center, normal, normal, point.color.rgb, 1, 0, vec3f());
  let place = vec2f(f32(index & 1023), f32(index >> 10));
  let key = sunlight(splat.center, splat.center + normal * .008, place) * saturate(dot(normal, frame.sun)) / PI;
  let gain = select(1., 1.28, frame.is_future != 0);
  let bounce = gain * probe_light(splat.center, normal) + lamplight(splat.center, normal, .5);
  let light = eclipsed(surface, Lit(surface.color * key, surface.color * bounce));
  point.color = vec4f(add_fog(light, vec4f(0, 0, 0, 1 / point.clip.w)), point.color.a);
  return point;
}

@fragment
fn splat_fragment_of_exhibit(point: Splat_Point) -> @location(0) vec4f {
  return splat_fragment(point);
}

@vertex
fn solid_splat_of_exhibit(@builtin(vertex_index) corner: u32, @location(0) index: u32) -> Splat_Point {
  return place_splat(corner, index);
}

// For the depth alone, where a splat hides most of what is behind it.
@fragment
fn solid_fragment_of_exhibit(point: Splat_Point) -> @location(0) vec4f {
  let color = splat_fragment(point);
  if (color.a < .25) {
    discard;
  }
  return color;
}

struct Exhibit_Point {
  @builtin(position) clip: vec4f,
  @location(0) normal: vec3f,
  @location(1) color: vec3f,
  @location(2) position: vec3f,
}

@vertex
fn mesh_of_exhibit(vertex: Vertex) -> Exhibit_Point {
  let point = mesh_vertex(vertex, exhibit_view());
  return Exhibit_Point(point.clip, point.normal, point.color, vertex.position);
}

@fragment
fn mesh_fragment_of_exhibit(point: Exhibit_Point) -> @location(0) vec4f {
  // Towards the eye, whichever way the triangle is wound.
  let across = cross(dpdy(point.position), dpdx(point.position));
  let facing = normalize(across) * sign(dot(across, frame.eye - point.position));
  let smoothed = normalize(point.normal);
  let normal = select(-smoothed, smoothed, dot(smoothed, facing) > 0);
  return vec4f(shade(Surface(point.position, facing, normal, point.color, .72, 0, vec3f()), point.clip), 1);
}
