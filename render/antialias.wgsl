// Blends each frame, drawn a fraction of a pixel aside, into the ones before it.

@group(1) @binding(2) var current: texture_2d<f32>;
@group(1) @binding(3) var history: texture_2d<f32>;

fn currentRead_0(at: vec2i) -> vec3f {
  return textureLoad(current, at, 0).rgb;
}

fn temporalDepth_0(at: vec2i) -> f32 {
  return distance_at(vec2f(at));
}

fn historyRead_0(uv: vec2f) -> vec3f {
  return textureSampleLevel(history, clamped, uv, 0).rgb;
}

fn beforeClip_0(p: vec3f) -> vec3f {
  return previous_clip(p).xyw;
}

@fragment
fn fragment(@builtin(position) at: vec4f) -> @location(0) vec4f {
  return vec4f(stationResolve_0(at.xy, frame.viewport, post.half_extent, post.jitter, post.is_first != 0), 1);
}
