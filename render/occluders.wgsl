@vertex
fn vertex(@location(0) position: vec3f) -> @builtin(position) vec4f {
  return project(position);
}

@fragment
fn fragment() {}
