// Blends each frame, drawn a fraction of a pixel aside, into the ones before it.

@group(1) @binding(2) var current: texture_2d<f32>;
@group(1) @binding(3) var history: texture_2d<f32>;

// Colors are compared as brightness and two hues, with highlights compressed so
// that a single bright pixel cannot outweigh its neighbors.
fn compress(color: vec3f) -> vec3f {
  let c = color / (1 + max(dot(color, vec3f(.2126, .7152, .0722)), 0.));
  let orange = c.r - c.b;
  let middle = c.b + orange * .5;
  let green = c.g - middle;
  return vec3f(middle + green * .5, orange, green);
}

fn expand(c: vec3f) -> vec3f {
  let middle = c.x - c.z * .5;
  let blue = middle - c.y * .5;
  let color = max(vec3f(blue + c.y, c.z + middle, blue), vec3f());
  return color / max(1 - dot(color, vec3f(.2126, .7152, .0722)), .001);
}

// Catmull-Rom filter in five taps, leaving out the faint corners.
fn remembered(at: vec2f) -> vec3f {
  let position = at * frame.viewport;
  let center = floor(position - .5) + .5;
  let f = position - center;
  let w0 = f * f - f * f * f * .5 - f * .5;
  let w1 = f * f * f * 1.5 - f * f * 2.5 + 1;
  let w3 = f * f * f * .5 - f * f * .5;
  let w2 = 1 - w0 - w1 - w3;
  let middle = w1 + w2;
  let low = (center - 1) / frame.viewport;
  let mid = (center + w2 / middle) / frame.viewport;
  let high = (center + 2) / frame.viewport;
  let weights = array(middle.x * w0.y, w0.x * middle.y, middle.x * middle.y, w3.x * middle.y, middle.x * w3.y);
  let sum = textureSampleLevel(history, clamped, vec2f(mid.x, low.y), 0).rgb * weights[0]
    + textureSampleLevel(history, clamped, vec2f(low.x, mid.y), 0).rgb * weights[1]
    + textureSampleLevel(history, clamped, mid, 0).rgb * weights[2]
    + textureSampleLevel(history, clamped, vec2f(high.x, mid.y), 0).rgb * weights[3]
    + textureSampleLevel(history, clamped, vec2f(mid.x, high.y), 0).rgb * weights[4];
  return max(sum / (weights[0] + weights[1] + weights[2] + weights[3] + weights[4]), vec3f());
}

@fragment
fn fragment(@builtin(position) at: vec4f) -> @location(0) vec4f {
  let texel = floor(at.xy);
  let color = textureLoad(current, vec2u(texel), 0).rgb;
  if (post.is_first != 0) {
    return vec4f(color, 1);
  }
  // Follow the nearest surface around, so that edges move with what is in front.
  var mean = vec3f();
  var squares = vec3f();
  var nearest = 1e9;
  var aside = vec2f();
  for (var y = -1.; y <= 1; y += 1) {
    for (var x = -1.; x <= 1; x += 1) {
      let neighbor = clamp(texel + vec2f(x, y), vec2f(), frame.viewport - 1);
      let d = distance_at(neighbor);
      if (d < nearest) {
        nearest = d;
        aside = vec2f(x, -y);
      }
      let c = compress(textureLoad(current, vec2u(neighbor), 0).rgb);
      mean += c / 9;
      squares += c * c / 9;
    }
  }
  let place = flip(at.xy / frame.viewport);
  let followed = place + aside / frame.viewport;
  let ndc = followed * 2 - 1 - post.jitter;
  let before = previous_clip(vec3f(ndc * post.half_extent * nearest, -nearest));
  let motion = followed - post.jitter * .5 - (before.xy / max(before.w, .0001) * .5 + .5);
  let source = place - motion;
  if (any(source <= vec2f()) || any(source >= vec2f(1)) || before.w <= .01) {
    return vec4f(color, 1);
  }
  // Colors that the neighborhood no longer holds would leave a trail.
  let spread = sqrt(max(squares - mean * mean, vec3f())) * 1.25;
  let past = clamp(compress(remembered(flip(source))), mean - spread, mean + spread);
  let share = mix(.08, .22, saturate(length(motion * frame.viewport) * .25));
  return vec4f(expand(mix(past, compress(color), share)), 1);
}
