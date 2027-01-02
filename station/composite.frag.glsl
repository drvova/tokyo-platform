// All screen coordinates here start at the lower left. The scene projection has
// depthRange maps the shared near and far planes to WebGL clip coordinates.
in vec2 uv;
layout(location=0) out vec4 pixel;
layout(location=1) out vec4 info;
uniform float density,fall;
uniform highp sampler2D sceneDepth;
uniform highp sampler2D dry,mirror,puddles,erosion,banks,waves,shafts,avatarDepthOrBloom;
uniform highp samplerCube reflectionCube;
uniform bool planar;
uniform mat4 sunMatrix;
uniform mat4 camera,previousClipMatrix;
uniform vec3 sun,eye,fogColor;
uniform vec2 scale,levels,puddleShare,depthRange;
uniform vec4 footsteps[6];
uniform float time,light,night,elapsed,walking;
uniform highp sampler3D cubes;
uniform vec3 power,eyes,neck;
uniform int stage,bloomLevel;
uniform vec2 eclipse;
uniform highp sampler2D occlusion,currentFrame,history;
uniform vec2 jitter;
uniform vec3 train;
uniform bool firstFrame,linearFrames;

ivec2 depthTexel(vec2 place){
  // Half-size pixels lie on texel boundaries. Match WebGPU's top-left tie break.
  ivec2 size=textureSize(sceneDepth,0);
  ivec2 at=ivec2(floor(vec2(place.x,1.-place.y)*vec2(size)+.001));
  return clamp(at,ivec2(0),size-1);
}
float distanceAtTexel(ivec2 at){
  vec2 data=texelFetch(sceneDepth,at,0).rg;
  if(linearFrames&&data.x>0.)return data.x+data.y;
  float z=linearFrames?1.:data.x;
  return depthRange.y/(depthRange.x-(2.*z-1.));
}
float distanceAt(vec2 place){return distanceAtTexel(depthTexel(place));}
float resolveDepth_0(vec2 place,vec2 offset){
  ivec2 size=textureSize(sceneDepth,0);
  return distanceAtTexel(clamp(depthTexel(place)+ivec2(offset.x,-offset.y),ivec2(0),size-1));
}
float screenDistance_0(vec2 place){return distanceAt(place);}
vec3 previousClip(vec3 p){
  vec3 world=(camera*vec4(p,1)).xyz;
  if(!summer&&abs(world.x-train.x)<1.55&&world.y>-.9&&world.y<3.99&&world.z<train.y&&world.z>train.y-240.)world.z-=train.z*elapsed;
  return (previousClipMatrix*vec4(world,1)).xyw;
}
vec3 sight(vec2 place){
  return mat3(camera)*vec3((place*2.-1.)*(1./scale),-1);
}
vec2 project(vec3 ray){
  vec3 view=ray*mat3(camera);
  return .5+.5*view.xy*scale/max(-view.z,.001);
}
vec3 decode(vec3 encoded){
  return encoded/max(1.-encoded,vec3(.005));
}
vec3 frameLight(vec3 sampleColor){
  return linearFrames?sampleColor:decode(sampleColor);
}
float visible(vec3 p,float bias){
  vec3 q=(sunMatrix*vec4(p,1.)).xyz;
  float open=summer?stationCloud_0(p,sun,time):stationTrainShadow_0(p,sun,train.y);
  return compareShadow_0(q.xy*vec2(.5,-.5)+.5,q.z+bias)*open;
}
vec3 viewPoint(vec2 place){
  return vec3((place*2.-1.)*(1./scale),-1)*distanceAt(place);
}
float bounceDepth_0(vec2 at){return distanceAt(at);}
vec3 bounceRead_0(vec2 at){return frameLight(texelFetch(dry,depthTexel(at),0).rgb);}
vec4 cubeRead_0(vec3 at,float level){return textureLod(cubes,at,level);}
vec3 bounceSky_0(vec3 p,vec3 n){return probeLight(p,n);}
vec3 bounceLight_0(vec3 p,vec3 n){
  float facing=max(dot(n,sun),0.);
  float lit=facing>0.?visible(p,.000013)*playerShadow(avatarDepthOrBloom,p):0.;
  return probeLight(p,n)+power*facing*lit*(1.-night)/3.14159265;
}
vec3 stationFollow_0(vec3 p,vec3 toward,vec3 start,vec3 dir,vec3 face,
                     float offset,vec2 projection,vec2 trainRange,float gain);

vec3 unpackBounce(vec3 encoded){
  if(linearFrames)return encoded;
  vec3 delta=encoded-128./255.;
  return delta/max(.49-abs(delta),vec3(.01));
}
float stationRemember_0(float away,float age);
vec2 stationRecall_0(float code);
float stationBounceAge_0(vec2 known,float depth);
vec2 historyAt(ivec2 at){
  if(linearFrames)return stationRecall_0(texelFetch(occlusion,at,0).a);
  vec2 data=texelFetch(shafts,at,0).gb;
  return vec2(data.x*data.x*40.,round(data.y*7.));
}
vec4 openness(vec2 uv){
  info=vec4(1,1,0,1);
  vec2 size=vec2(textureSize(sceneDepth,0));
  vec3 p=viewPoint(uv);
  if(linearFrames)info.g=-p.z;
  if(-p.z>90.||(!linearFrames&&-p.z>40.))
    return linearFrames?vec4(0,0,0,stationRemember_0(-p.z,0.)):vec4(vec3(128./255.),1);
  vec3 normal=stationViewNormal_0(uv,p,size,1./scale);
  float noise=stationPixelNoise_0(gl_FragCoord.xy);
  float blocked=stationBlocked_0(uv,p,normal,noise,size,1./scale);
  vec3 position=(camera*vec4(p,1)).xyz;
  vec3 bounce=vec3(0);
  float age=0.;
  if(abs(position.x)<7.6&&abs(position.z)<55.5&&position.y>-.95&&position.y<4.8){
    vec3 n=normalize(mat3(camera)*normal);
    vec2 seed=vec2(noise,stationPixelNoise_0(gl_FragCoord.yx+vec2(47,17)));
    vec3 prior=vec3(0);
    if(!firstFrame){
      vec3 before=previousClip(p);
      vec2 at=.5+.5*before.xy/max(.0001,before.z);
      if(before.z>.01&&all(lessThan(abs(at-.5),vec2(.5)))){
        vec2 known=historyAt(ivec2(at*vec2(textureSize(occlusion,0))));
        age=stationBounceAge_0(known,before.z);
        if(age>0.){
          prior=unpackBounce(textureLod(occlusion,at,0.).rgb);
        }
      }
    }
    int rays=age<2.?6:2;
    vec3 start=position+n*.375;
    for(int i=0;i<rays;i++){
      float number=mod(floor(time*60.),64.)*6.+float(i);
      vec4 ray=stationBounceRay_0(n,seed,number);
      vec3 dir=ray.xyz;
      vec3 toward=dir*mat3(camera);
      vec2 interval=summer?vec2(0):stationTrainRange_0(start,dir,train.y);
      bounce+=stationFollow_0(p+normal*(.004-p.z*.002),toward,start,dir,
        stationEntered_0(dir),ray.w,scale,interval,summer?1.28:1.);
    }
    bounce=mix(prior,bounce/float(rays)-bakedLight(position,n),1./(1.+age*2.2));
  }
  float open=-p.z>40.?1.:stationOpen_0(blocked,stationSoften_0(position,eyes,neck,.85,.78));
  if(linearFrames){
    info=vec4(open,-p.z,0,1);
    return vec4(bounce,stationRemember_0(-p.z,age));
  }
  info=vec4(open,sqrt(-p.z/40.),age/7.,1);
  return vec4(128./255.+.49*bounce/(1.+abs(bounce)),1);
}
vec3 enlarge(highp sampler2D smallMap,vec2 place,float away,bool air){
  ivec2 size=textureSize(smallMap,0);
  vec2 f=place*vec2(size)-.5;
  vec3 sum=vec3(0);
  float weights=0.;
  for(int i=0;i<4;i++){
    vec2 corner=vec2(i&1,i>>1);
    ivec2 at=clamp(ivec2(floor(f)+corner),ivec2(0),size-1);
    vec4 value=texelFetch(smallMap,at,0);
    vec2 share=mix(1.-fract(f),fract(f),corner);
    float depth=linearFrames?value.a:value.a*value.a*800.;
    float weight=air?stationDepthWeight_0(depth,away,share,.5,.004,120.):
      stationDepthWeight_0(linearFrames?value.g:value.g*value.g*40.,away,share,.15,.002,180.);
    sum+=(air?frameLight(value.rgb):value.rgb)*weight;
    weights+=weight;
  }
  return sum/max(weights,1e-12);
}
vec3 relight(vec2 place){
  ivec2 texel=depthTexel(place);
  vec4 scene=texelFetch(dry,texel,0);
  vec3 color=frameLight(scene.rgb);
  float away=distanceAt(place);
  if(away>(linearFrames?90.:40.))return color;
  vec2 size=vec2(textureSize(occlusion,0));
  vec2 middle=floor(place*size);
  float age=historyAt(ivec2(middle)).y;
  float stride=1.+(7.-age)*.3;
  float slope=max(fwidth(away)*2.,away*.012);
  vec3 sum=vec3(0);
  float total=0.;
  for(int y=-2;y<=2;y++)for(int x=-2;x<=2;x++){
    vec2 at=(clamp(middle+round(vec2(x,y)*stride),vec2(0),size-1.)+.5)/size;
    float gap=(distanceAt(at)-away)/(slope*stride);
    float weight=stationBlurWeight_0(gap,vec2(x,y));
    sum+=unpackBounce(textureLod(occlusion,at,0.).rgb)*weight;
    total+=weight;
  }
  vec3 clear=stationAir_0(sight(place)*away,eye.y,sun,density,fall).xyz;
  vec3 albedo=linearFrames?stationUnpackDiffuse_0(scene.a):texelFetch(currentFrame,texel,0).rgb;
  return stationRelight_0(color,albedo,sum/max(total,.001),clear,night);
}
vec3 shaded(highp sampler2D map,vec2 place,float away,vec3 color){
  if(away>40.||dot(color,vec3(.33))>=1.)return color;
  return stationOccluded_0(color,enlarge(map,place,away,false).r,true);
}

// Temporal sampling uses the same top-left texels and pixel centres as WebGPU.
ivec2 temporalTexel(ivec2 at){
  return ivec2(at.x,textureSize(sceneDepth,0).y-1-at.y);
}
vec3 currentRead_0(ivec2 at){
  return frameLight(texelFetch(currentFrame,temporalTexel(at),0).rgb);
}
float temporalDepth_0(ivec2 at){
  return distanceAtTexel(at);
}
vec3 historyRead_0(vec2 at){
  return frameLight(textureLod(history,vec2(at.x,1.-at.y),0.).rgb);
}
vec3 beforeClip_0(vec3 p){
  return previousClip(p);
}
vec3 stationResolve_0(vec2 pixel,vec2 extent,vec2 halfView,vec2 shift,bool reset);
vec3 temporal(){
  vec2 size=vec2(textureSize(sceneDepth,0));
  vec2 pixel=vec2(gl_FragCoord.x,size.y-gl_FragCoord.y);
  return stationResolve_0(pixel,size,1./scale,jitter,firstFrame);
}

vec3 waveRead_0(vec2 at){return textureLod(waves,at,0.).rgb;}
vec3 footRead_0(int i){return footsteps[i].xyz;}
float bankRead_0(vec2 at){return textureLod(banks,at,0.).r;}
float stainRead_0(vec2 at){return textureLod(erosion,at,0.).r;}
float waterLight_0(vec3 point){
  // Unit 13 carries avatar depth until the bloom pyramid is built.
  return visible(point,0.)*playerShadow(avatarDepthOrBloom,point);
}
vec3 skyRead_0(vec3 dir,float level){return frameLight(textureLod(reflectionCube,vec3(-dir.x,dir.yz),level).rgb);}
vec3 mirrorRead_0(vec2 at,bool deep){
  return frameLight(deep?textureLod(mirror,at,0.).rgb:textureLod(puddles,at,0.).rgb);
}
vec3 dryRead_0(vec2 at){return frameLight(textureLod(dry,at,0.).rgb);}
vec3 bedRead_0(vec2 at,float away){return shaded(shafts,at,away,dryRead_0(at));}
vec4 stationFlood_0(vec2 at,vec2 extent,vec2 halfView,vec2 shift,vec3 r,vec3 u,vec3 b,vec3 viewer,
                    vec2 heights,float seconds,vec3 key,vec3 haze,bool flatMirror,vec2 size,vec2 share);

vec3 glare(vec2 place){
  vec2 at=project(sun);
  float open=stationSunVisibility_0(at,dot(sun,-camera[2].xyz));
  return stationGlare_0(place,at,scale.y/scale.x,open);
}

vec3 meterRead_0(vec2 at){return frameLight(textureLod(currentFrame,vec2(at.x,1.-at.y),0.).rgb);}
vec2 stationMeter_0(float elapsed);
vec4 metered(){
  vec2 reading=stationMeter_0(elapsed);
  float exposure=stationExposure_0(reading.x,summer,night);
  return vec4(vec3(linearFrames?exposure:exposure*.5),reading.y);
}

vec3 glowRead_0(vec2 at,float level){return textureLod(avatarDepthOrBloom,at,level).rgb;}
vec3 filmRead_0(vec2 place){return frameLight(textureLod(history,place,0.).rgb);}
float filmDepth_0(vec2 place){return distanceAt(place);}
vec3 bloomRead_0(vec2 at){
  if(bloomLevel==0)return frameLight(textureLod(history,at,0.).rgb);
  return textureLod(avatarDepthOrBloom,at,float(bloomLevel-1)).rgb*(linearFrames?1.:8.31);
}
vec3 stationBloom_0(vec2 at,vec2 size,bool first);
void main(){
  if(stage==1){
    pixel=metered();
    gl_FragDepth=1.;
    return;
  }
  if(stage==2){
    vec2 size=vec2(textureSize(history,0));
    if(bloomLevel>0)size=vec2(textureSize(avatarDepthOrBloom,bloomLevel-1));
    vec3 bright=stationBloom_0(uv,size,bloomLevel==0);
    pixel=vec4(linearFrames?bright:bright/8.31,1);
    gl_FragDepth=1.;
    return;
  }
  // Derive pixel centers in the same top-left frame used by the depth and water passes.
  vec2 extent=vec2(textureSize(sceneDepth,0));
  if(stage==3)extent=ceil(extent/4.);
  if(stage==4)extent=ceil(extent/2.);
  vec2 center=vec2(gl_FragCoord.x,extent.y-gl_FragCoord.y);
  vec2 placeUV=vec2(center.x/extent.x,1.-center.y/extent.y);
  vec3 delta=sight(placeUV)*distanceAt(placeUV);
  if(stage==3){
    vec3 ray=normalize(delta);
    float reach=min(39.,length(delta));
    vec3 origin=(sunMatrix*vec4(eye,1)).xyz*vec3(.5,-.5,1)+vec3(.5,.5,0);
    vec3 stride=mat3(sunMatrix)*ray*vec3(.5,-.5,1)*reach/32.;
    vec3 air=stationShafts_0(origin,stride,gl_FragCoord.xy,reach,dot(ray,sun),summer);
    if(summer)air*=stationCloud_0(eye+ray*reach*.5,sun,time);
    float depth=distanceAt(placeUV);
    pixel=linearFrames?vec4(air,depth):vec4(air/(1.+air),sqrt(depth/800.));
    gl_FragDepth=1.;
    return;
  }
  if(stage==4){
    pixel=openness(placeUV);
    gl_FragDepth=1.;
    return;
  }
  if(stage==5||stage==6||stage==7){
    vec3 resolved;
    if(stage==5)resolved=relight(placeUV);
    else if(stage==6)resolved=temporal();
    else resolved=stationFlood_0(center,extent,1./scale,jitter,camera[0].xyz,camera[1].xyz,camera[2].xyz,eye,levels,time,sun,fogColor,
      planar,vec2(textureSize(mirror,0)),puddleShare).rgb;
    pixel=vec4(linearFrames?resolved:resolved/(1.+resolved),1);
    gl_FragDepth=1.;
    return;
  }
  // Apply the lens before sharpening, without resampling the graded canvas.
  vec2 lens=placeUV*2.-1.;
  vec2 source=dot(sun,-camera[2].xyz)>.04?clamp(project(sun),vec2(-.3),vec2(1.3)):vec2(.5);
  vec4 effect=stationLens_0(lens,source,scale.y/scale.x,eclipse.x,eclipse.y);
  vec2 place=effect.xy;
  vec2 size=vec2(textureSize(history,0));
  vec3 color=stationFocus_0(lens,source,effect,walking,size);
  if(!firstFrame){
    float depth=distanceAt(place);
    color=stationShutter_0(place,color,depth,previousClip(viewPoint(place)),elapsed,size);
  }
  if(!summer)color=shaded(occlusion,place,distanceAt(place),color);
  vec3 air=enlarge(shafts,place,distanceAt(place),true);
  vec3 glow=stationGlow_0(place);
  color+=stationFilmLight_0(glow*(linearFrames?1.:8.31),air,glare(place),summer,night,eclipse.y,effect.z,normalize(sight(place)),sun);
  float exposure=textureLod(mirror,vec2(.5),0.).r*(linearFrames?1.:2.);
  vec4 tone=stationGrade_0(color*light*exposure,dot(lens,lens),summer);
  float grain=stationGrain_0(gl_FragCoord.xy,time,summer,tone.w);
  pixel=vec4(stationEncode_0(tone.rgb)+grain,1);
  gl_FragDepth=.5+.5*(depthRange.x-depthRange.y/distanceAt(place));
}
