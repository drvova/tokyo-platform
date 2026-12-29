@group(3) @binding(0) var<uniform> garment: FlyPose;

// Keep the source UVs and MToon material. Ease the rest-pose front onto
// the Baku fly profile, leaving the harness raised above the fabric.
@vertex
fn shorts(@location(0) at: vec4f, @location(1) normal: vec3f, @location(2) uv: vec2f) -> Varyings {
  // Roll the top of the waistband towards the camera so the viewer
  // sees the outside of the trousers instead of looking into a hollow mesh.
  let x = -at.x * 1.36;
  let above = max(0., at.y - .96);
  let y = min(0., at.y - .96) * 1.7 + above * .48;
  let front = smoothstep(.005, .066, at.z);
  let fit = front * (1 - smoothstep(.165, .31, -y));
  let depth = .145 - .5 * y;
  let seam = .095 + min(0., y) * .142;
  // Keep the raised belt below the teeth and fingertips at the seam.
  let near_pull = (1 - smoothstep(.045, .105, abs(x))) * (1 - smoothstep(0., .035, above));
  let contour = mix(at.z - seam, clamp(at.z - seam, -.006, .003), near_pull);
  let z = mix(at.z, depth + contour - .006, fit) - above * 2.45;
  let spread = fit * (1 - smoothstep(0., .036, above));
  let offset = -at.w * spread * fly_spread(x, y, garment.travel);
  let position = fly_position(vec3f(x + offset, y, z), garment);
  let facing = garment.forward;
  let n = normal.z * facing + normal.x * vec2f(facing.y, -facing.x);
  let world_normal = normalize(vec3f(n.x, normal.y + mix(.5, 3., smoothstep(0., .03, above)) * fit * normal.z, n.y));
  return Varyings(project(position), position, world_normal, uv);
}
