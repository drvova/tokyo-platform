uniform highp sampler3D probes;
uniform bool summer;
vec3 bakedLight(vec3 p, vec3 n){
  float outside=smoothstep(6.4,8.,abs(p.x))+smoothstep(51.,56.,abs(p.z))
    +smoothstep(3.9,5.,p.y)+smoothstep(.3,1.8,-p.y);
  vec3 sky=mix(vec3(.125,.098,.082),vec3(.48,.57,.73),n.y*.5+.5);
  float inside=stationInside_0(p);
  sky=mix(sky,summer?vec3(.07,.1,.094):vec3(.185,.18,.165),inside);
  vec3 cell=clamp((p+n*.185-vec3(-7.75,-.75,-55.75))/.5,vec3(0),vec3(31,11,223));
  vec3 at=(cell+.5)/vec3(32,12,224);
  vec3 face=vec3(1,3,5)-step(vec3(0),n);
  vec3 w=n*n;
  vec3 bounce=textureLod(probes,vec3((at.x+face.x)/6.,at.yz),0.).rgb*w.x
    +textureLod(probes,vec3((at.x+face.y)/6.,at.yz),0.).rgb*w.y
    +textureLod(probes,vec3((at.x+face.z)/6.,at.yz),0.).rgb*w.z;
  return mix(bounce,sky,min(1.,outside))*(summer?1.28:1.);
}
