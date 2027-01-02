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
uniform vec3 materialShape;
uniform bool packedRoughness;

float materialRead_0(vec2 uv,vec2 dx,vec2 dy){
  return textureGrad(roughMap,uv,dx,dy).r;
}
vec4 stationMaterialTrace_0(vec2 uv,vec2 dx,vec2 dy,vec3 across,vec3 down,vec3 normal,
  vec3 toEye,vec3 sunDir,float depth,vec2 cells,vec4 shifts,vec2 variation,bool mirror,out float light);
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
uniform bool reflectionPass,linearFrames,isTrain,drifter;
uniform float mirrorStrength,trainNose;
uniform vec3 eclipse;
uniform float plant,cutoff,time,strength,slides;
uniform bool transparent;
uniform bool crown,steel,measured,facade;
uniform float clipHeight;
uniform sampler2D panorama;
uniform highp sampler2DArray groundMaps,terrain;
uniform bool compressedTerrain;
vec4 scattered(highp sampler2DArray map,float layer,vec2 at,vec2 span){
  float index=stationPatchIndex_0(at);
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
  return stationSpecularOpen_0(probeLight(p,toward),reflected(toward,5.),rough);
}

float visibility(vec3 p, vec3 shaded){
  vec3 lean=shaded-p;
  if(dot(lean,sun)<0.)return 0.;
  vec3 q=(sunMatrix*vec4(shaded,1)).xyz;
  mat3 axes=transpose(mat3(sunMatrix));
  vec2 pixel=vec2(gl_FragCoord.x,viewport.y-gl_FragCoord.y);
  float train=summer||isTrain?1.:stationTrainShadow_0(p,sun,trainNose);
  return train*playerShadow(avatarDepth,p)*stationShadow_0(q,lean,axes[0],axes[1],axes[2],vec2(textureSize(shadow,0)),pixel,-1.);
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

vec2 sculptAt(vec2 grid,vec2 dx,vec2 dy){
  vec4 own=stationSeeded_0(floor(grid));
  vec4 atlas=stationTileUV_0(grid,own);
  return textureGrad(tiles,atlas.xy,dx*atlas.zw,dy*atlas.zw).rg*vec2(mix(.94,1.,own.w),1);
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
float scanned(vec3 varies,vec3 geometric,float metal,inout vec3 color,inout vec3 n,inout float roughness){
  vec3 right,up;
  vec2 uv=stationScanFrame_0(world-offset,geometric,right,up);
  vec2 dx=dFdx(uv),dy=dFdy(uv);
  vec4 shifts=vec4(stationSeeded_0(vec2(varies.x,scan)).xy,stationSeeded_0(vec2(varies.x+1.,scan)).xy);
  float share=varies.y;
  float kind=summer&&scan>=107.&&scan<=108.?scan+2.:scan;
  float layer=floor((kind-1.)*.5);
  int channel=int(kind-1.)%2;
  float nearView=stationScanRange_0(dx,dy,reflectionPass);
  float strength=(painted?stationWear_0(scan,finish.x,finish.y,summer):.8)*varies.z;
  float depth=stationDepth_0(strength,nearView,stationRelief_0(kind),metal);
  vec3 toEye=normalize(eye-world);
  vec3 hit=stationScanDepth_0(uv,dx,dy,
    vec3(dot(toEye,right),dot(toEye,up),dot(toEye,geometric)),
    vec3(dot(sun,right),dot(sun,up),dot(sun,geometric)),depth,nearView,kind>=105.,
    vec3(layer,float(channel),share),shifts);
  uv=hit.xy;
  vec3 heights,fine=vec3(.5);
  for(int i=0;i<3;i++){
    vec2 stepUV=vec2(i==1?1.:0.,i==2?1.:0.)/384.;
    heights[i]=heightAt(uv+stepUV,dx,dy,layer,channel,shifts,share);
    if(kind<105.&&nearView>0.)fine[i]=textureGrad(scans,vec3(uv*4.3+stepUV,layer),dx*4.3,dy*4.3)[1-channel];
  }
  vec4 relief=stationScan_0(kind,heights,fine,strength,nearView,metal,roughness);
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
  float reliefLight=1.,normalScale=strength;
  vec2 dx=dFdx(st),dy=dFdy(st);
  vec4 mapped=vec4(st,1,1);
  if(slides>0.){
    mapped=vec4(stationSlide_0(st,slides,time,summer),1);
  }else if(materialShape.x>0.){
    vec3 patchData=vec3(0,0,1);
    vec4 shifts=vec4(0);
    if(materialShape.y==0.){
      patchData=stationVariation_0(world-offset,0.,2026.);
      shifts=vec4(stationSeeded_0(vec2(patchData.x,0)).xy,stationSeeded_0(vec2(patchData.x+1.,0)).xy);
    }
    mapped=stationMaterialTrace_0(st,dx,dy,dFdx(world),dFdy(world),normalize(direction),
      normalize(eye-world),sun,materialShape.x,materialShape.yz,shifts,patchData.yz,reflectionPass,reliefLight);
    normalScale*=patchData.z;
  }
  vec2 mapDx=dx*mapped.zw,mapDy=dy*mapped.zw;
  vec4 tex=vec4(1);
  if(distant==0)tex=textureGrad(picture,mapped.xy,mapDx,mapDy);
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
    vec2 tilt=(textureGrad(normalMap,mapped.xy,mapDx,mapDy).xy*2.-1.)*mapped.zw;
    vec3 slope=vec3(tilt*normalScale,sqrt(max(0.,1.-dot(tilt,tilt))));
    n=stationTilt_0(n,dFdx(world),dFdy(world),dFdx(st),dFdy(st),slope);
  }
  vec2 material=vec2(1);
  if(tile==0&&measured)material=textureGrad(roughMap,mapped.xy,mapDx,mapDy).gb;
  if(tile==0&&packedRoughness)material.x=tex.a;
  roughness*=material.x;
  float metal=finish.y*(facade?material.y:1.);
  vec3 varies=vec3(0,0,1);
  if(painted||scan>0.)varies=stationVariation_0(world-offset,scan,2026.);
  if(scan>0.&&plant<0.&&tile==0)reliefLight=scanned(varies,geometric,metal,color,n,roughness);
  if(plant==3.&&distant==0){
    vec4 lily=stationLily_0(color,texture(erosion,world.xz*4.47).rb);
    color=lily.rgb;
    roughness=lily.a;
  }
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
    float variation=stationTileVariation_0(cell);
    vec2 castFrom=stationSeeded_0(cell).zw;
    bool farPlatform=world.x< -8.35;
    float repeatSize=farPlatform?2.94:(tile==1?3.54:2.32);
    vec2 uv=st+(hit.xy-world.xz)*vec2(1,-1)/repeatSize+castFrom;
    vec2 slope=textureGrad(normalMap,uv,dx,dy).xy*2.-1.;
    vec3 bump=vec3(slope*strength,sqrt(max(0.,1.-dot(slope,slope))));
    n=stationTilt_0(n,dFdx(world),dFdy(world),dx,dy,bump);
    n=normalize(n-vec3(tilt.x,0,tilt.y));
    float pits=textureGrad(groundMaps,vec3(world.xz*.525+castFrom,0),dFdx(world.xz)*.525,dFdy(world.xz)*.525).g;
    float dirt=texture(groundMaps,vec3(world.xz*.089,0)).g;
    float scuffs=texture(marks,world.xz*.126).r;
    vec4 base=textureGrad(picture,uv,dx,dy);
    color=tint.rgb*base.rgb;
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
      vec2 soilFinish=stationSoilFinish_0(metal,decay.y,cover.w);
      roughness=soilFinish.x;
      metal=soilFinish.y;
    }
  }
  if(plant<0.&&wear>0.&&tile==0&&(facade||finish.z==0.)){
    vec2 at=stationWeatherUV_0(world,geometric);
    float stain=texture(erosion,at*.143).r;
    vec3 detail=texture(erosion,at*.851).rgb;
    float runs=texture(erosion,at*vec2(2.64,.149)).r;
    float seam=texture(erosion,at*.151).g;
    float grain=texture(groundMaps,vec3(at*.7,0)).r;
    vec4 decay=stationDecay_0(detail,stain,runs,grain,metal,world.y,abs(geometric.y),wear);
    vec3 oxide=scattered(terrain,1.,at,vec2(.445,.42)).rgb;
    vec3 green=stationMoss_0(scattered(terrain,0.,at,vec2(.39)).rgb,detail.r,grain);
    float fallen=0.;
    if(wear==3.&&compressedTerrain){
      float left=scattered(terrain,0.,at,vec2(.4)).a+(.5-stain)*.5;
      fallen=1.-smoothstep(.6,.72,left);
    }
    vec3 worn=stationRuin_0(color,decay,detail.r,grain,seam,max(decay.y*.94,fallen*.85),oxide,green,wear);
    float bed=stationTrackBed_0(world);
    color=mix(worn,stationDrowned_0(world,color,detail,stain,grain,runs,oxide,green),bed);
    vec2 weather=stationWeather_0(metal,detail.r,decay.y);
    roughness=weather.x;
    float relief=stationFlakes_0(grain,detail.r,decay.y,seam)-fallen*.02;
    if(!reflectionPass)n=stationEmboss_0(n,dFdx(world),dFdy(world),vec2(dFdx(relief),dFdy(relief)));
    metal=weather.y;
  }
  vec3 emission=(painted?albedo*tint.rgb:color)*finish.z;
  if(facade){
    float lamp=texture(normalMap,st).r;
    vec4 pane=stationWindow_0(st,fwidth(st),geometric,normalize(path),round(finish.z),material.y,wear==0.?lamp:0.,emission);
    color=mix(color,pane.rgb,pane.a);
    n=normalize(mix(n,geometric,pane.a));
    roughness=mix(roughness,.1,pane.a);
    metal*=1.-pane.a;
  }
  vec3 bias=plant>=0.?sun*.019:(painted&&!summer?geometric:n)*.008;
  float sunlit=visibility(world,world+bias);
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
  vec2 optics=vec2(0,1);
  if(plant>=0.)optics=stationLeafOptics_0(plant,st,tex.rgb,distant!=0);
  if(reflectionPass)open*=optics.y;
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
      direct=direct*(1.-layer.x)+power*sunlit*nl*layer.y*stationLobe_0(.2,nl,nv,max(dot(geometric,halfWay),0.));
    }
  }
  if(plant>=0.&&!reflectionPass){
    float thickness=optics.x;
    vec3 through=stationTransmission_0(color,thickness);
    direct+=incoming*stationLeafSun_0(through,thickness,n,sun,ray);
    bounce+=stationLeafBounce_0(probeLight(world,-n),through);
  }
  vec3 lit=stationEclipse_0(world,n,color,direct,bounce,eclipse)+emission*stationElectricity_0(world,eclipse);
  vec4 air=stationAir_0(path,eye.y,sun,density,fall);
  // Keep neighboring fragments alive until derivatives for leaf lighting are complete.
  if(cutoff>0.&&tex.a<=cutoff)discard;
  vec3 radiance=mix(fogColor+glow*air.w,lit,air.xyz);
  if(transparent){
    vec4 pane=stationGlass_0(radiance,shine*(1.-.8*inside),tex.a*tint.a,roughness,dot(n,-ray));
    diffuse=vec4(0);
    pixel=vec4(encode(pane.rgb),pane.a);
  }else{
    vec2 at=vec2(gl_FragCoord.x,viewport.y-gl_FragCoord.y);
    float code=linearFrames&&!reflectionPass&&!drifter?stationPackDiffuse_0(diffuse.rgb,at,time):1.;
    pixel=vec4(encode(min(radiance,vec3(128))),code);
    if(linearFrames&&!reflectionPass){
      // Split view distance before the half-float attachment rounds it.
      float distance=1./gl_FragCoord.w;
      float high=unpackHalf2x16(packHalf2x16(vec2(distance,0))).x;
      diffuse=vec4(high,distance-high,0,1);
    }
  }
}
