precision highp float;
precision highp sampler3D;
in vec3 world, direction, albedo;
in vec2 st;
uniform sampler2D tiles;
uniform highp sampler2DArray scans;
uniform vec3 offset,right,up,forward;
flat in float scan;
flat in int distant;
uniform highp samplerCube reflectionCube;
uniform sampler2D normalMap,roughMap,marks;
uniform sampler2D erosion,banks,dfgTable;
uniform float wear;
uniform highp sampler2D avatarDepth;
uniform bool painted;
uniform mat4 sunMatrix;
uniform vec3 sun, power, eye, fogColor, glow;
uniform float density, fall, night;
uniform bool skyPass;
uniform vec4 tint;
in vec3 finish;
uniform vec2 viewport;
uniform int tile;
uniform bool reflectionPass,linearFrames,isTrain;
uniform float mirrorStrength,trainNose;
uniform vec3 eclipse;
uniform float plant,cutoff,time,strength,slides;
uniform bool transparent;
uniform bool crown,steel,measured;
uniform float clipHeight;
uniform sampler2D panorama;
uniform highp sampler2DArray groundMaps,terrain;
uniform bool compressedTerrain;
vec4 scattered(highp sampler2DArray map,float layer,vec2 at,vec2 span){
  float index=stationNoise_0(at*.33)*8.;
  vec4 shifts=stationPatches_0(index);
  float share=smoothstep(.42,.58,fract(index));
  vec2 across=dFdx(at)*span,along=dFdy(at)*span;
  vec4 value=vec4(0);
  if(share<1.)value+=(1.-share)*textureGrad(map,vec3(at*span+shifts.xy,layer),across,along);
  if(share>0.)value+=share*textureGrad(map,vec3(at*span+shifts.zw,layer),across,along);
  return value;
}
vec3 reflected(vec3 dir,float lod){
  vec3 c=textureLod(reflectionCube,dir,lod).rgb;
  return linearFrames?c:c/max(1.-c,vec3(.005));
}
uniform vec4 lamps[72];
layout(location=0) out vec4 pixel;
layout(location=1) out vec4 diffuse;

float seenShine(vec3 p,vec3 toward,float rough){
  if(stationLocalShine_0(p,rough)==0.)return 1.;
  const vec3 luma=vec3(.2126,.7152,.0722);
  return stationSpecularOpen_0(dot(probeLight(p,toward),luma),dot(reflected(toward,5.),luma),rough);
}

float visibility(vec3 p, vec3 n){
  if(dot(n,sun)<=0.)return 0.;
  vec3 q=(sunMatrix*vec4(p+n*.008,1)).xyz;
  mat3 axes=transpose(mat3(sunMatrix));
  vec2 pixel=vec2(gl_FragCoord.x,viewport.y-gl_FragCoord.y);
  float train=summer||isTrain?1.:stationTrainShadow_0(p,sun,trainNose);
  return train*playerShadow(avatarDepth,p)*stationShadow_0(q,n,axes[0],axes[1],axes[2],vec2(textureSize(shadow,0)),pixel,-1.);
}

// Use the same radiance encoding for dry surfaces, planar reflections and the cube.
vec3 encode(vec3 color){
  return linearFrames?min(color,vec3(128)):color/(1.+color);
}

vec3 skyColor(vec3 ray){
  vec2 uv=stationPanorama_0(ray,sun,summer);
  vec3 sky=stationSky_0(ray,sun,textureLod(panorama,uv,0.).rgb,summer);
  if(!summer&&night>0.)sky=stationNightSky_0(ray,sky,sun,eclipse.x,eclipse.y,night);
  return sky;
}

vec4 seeded(vec2 cell){
  return fract(stationScramble_0(cell+2026.)*vec4(.9999,57.31,911.7,7919.3));
}
vec2 sculptAt(vec2 grid,vec2 dx,vec2 dy){
  vec4 own=seeded(floor(grid));
  float pick=floor(own.x*16.);
  vec2 corner=vec2(mod(pick,4.),floor(pick/4.));
  vec2 turn=sign(own.yz-.5);
  vec2 at=(corner+(fract(grid)-.5)*turn+.5)*.25;
  return textureGrad(tiles,at,dx*turn*.25,dy*turn*.25).rg*vec2(mix(.94,1.,own.w),1);
}
float heightAt(vec2 uv,vec2 dx,vec2 dy,float layer,int channel,vec4 shifts,float share){
  float a=0.,b=0.;
  if(share<1.)a=textureGrad(scans,vec3(uv+shifts.xy,layer),dx,dy)[channel];
  if(share>0.)b=textureGrad(scans,vec3(uv+shifts.zw,layer),dx,dy)[channel];
  return mix(a,b,share);
}
float reliefRead_0(vec2 uv,vec2 dx,vec2 dy,vec3 selector,vec4 shifts){
  if(selector.x<0.)return sculptAt(uv,dx,dy).x;
  return heightAt(uv,dx,dy,selector.x,int(selector.y),shifts,selector.z);
}
vec3 stationTileDepth_0(vec2 ground,vec2 tile,vec2 dx,vec2 dy,vec3 toEye,vec3 sun,bool reflected);
vec3 stationScanDepth_0(vec2 uv,vec2 dx,vec2 dy,vec3 toEye,vec3 sun,float depth,float nearView,
                        bool sculpted,vec3 selector,vec4 shifts);
float scanned(vec3 varies,inout vec3 color,inout vec3 n,inout float roughness){
  vec3 at=world-offset;
  bool flatFace=abs(n.y)>.62;
  vec3 right=abs(n.x)>.7&&!flatFace?vec3(0,0,1):vec3(1,0,0);
  vec3 up=flatFace?vec3(0,0,1):vec3(0,1,0);
  vec2 uv=vec2(dot(at,right),dot(at,up))/1.4;
  vec2 dx=dFdx(uv),dy=dFdy(uv);
  vec4 shifts=vec4(seeded(vec2(varies.x,scan)).xy,seeded(vec2(varies.x+1.,scan)).xy);
  float share=varies.y;
  float kind=summer&&scan>=107.&&scan<=108.?scan+2.:scan;
  float layer=floor((kind-1.)*.5);
  int channel=int(kind-1.)%2;
  float nearView=reflectionPass?0.:1.-smoothstep(.0025,.01,min(length(dx),length(dy))*1.4);
  float strength=(painted?stationWear_0(scan,finish.x,finish.y,summer):.8)*varies.z;
  float depth=stationDepth_0(strength,nearView,stationRelief_0(kind),finish.y);
  vec3 toEye=normalize(eye-world);
  vec3 hit=stationScanDepth_0(uv,dx,dy,
    vec3(dot(toEye,right),dot(toEye,up),dot(toEye,n)),
    vec3(dot(sun,right),dot(sun,up),dot(sun,n)),depth,nearView,kind>=105.,
    vec3(layer,float(channel),share),shifts);
  uv=hit.xy;
  vec3 heights,fine=vec3(.5);
  for(int i=0;i<3;i++){
    vec2 stepUV=vec2(i==1?1.:0.,i==2?1.:0.)/384.;
    heights[i]=heightAt(uv+stepUV,dx,dy,layer,channel,shifts,share);
    if(kind<105.&&nearView>0.)fine[i]=textureGrad(scans,vec3(uv*4.3+stepUV,layer),dx*4.3,dy*4.3)[1-channel];
  }
  vec4 relief=stationScan_0(kind,heights,fine,strength,nearView,finish.y,roughness);
  n=normalize(n-right*relief.x-up*relief.y);
  color*=relief.z;
  roughness=relief.w;
  return hit.z;
}

void main(){
  diffuse=vec4(0,0,0,1);
  if(skyPass){
    pixel=vec4(encode(skyColor(normalize(direction))),1);
    return;
  }
  if(reflectionPass&&world.y<clipHeight)discard;
  vec4 tex=vec4(1);
  if(slides>0.){
    vec3 panel=stationSlide_0(st,slides,time,summer);
    vec2 turn=vec2(panel.z,1);
    tex=textureGrad(picture,panel.xy,dFdx(st)*turn,dFdy(st)*turn);
  }else if(distant==0)tex=texture(picture,st);
  if(cutoff>0.&&tex.a<=cutoff)discard;
  vec3 n=normalize(direction)*(gl_FrontFacing||distant!=0?1.:-1.);
  vec3 path=world-eye;
  vec3 color=albedo*tint.rgb*tex.rgb;
  vec3 geometric=n;
  float roughness=distant!=0?.8:finish.x;
  if(crown)color=stationCrown_0(color,texture(erosion,world.xz*.047+world.yy*.031).r);
  if(steel){
    float across=world.y-world.x*sign(n.x+.001);
    vec3 brushed=stationSteel_0(world,n,max(fwidth(world.z),fwidth(across)));
    color*=brushed.x;
    roughness+=brushed.y;
    n=normalize(n+cross(vec3(0,0,1),n)*brushed.z);
  }
  if(tile==0&&strength>0.){
    vec2 tilt=texture(normalMap,st).xy*2.-1.;
    vec3 slope=vec3(tilt*strength,sqrt(max(.001,1.-dot(tilt,tilt))));
    n=stationTilt_0(n,dFdx(world),dFdy(world),dFdx(st),dFdy(st),slope);
  }
  if(tile==0&&measured)roughness*=texture(roughMap,st).g;
  vec3 varies=vec3(0,0,1);
  if(painted||scan>0.)varies=stationVariation_0(world-offset,scan,2026.);
  float reliefLight=1.;
  if(scan>0.&&plant<0.&&tile==0)reliefLight=scanned(varies,color,n,roughness);
  if(plant==3.&&distant==0){
    vec4 lily=stationLily_0(color,texture(erosion,world.xz*4.47).rb);
    color=lily.rgb;
    roughness=lily.a;
  }
  float metal=finish.y;
  if(painted&&!summer&&finish.z==0.){
    vec3 facing=abs(geometric);
    float along=world.z-offset.z;
    vec2 at=facing.y>.62?vec2(world.x,along):(facing.x>.7?vec2(along,world.y):world.xy);
    float fine=texture(groundMaps,vec3(at*.78,0)).g;
    float stains=texture(groundMaps,vec3(at*vec2(.21,.094),0)).g*varies.z;
    float cracks=texture(marks,at*.4).r;
    vec4 worn=stationPaint_0(color,roughness,finish.y,world.y,fine,stains,cracks,finish.x);
    color=worn.rgb;
    roughness=worn.a;
  }
  if(tile!=0){
    vec2 span=tile==1?vec2(.295,.59):vec2(.32,.45);
    vec2 gx=dFdx(world.xz)/span,gy=dFdy(world.xz)/span;
    vec3 hit=stationTileDepth_0(world.xz,span,gx,gy,normalize(eye-world),sun,reflectionPass);
    reliefLight=hit.z;
    vec2 grid=hit.xy/span;
    vec2 sculpt=sculptAt(grid,gx,gy);
    vec2 reach=max(vec2(1./512.),max(abs(gx),abs(gy)));
    vec3 heights=vec3(sculpt.x,sculptAt(grid+vec2(reach.x,0),gx,gy).x,sculptAt(grid+vec2(0,reach.y),gx,gy).x);
    vec2 tilt=stationTileSlope_0(heights,reach,span);
    float grout=stationGrout_0(grid,abs(gx)+abs(gy));
    vec2 cell=floor(grid);
    float variation=fract(fract(dot(cell,vec2(.06711,.5306)))*52.982);
    vec2 castFrom=fract(stationScramble_0(cell+2026.)*vec2(911.7,7919.3));
    bool farPlatform=world.x< -8.35;
    float repeatSize=farPlatform?2.94:(tile==1?3.54:2.32);
    vec2 ground=vec2(world.x+(farPlatform?12.075:0.),-world.z)/repeatSize;
    vec2 uv=ground+(hit.xy-world.xz)*vec2(1,-1)/repeatSize+castFrom;
    vec2 dx=dFdx(ground),dy=dFdy(ground);
    vec2 slope=textureGrad(normalMap,uv,dx,dy).xy*2.-1.;
    vec3 bump=vec3(slope*(tile==1?.6:.74),sqrt(max(.001,1.-dot(slope,slope))));
    n=stationTilt_0(n,dFdx(world),dFdy(world),dx,dy,bump);
    n=normalize(n-vec3(tilt.x,0,tilt.y));
    float pits=textureGrad(groundMaps,vec3(world.xz*.525+castFrom,0),dFdx(world.xz)*.525,dFdy(world.xz)*.525).g;
    float dirt=texture(groundMaps,vec3(world.xz*.089,0)).g;
    float scuffs=texture(marks,world.xz*.126).r;
    vec4 base=textureGrad(picture,uv,dx,dy);
    color=tint.rgb*base.rgb;
    if(tile==2&&!farPlatform)color*=2.35;
    float rough=compressedTerrain?base.a:textureGrad(roughMap,uv,dx,dy).g;
    vec4 paving=stationPaving_0(color,roughness*rough,hit.x,variation,grout,pits,dirt,scuffs,sculpt);
    color=paving.rgb;
    roughness=paving.a;
    if(summer){
      float margin=all(lessThanEqual(abs(world.xz),vec2(4.25,54.)))?(textureLod(banks,world.xz/vec2(8.5,108.)+.5,0.).r-.5)*1.244:-.62;
      float stain=texture(erosion,world.xz*.143).r;
      vec3 detail=texture(erosion,world.xz*.851).rgb;
      float grain=texture(groundMaps,vec3(world.xz*.7,0)).r;
      float seam=texture(erosion,world.xz*.151).g;
      float runs=texture(erosion,world.xz*vec2(2.64,.149)).r;
      vec4 decay=stationDecay_0(detail,stain,runs,grain,metal,world.y,abs(geometric.y),1.);
      vec4 earth=scattered(groundMaps,1.,world.xz,vec2(.77));
      if(!compressedTerrain)earth.a=.5;
      vec4 cover=stationGrowth_0(world.x,margin,stain,detail.r,grain,earth.a);
      vec3 sprigs=scattered(terrain,0.,world.xz,vec2(.39)).rgb;
      vec3 moss=stationMoss_0(sprigs,detail.r,grain);
      vec4 soil=stationSoil_0(color,earth,moss,cover,detail.r,seam,stationFlakes_0(grain,detail.r,decay.y,seam));
      color=soil.rgb;
      float relief=soil.a;
      if(!reflectionPass)n=stationEmboss_0(n,dFdx(world),dFdy(world),vec2(dFdx(relief),dFdy(relief)));
      roughness=.9-cover.w*.5;
    }
  }
  if(plant<0.&&wear>0.&&tile==0&&finish.z==0.){
    vec3 facing=abs(geometric);
    vec2 wall=(facing.x>.7?world.zy:world.xy)*vec2(1,-1);
    vec2 at=facing.y>.68?world.xz:wall;
    float stain=texture(erosion,at*.143).r;
    vec3 detail=texture(erosion,at*.851).rgb;
    float runs=texture(erosion,at*vec2(2.64,.149)).r;
    float seam=texture(erosion,at*.151).g;
    float grain=texture(groundMaps,vec3(at*.7,0)).r;
    vec4 decay=stationDecay_0(detail,stain,runs,grain,metal,world.y,facing.y,wear);
    vec3 oxide=scattered(terrain,1.,at,vec2(.445,.42)).rgb;
    vec3 green=stationMoss_0(scattered(terrain,0.,at,vec2(.39)).rgb,detail.r,grain);
    float fallen=0.;
    if(wear==3.&&compressedTerrain){
      float left=scattered(terrain,0.,at,vec2(.4)).a+(.5-stain)*.5;
      fallen=1.-smoothstep(.6,.72,left);
    }
    vec3 worn=stationRuin_0(color,decay,detail.r,grain,seam,max(decay.y*.94,fallen*.85),oxide,green,wear);
    float bed=smoothstep(.002,.03,min(abs(world.x)-4.25,8.35-abs(world.x)))*step(world.y,-1.07);
    color=mix(worn,stationDrowned_0(world,color,detail,stain,grain,runs,oxide,green),bed);
    roughness=clamp(.66+detail.r*.27-smoothstep(.08,.52,metal)*.14,.47,1.);
    float relief=stationFlakes_0(grain,detail.r,decay.y,seam)-fallen*.02;
    if(!reflectionPass)n=stationEmboss_0(n,dFdx(world),dFdy(world),vec2(dFdx(relief),dFdy(relief)));
    metal*=.24*(1.-decay.y);
  }
  float sunlit=plant>=0.?visibility(world+sun*.011,sun):visibility(world,painted?geometric:n);
  if(summer)sunlit*=stationCloud_0(world,sun,time);
  vec3 incoming=power*sunlit*reliefLight;
  vec3 f0=mix(vec3(.04),color,metal);
  vec3 ray=normalize(path);
  vec3 bend=geometric*mat3(right,up,-forward);
  roughness=stationRough_0(roughness,max(abs(dFdx(bend)),abs(dFdy(bend))),dFdx(n),dFdy(n));
  vec2 dfg=textureLod(dfgTable,vec2(roughness,max(dot(-ray,n),0.)),0.).rg;
  diffuse=vec4(color*(1.-metal),1);
  vec3 direct=stationDirect_0(n,-ray,sun,incoming,diffuse.rgb,f0,roughness,dfg);
  vec4 spec=stationMirror_0(ray,n,roughness);
  vec3 mirrored=reflect(ray,n);
  vec3 shine=reflected(spec.xyz,spec.w*5.)*mirrorStrength;
  float open=seenShine(world,mirrored,roughness);
  if(reflectionPass&&plant>=0.&&plant<2.)open=0.;
  float inside=stationInside_0(world);
  vec3 irradiance=bakedLight(world,n),lampShine=vec3(0);
  if(inside>0.){
    for(int i=0;i<72;i+=3){
      vec4 start=lamps[i],end=lamps[i+1];
      vec3 lamp=lamps[i+2].rgb;
      if(lamp.g<=0.)break;
      irradiance+=inside*stationLamp_0(world,n,0.,start,end,lamp,summer);
      lampShine+=inside*stationLampShine_0(world,n,-ray,f0,roughness,start,end,lamp,summer);
    }
  }
  vec3 bounce=stationIndirect_0(color,metal,dfg,irradiance,shine,dot(mirrored,geometric),inside,open)+lampShine;
  vec3 emission=color*finish.z;
  if(steel){
    bounce*=st.x;
    emission=color*st.y*vec3(.88,.97,1)*1.5;
  }
  if(painted&&!summer&&finish.z==0.){
    float coat=stationCoating_0(metal,finish.x);
    if(coat>0.){
      vec3 halfWay=normalize(sun-ray);
      float nv=clamp(dot(geometric,-ray),0.,1.);
      float nl=max(dot(geometric,sun),0.);
      vec2 layer=stationCoat_0(coat,nv,dot(-ray,halfWay));
      vec4 coatRay=stationMirror_0(ray,geometric,.2);
      vec3 coatLight=reflected(coatRay.xyz,coatRay.w*5.)*mirrorStrength*(1.-.8*inside);
      bounce=mix(bounce,coatLight*seenShine(world,reflect(ray,geometric),1.),layer.x);
      direct=direct*(1.-layer.x)+incoming*nl*layer.y*stationLobe_0(.2,nl,nv,max(dot(geometric,halfWay),0.));
    }
  }
  if(plant>=0.&&!reflectionPass){
    float thickness=distant!=0?.95:stationThickness_0(plant,st,tex.rgb);
    vec3 through=stationTransmission_0(color,thickness);
    direct+=incoming*stationLeaf_0(through,thickness,-dot(n,sun),dot(ray,sun));
    bounce+=probeLight(world,-n)*through*.46;
  }
  vec3 lit=stationEclipse_0(world,n,color,direct,bounce,eclipse)+emission*stationElectricity_0(world,eclipse);
  vec4 air=stationAir_0(path,eye.y,sun,density,fall);
  vec3 radiance=mix(fogColor+glow*air.w,lit,air.xyz);
  if(transparent){
    vec4 pane=stationGlass_0(radiance,shine*(1.-.8*inside),tex.a*tint.a,roughness,dot(n,-ray));
    pixel=vec4(encode(pane.rgb),pane.a);
  }else pixel=vec4(encode(min(radiance,vec3(128))),1);
}
