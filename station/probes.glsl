uniform highp sampler3D probes;
uniform bool summer;
vec3 probeLight(vec3 p,vec3 n){
  vec4 sky=stationAmbient_0(p,n,summer);
  if(sky.w>=1.)return sky.xyz;
  vec3 at=stationProbeCell_0(p,n);
  vec3 axis=(stationProbeFace_0(n)+at.x)/6.;
  return stationProbe_0(sky,n,
    textureLod(probes,vec3(axis.x,at.yz),0.).rgb,
    textureLod(probes,vec3(axis.y,at.yz),0.).rgb,
    textureLod(probes,vec3(axis.z,at.yz),0.).rgb);
}
vec3 bakedLight(vec3 p,vec3 n){
  return probeLight(p,n)*(summer?1.28:1.);
}
