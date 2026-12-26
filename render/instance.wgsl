// Per-instance transform, by columns.
struct Instance {
  @location(1) x: vec4f,
  @location(2) y: vec4f,
  @location(3) z: vec4f,
  @location(4) origin: vec4f,
}

fn place(position: vec3f, i: Instance) -> vec3f {
  return (mat4x4f(i.x, i.y, i.z, i.origin) * vec4f(position, 1)).xyz;
}

// Dividing by the squared scale keeps normals upright under stretching.
fn turn(normal: vec3f, i: Instance) -> vec3f {
  let scale = vec3f(dot(i.x, i.x), dot(i.y, i.y), dot(i.z, i.z));
  return normalize(mat3x3f(i.x.xyz, i.y.xyz, i.z.xyz) * (normal / scale));
}

