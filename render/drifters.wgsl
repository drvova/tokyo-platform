// Fish and falling leaves. Each instance is a pose followed by a tint.

struct Varyings {
  @builtin(position) clip: vec4f,
  @location(0) position: vec3f,
  @location(1) normal: vec3f,
  @location(2) color: vec3f,
}

@vertex
fn leaf(@location(0) position: vec3f, @location(5) normal: vec3f, instance: Instance,
        @location(7) tint: vec3f) -> Varyings {
  let world = place(position, instance);
  return Varyings(project(world), world, turn(normal, instance), tint);
}

@vertex
fn fish(@builtin(instance_index) i: u32, @location(0) position: vec3f, @location(5) normal: vec3f,
        @location(6) shade: vec3f, instance: Instance, @location(7) tint: vec3f) -> Varyings {
  let world = place(stationSwim_0(position, f32(i), frame.time), instance);
  return Varyings(project(world), world, turn(normal, instance), tint * shade);
}

fn surface(in: Varyings, front: bool, roughness: f32) -> Surface {
  let normal = normalize(in.normal) * select(-1., 1., front);
  return Surface(in.position, normal, normal, in.color, roughness, 0, vec3f());
}

@fragment
fn leaf_surface(in: Varyings, @builtin(front_facing) front: bool) -> @location(0) vec4f {
  let optics = stationLeafOptics_0(4., vec2f(), in.color, false);
  return vec4f(shade_leaf(surface(in, front, .79), optics.x, optics.y, in.clip), 1);
}

@fragment
fn fish_surface(in: Varyings, @builtin(front_facing) front: bool) -> @location(0) vec4f {
  return vec4f(shade(surface(in, front, .35), in.clip), 1);
}
