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
  // The snout is at z = .5. The beat runs back from it and grows towards the tail.
  let back = saturate(.46 - position.z);
  let beat = frame.time * (7.4 + fract(f32(i) * .732) * 3.7) + f32(i) * 1.798;
  let swing = (.014 + back * back * .158) * sin(beat - back * 4.6);
  let world = place(position + vec3f(swing, 0, 0), instance);
  return Varyings(project(world), world, turn(normal, instance), tint * shade);
}

fn surface(in: Varyings, front: bool, roughness: f32) -> Surface {
  let normal = normalize(in.normal) * select(-1., 1., front);
  return Surface(in.position, normal, normal, in.color, roughness, 0, vec3f());
}

@fragment
fn leaf_surface(in: Varyings, @builtin(front_facing) front: bool) -> @location(0) vec4f {
  return vec4f(shade_leaf(surface(in, front, .79), .86, 1, in.clip), 1);
}

@fragment
fn fish_surface(in: Varyings, @builtin(front_facing) front: bool) -> @location(0) vec4f {
  return vec4f(shade(surface(in, front, .35), in.clip), 1);
}
