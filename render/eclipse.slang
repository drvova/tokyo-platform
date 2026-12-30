// Seconds after impact, matching sim/timeline.odin. Eclipse packs time, disk and crossing Z.
static const float REVEAL = 2.05;
static const float COLLAPSE = 12.25;

// A surface's light as the eclipse passes: cold and dim, with a surge as the
// dark arrives and leaves.
float3 stationEclipse(float3 p,float3 n,float3 color,float3 key,float3 bounce,float3 eclipse) {
  float t = eclipse.x;
  float3 full = bounce + key;
  if (t < 0) {
    return full;
  }
  float delay = clamp((p.z - eclipse.z) * .021, -.53, .61);
  float night = smoothstep(.46, 1., t - delay) * (1 - smoothstep(COLLAPSE, COLLAPSE + .46, t + delay * .46));
  float corona = eclipse.y;
  float surge = exp(abs(t - (REVEAL + .21) - delay * .75) * -9) + exp(abs(t - COLLAPSE - delay * .39) * -7) * .84;

  float3 shade = bounce * float3(.036, .119, .211) * (.53 + corona * .62);
  float phase = sin(t * 3.04 + p.z * .23);
  shade += key * (float3(.26, .088, .028) * corona * (1 + phase * .071) + float3(.012, .035, .058));
  // Cool pools under the few tubes that keep their power, one pair every 12 m.
  float3 lamp = float3(sign(p.x) * 2.97, 3.2, floor((p.z - 4) / 12) * 12 + 10);
  float3 straight = lamp - p;
  float3 offset = float3(straight.xy, sign(straight.z) * max(0., abs(straight.z) - 1.28));
  float facing = max(0., dot(normalize(offset + .0001), n));
  shade += float3(.057, .238, .385) * facing * color * corona / (1 + dot(offset, offset) * .15);

  return lerp(full, shade, night) + surge * (key * float3(1.4, .96, .72) + color * float3(.63, .45, .26));
}

// Power left for lamps and lit signs. A third of the ceiling tubes burn on.
float3 stationElectricity(float3 position,float3 eclipse) {
  float t = eclipse.x;
  if (t < 0) {
    return float3(1);
  }
  float delay = clamp((position.z - eclipse.z) * .021, -.53, .61);
  float outage = smoothstep(.52, .596, t - delay) * (1 - smoothstep(COLLAPSE + .28, COLLAPSE + .38, t + delay * .78));
  float alive = step(1.5, frac(floor(position.z * .25) / 3.) * 3.);
  float is_tube = step(3.14, position.y) * step(position.y, 3.25);
  float3 tube = lerp(float3(.045), float3(1.1, 2.77, 3.21), alive * eclipse.y);
  return lerp(float3(1), float3(.061, .118, .18), outage) * lerp(float3(1), tube, outage * is_tube);
}
