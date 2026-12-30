// The sky renderer supplies filtered noise from the same repeating sheet.
Texture2D<float4> eddies;
SamplerState tiled;
float4 eddy(float2 at) { return eddies.SampleLevel(tiled,at/256,0); }
float cloudSample(float2 at) { return eddies.Sample(tiled,at/256).r; }

// Needs derivatives, so call it under uniform control flow.
float stationNebula(float2 start) {
  float2 p = start;
  float v = 0.;
  for (int i = 0; i < 6; i++) {
    v += cloudSample(p) * exp2(float(i) * -.8);
    p = float2(1.73*p.x+1.27*p.y,-1.27*p.x+1.73*p.y) + float2(4.7, 3.2);
  }
  return v * .457;
}

float3 stationStars(float2 at) {
  float2 tile = floor(at);
  float4 s = eddy(tile + .5);
  float2 d = frac(at) - .14 - s.xy * .72;
  float magnitude = pow(s.z, 26.) * exp(dot(d, d) * -116);
  return lerp(float3(.33, .66, 1), float3(1, .74, .57), s.w) * magnitude * 2.6;
}

// Gas in orbit. Outer rings turn more slowly, which shears it into streamers.
float3 stationPlasma(float r,float phi,float t,float strength) {
  float inner = smoothstep(1.42, 1.84, r);
  float outer = exp(max(0., r - 2.18) * -.43) * (1 - smoothstep(7., 11., r));
  float orbit = phi - t * 3.8 * pow(max(r, 1.35), -1.29);
  float2 p = float2(cos(orbit), sin(orbit));
  float jitter = eddy(p * r * 1.42 + 9).r - .5;
  float band = log(max(1., r)) + jitter * .042;
  float2 f = float2(band * 69, p.x * 4 + p.y * 3);
  float gas = eddy(f).r * .5 + eddy(f * 3.3 + float2(0, t * .38)).g * .3 + eddy(f * 8.7).b * .2;
  float edge = .67 + exp(abs(r - 1.86) * -2.6) * 2.4;
  float e = inner * outer * edge * strength * (.27 + gas * gas * 3.7);
  return lerp(float3(1, .158, .024), float3(1, .74, .4), smoothstep(.25, 3.9, e)) * e;
}

// The sky towards `ray`, darkening from `daylight`. Call it only at night.
float3 stationNightSky(float3 ray,float3 daylight,float3 sun,float t,float size,float night) {
  float3 center = normalize(sun + float3(.041, .061, .03) * size);
  float3 east = normalize(cross(center, float3(0, 1, 0)));
  float3 up = cross(east, center);
  float side = dot(ray, center);
  float2 v = float2(dot(east, ray), dot(up, ray));
  float dist = length(v);
  float radius = size * .136;
  float bend = smoothstep(0., .8, side) * radius * radius / max(.0001, dist * dist);
  float3 bent = normalize(ray - (east * v.x + up * v.y) * bend);
  float2 sky = float2(atan2(bent.z, bent.x), asin(clamp(bent.y, -1., 1.)));

  float haze = stationNebula(sky * float2(4, 7) + float2(t * .024, 0));
  float wisps = stationNebula(sky * float2(11, 24) + haze * 2);
  float3 cold = lerp(float3(.044, .129, .176), float3(.001, .004, .019), smoothstep(-.14, .56, ray.y));
  cold *= .62 + haze * .92;
  cold += float3(.017, .116, .173) * smoothstep(.43, .76, haze * .56 + wisps * .44);
  cold += (stationStars(sky * 114) + stationStars(sky * 232) * .44) * smoothstep(.07, .37, ray.y);
  cold *= .34 + size * .66;
  if (side <= 0 || size <= .003) {
    return lerp(daylight, cold, night);
  }

  // The ring's tilted plane, in units of the shadow's radius.
  float2 p = float2(.985*v.x+.173*v.y,-.173*v.x+.985*v.y) / max(radius, .0001);
  float d = max(.001, length(p));
  float rim = abs(d - 1);
  float east_glow = .93 - clamp(p.x * .51, -1., 1.) * .48;
  float cloud_light = .35 + wisps * .95 + haze * .45;
  float3 fire = float3(1, .292, .058);
  float3 color = cold;
  color += fire * cloud_light * (exp(rim * -1.91) * .35 + exp(d * -.6) * .095);
  color += float3(1, .45, .138) * .128 * exp(abs(p.y) * -4.6) * exp(abs(p.x) * -.21);

  // Inverting the distance to the shadow gives the ring's far side, squeezed
  // hardest underneath.
  bool above = p.y > 0;
  float2 far = p * (1 - 1 / (d * d)) * float2(1, (above?5.3:13.));
  float far_glow = east_glow * (above?1.21:.42);
  color += stationPlasma(length(far), atan2(abs(far.y), far.x), t, far_glow) * smoothstep(1., 1.04, d);
  color *= smoothstep(.986, 1.009, d);
  float flare = eddy((p * .054 + float2(t * .024, t * .006))*256).r;
  color += float3(1, .56, .227) * (.52 + flare) * east_glow * (exp(rim * -166) * 8.4 + exp(rim * -24) * .87);

  // The near side crosses in front of the shadow.
  float2 near = float2(p.x, (p.y + .015) * 8.7);
  float3 dust = stationPlasma(length(near), atan2(near.y, near.x), t, east_glow * 1.97);
  color = lerp(color, color * exp(dust.r * -.82) + dust, 1 - smoothstep(-.036, .022, p.y));
  color += fire * cloud_light * .077 * exp(abs(p.y + .18) * -2) * smoothstep(.8, 1.5, d);
  // A ring of light spreads as the disk appears.
  float pulse = t - 2.05;
  color += fire * exp(abs(dist - pulse * .85) * -54) * exp(max(0., pulse) * -2) * 2.3;
  return lerp(daylight, lerp(cold, color, smoothstep(0., .59, side)), night);
}

cbuffer SkyFrame { float4 sunTime; float2 diskNight; };
[shader("fragment")]
float4 singularityFragment(float3 ray:TEXCOORD0,float3 daylight:TEXCOORD1):SV_Target {
    return float4(stationNightSky(normalize(ray),daylight,sunTime.xyz,sunTime.w,diskNight.x,diskNight.y),1);
}
