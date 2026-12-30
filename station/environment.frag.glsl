precision highp float;
precision highp sampler3D;
precision highp sampler2DShadow;
in vec3 world, direction, albedo;
in vec2 st;
uniform sampler2D picture;
uniform sampler3D probes;
uniform sampler2DShadow shadow;
uniform mat4 sunMatrix;
uniform vec3 sun, power, eye, fogColor, glow;
uniform float density, fall, light, night;
uniform bool summer, skyPass;
uniform vec4 tint;
in vec3 finish;
uniform vec2 viewport;
uniform int tile;
uniform bool water, reflectionPass;
uniform float clipHeight;
uniform sampler2D mirror;
uniform float time;
uniform sampler2D panorama,moss;
uniform vec4 lamps[72];
out vec4 pixel;

vec3 probeLight(vec3 p, vec3 n){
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
  vec3 result=mix(bounce,sky,min(1.,outside))*(summer?1.28:1.);
  if(inside>0.){
    for(int i=0;i<72;i+=3){
      vec4 start=lamps[i],end=lamps[i+1];
      if(start.w==0.)break;
      vec3 line=end.xyz-start.xyz;
      vec3 delta=start.xyz+line*clamp(dot(p-start.xyz,line)/max(dot(line,line),.00001),0.,1.)-p;
      vec3 color=lamps[i+2].rgb*(summer?vec3(.75,1.25,1.55)*end.w:vec3(1));
      result+=color*inside*max(0.,dot(normalize(delta),n))*stationFalloff_0(start.w,delta);
    }
  }
  return result;
}

float visibility(vec3 p, vec3 n){
  vec3 q=(sunMatrix*vec4(p+n*.016,1)).xyz;
  if(any(greaterThan(abs(q.xy),vec2(1))))return 1.;
  q.xy=q.xy*.5+.5;
  q.z=1.-q.z-.000075;
  // Interpolate comparisons explicitly for drivers without filtered depth textures.
  vec2 size=vec2(textureSize(shadow,0));
  vec2 location=q.xy*size-.5;
  vec2 phase=fract(location);
  vec2 origin=(floor(location)+.5)/size;
  float visible=0.;
  for(int y=-1;y<=1;y++){
    for(int x=-1;x<=1;x++){
      vec2 offset=vec2(x,y);
      vec2 weight=1.-abs(offset-phase)*.5;
      visible+=weight.x*weight.y*texture(shadow,vec3(origin+offset/size,q.z));
    }
  }
  return visible/((2.-phase.x*.5)*(2.-phase.y*.5));
}

vec3 expose(vec3 color){
  vec2 lens=2.*gl_FragCoord.xy/viewport-1.;
  vec3 tone=stationGrade_0(color*light,dot(lens,lens),summer).xyz;
  return pow(tone,vec3(1./2.2));
}

vec3 skyColor(vec3 ray){
  vec2 uv=stationPanorama_0(ray,sun,summer);
  return stationSky_0(ray,sun,textureLod(panorama,uv,0.).rgb,summer);
}

void main(){
  if(skyPass){
    pixel=vec4(expose(skyColor(normalize(direction))),1);
    return;
  }
  if(reflectionPass&&world.y<clipHeight)discard;
  if(water){
    vec2 wave=sin(world.xz*vec2(8.,16.)+time)+cos(world.zx*13.-time*.7);
    vec3 n=normalize(vec3(wave.x*.03,1.,wave.y*.02));
    vec3 ray=normalize(world-eye);
    float reflection=pow(1.-clamp(-dot(n,ray),0.,1.),5.);
    vec3 reflected=texture(mirror,gl_FragCoord.xy/viewport+wave*.008).rgb;
    vec3 pool=world.y< -1.?vec3(.015,.046,.053):vec3(.012,.094,.074);
    pixel=vec4(mix(expose(pool),reflected,.24+.52*reflection),tint.a);
    return;
  }
  vec4 tex=texture(picture,st);
  if(tex.a<.35)discard;
  vec3 n=normalize(direction)*(gl_FrontFacing?1.:-1.);
  vec3 path=world-eye;
  vec3 color=albedo*tint.rgb*pow(tex.rgb,vec3(2.2));
  float wet=0.;
  if(tile!=0){
    vec2 grid=world.xz/(tile==1?vec2(.295,.59):vec2(.32,.45));
    vec2 width=min(fwidth(grid),vec2(.28));
    vec2 gap=.5-abs(fract(grid)-.5);
    vec2 grout=1.-smoothstep(vec2(.003,.001)-width*.5,vec2(.009,.005)+width*.5,gap);
    color*=1.-.60*max(grout.x,grout.y);
    if(summer){
      vec3 growth=texture(moss,world.xz*.32).rgb;
      float cover=smoothstep(.105,.39,growth.g-growth.r*.5);
      wet=.35*(1.-smoothstep(.22,.38,texture(moss,world.xz*.13).g));
      color=mix(color,pow(growth,vec3(2.2)),cover*.87);
      color*=vec3(.62,.73,.68);
    }
  }
  if(summer&&finish.z==0.){
    vec2 patina=abs(n.y)>.6?world.xz:vec2(world.x+world.z,world.y);
    float damp=texture(moss,patina*.24).g;
    color*=mix(vec3(1),vec3(.43,.67,.34),smoothstep(.2,.68,damp)*.8);
  }
  vec3 incoming=power*visibility(world,n)*(1.-night);
  vec3 f0=mix(vec3(.04),color,finish.y);
  vec3 direct=stationDirect_0(n,-normalize(path),sun,incoming,color*(1.-finish.y),f0,clamp(finish.x,.22,1.),vec2(.8,.05));
  vec3 lit=direct+color*(probeLight(world,n)*(1.-.45*finish.y)+finish.z);
  vec4 air=stationAir_0(path,eye.y,sun,density,fall);
  if(!summer)lit+=color*vec3(.078,.044,.018);
  vec3 radiance=mix(fogColor+glow*air.w,lit,air.xyz);
  float halo=pow(max(0.,dot(normalize(path),sun)),12.);
  if(!summer)radiance+=vec3(.105,.058,.026)*halo*(1.-night);
  vec3 result=expose(radiance);
  if(wet>0.&&!reflectionPass){
    vec3 reflected=textureLod(mirror,gl_FragCoord.xy/viewport,0.).rgb;
    result=mix(result,reflected,wet);
  }
  pixel=vec4(result,tex.a*tint.a);
}
