precision highp float;
precision highp sampler3D;
in vec3 world, direction, albedo;
in vec2 st;
uniform sampler2D tiles;
uniform highp sampler2DArray scans;
uniform vec3 offset;
flat in float scan;
flat in int distant;
uniform highp samplerCube reflectionCube;
uniform sampler2D normalMap,roughMap,asphalt,marks;
uniform sampler2D erosion,banks,dfgTable;
uniform float wear;
uniform highp sampler2D avatarDepth;
uniform bool castsShadow,painted;
uniform mat4 avatarProjection;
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
uniform float plant,cutoff,time,strength;
uniform bool crown,steel,measured;
uniform float clipHeight;
uniform sampler2D panorama;
uniform highp sampler2DArray terrain;
vec4 terrainSample(vec2 at,float layer){
  return texture(terrain,vec3(at.x,1.-at.y,layer));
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

float playerShadow(vec3 p){
  if(!castsShadow)return 1.;
  vec3 q=(avatarProjection*vec4(p,1.)).xyz;
  if(any(greaterThanEqual(abs(q-.5),vec3(.5))))return 1.;
  float visible=0.;
  for(int i=-1;i<=1;i++)for(int j=-1;j<=1;j++)
    visible+=step(1.-q.z-.00045,textureLod(avatarDepth,q.xy+vec2(i,j)/vec2(textureSize(avatarDepth,0)),0.).r);
  return visible/9.;
}
float visibility(vec3 p, vec3 n){
  if(dot(n,sun)<=0.)return 0.;
  vec3 q=(sunMatrix*vec4(p+n*.008,1)).xyz;
  mat3 axes=transpose(mat3(sunMatrix));
  vec2 pixel=vec2(gl_FragCoord.x,viewport.y-gl_FragCoord.y);
  float train=summer||isTrain?1.:stationTrainShadow_0(p,sun,trainNose);
  return train*playerShadow(p)*stationShadow_0(q,n,axes[0],axes[1],axes[2],vec2(textureSize(shadow,0)),pixel,1.);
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
float scanned(inout vec3 color,inout vec3 n,inout float roughness){
  vec3 at=world-offset;
  bool flatFace=abs(n.y)>.62;
  vec3 right=abs(n.x)>.7&&!flatFace?vec3(0,0,1):vec3(1,0,0);
  vec3 up=flatFace?vec3(0,0,1):vec3(0,1,0);
  vec2 uv=vec2(dot(at,right),dot(at,up))/1.4;
  vec2 dx=dFdx(uv),dy=dFdy(uv);
  vec2 place=at.xz+at.y*vec2(.37,-.61)+scan*vec2(17.3,5.9)+2026.;
  float patchId=stationNoise_0(place*.8)*7.;
  vec4 shifts=vec4(seeded(vec2(floor(patchId),scan)).xy,seeded(vec2(floor(patchId)+1.,scan)).xy);
  float share=smoothstep(.35,.65,fract(patchId));
  float kind=summer&&scan>=107.&&scan<=108.?scan+2.:scan;
  float layer=floor((kind-1.)*.5);
  int channel=int(kind-1.)%2;
  float nearView=reflectionPass?0.:1.-smoothstep(.0025,.01,min(length(dx),length(dy))*1.4);
  float strength=(painted?stationWear_0(scan,finish.x,finish.y,summer):.8)*(.975+.425*sin(patchId*1.7+scan));
  float depth=stationDepth_0(strength,nearView,stationRelief_0(kind),finish.y);
  float light=1.;
  if(depth>.0004){
    vec3 toEye=normalize(eye-world);
    vec2 ray=-vec2(dot(toEye,right),dot(toEye,up))*depth/(1.4*max(dot(toEye,n),.3));
    float above=1.-heightAt(uv,dx,dy,layer,channel,shifts,share);
    float hit=0.;
    for(int i=1;i<=10;i++){
      float t=float(i)*.1;
      float below=1.-heightAt(uv+ray*t,dx,dy,layer,channel,shifts,share)-t;
      if(below<=0.){hit=t-.1*below/min(below-above,-.0001);break;}
      above=below;
    }
    uv+=ray*hit;
    if(kind>=105.){
      vec2 rise=vec2(dot(sun,right),dot(sun,up))*depth/(1.4*max(dot(sun,n),.1));
      float most=0.;
      for(int i=0;i<6;i++){
        float climb=hit*(float(i)+.5)/6.;
        most=max(most,heightAt(uv+rise*climb,dx,dy,layer,channel,shifts,share)-(1.-hit)-climb);
      }
      light=1.-nearView*smoothstep(.02,.12,most);
    }
  }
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
  return light;
}

void main(){
  diffuse=vec4(0,0,0,1);
  if(skyPass){
    pixel=vec4(encode(skyColor(normalize(direction))),1);
    return;
  }
  if(reflectionPass&&world.y<clipHeight)discard;
  vec4 tex=distant!=0?vec4(1):texture(picture,st);
  if(tex.a<=cutoff)discard;
  vec3 n=normalize(direction)*(gl_FrontFacing||distant!=0?1.:-1.);
  vec3 path=world-eye;
  vec3 color=albedo*tint.rgb*pow(tex.rgb,vec3(2.2));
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
  float reliefLight=1.;
  if(scan>0.&&plant<0.&&tile==0)reliefLight=scanned(color,n,roughness);
  if(plant==3.&&distant==0){
    vec4 lily=stationLily_0(color,texture(erosion,world.xz*4.47).rb);
    color=lily.rgb;
    roughness=lily.a;
  }
  float metal=finish.y;
  if(painted&&!summer&&finish.z==0.){
    vec3 facing=abs(n);
    vec2 at=facing.y>.62?world.xz:(facing.x>.7?world.zy:world.xy);
    float fine=pow(texture(asphalt,at*.78).g,2.2);
    float stains=pow(texture(asphalt,at*vec2(.21,.094)).g,2.2);
    float cracks=texture(marks,at*.4).r;
    vec4 worn=stationPaint_0(color,roughness,finish.y,world.y,fine,stains,cracks,finish.x);
    color=worn.rgb;
    roughness=worn.a;
  }
  if(tile!=0){
    vec2 span=tile==1?vec2(.295,.59):vec2(.32,.45);
    vec2 grid=world.xz/span;
    vec2 gx=dFdx(grid),gy=dFdy(grid);
    vec2 sculpt=sculptAt(grid,gx,gy);
    vec2 reach=max(vec2(1./512.),max(abs(gx),abs(gy)));
    vec3 heights=vec3(sculpt.x,sculptAt(grid+vec2(reach.x,0),gx,gy).x,sculptAt(grid+vec2(0,reach.y),gx,gy).x);
    vec2 tilt=stationTileSlope_0(heights,reach,span);
    float grout=stationGrout_0(grid,fwidth(grid));
    vec2 cell=floor(grid);
    float variation=fract(fract(dot(cell,vec2(.06711,.5306)))*52.982);
    vec2 castFrom=fract(stationScramble_0(cell+2026.)*vec2(911.7,7919.3));
    bool farPlatform=world.x< -8.35;
    vec2 ground=vec2(world.x+(farPlatform?12.075:0.),-world.z)/(farPlatform?2.94:(tile==1?3.54:2.32));
    vec2 uv=ground+castFrom;
    vec2 dx=dFdx(ground),dy=dFdy(ground);
    vec2 slope=textureGrad(normalMap,uv,dx,dy).xy*2.-1.;
    vec3 bump=vec3(slope*(tile==1?.6:.74),sqrt(max(.001,1.-dot(slope,slope))));
    n=stationTilt_0(n,dFdx(world),dFdy(world),dx,dy,bump);
    n=normalize(n-vec3(tilt.x,0,tilt.y));
    float pits=pow(textureGrad(asphalt,world.xz*.525+castFrom,dFdx(world.xz)*.525,dFdy(world.xz)*.525).g,2.2);
    float dirt=pow(texture(asphalt,world.xz*.089).g,2.2);
    float scuffs=texture(marks,world.xz*.126).r;
    color=tint.rgb*pow(textureGrad(picture,uv,dx,dy).rgb,vec3(2.2));
    if(tile==2&&!farPlatform)color*=2.35;
    float rough=textureGrad(roughMap,uv,dx,dy).g;
    vec4 paving=stationPaving_0(color,roughness*rough,world.x,variation,grout,pits,dirt,scuffs,sculpt);
    color=paving.rgb;
    roughness=paving.a;
    if(summer){
      float margin=all(lessThanEqual(abs(world.xz),vec2(4.25,54.)))?(textureLod(banks,world.xz/vec2(8.5,108.)+.5,0.).r-.5)*1.244:-.62;
      float stain=texture(erosion,world.xz*.143).r;
      float detail=texture(erosion,world.xz*.851).r;
      float grain=pow(texture(asphalt,world.xz*.7).r,2.2);
      float seam=texture(erosion,world.xz*.151).g;
      vec3 earth=pow(terrainSample(world.xz*.77,0.).rgb,vec3(2.2));
      vec4 cover=stationGrowth_0(world.x,margin,stain,detail,grain,.5);
      vec3 velvet=vec3(.098,.233,.019)*(.26+detail*.85+grain*2.24);
      vec3 sprigs=pow(terrainSample(world.xz*.39,1.).rgb,vec3(2.2))*vec3(1.08,1.77,.94);
      vec3 soil=mix(mix(sprigs,velvet,.43),earth*vec3(1.25,1.2,1.1),cover.z)*(1.-cover.w*.45);
      color=mix(color*1.27*(.57+detail),soil,cover.x*(1.-cover.y*.81))*(1.-seam*.81);
      float relief=(grain*.002+detail*.0014+cover.x*(.006+.007*cover.z)+dot(color,vec3(.3,.62,.08))*.006-seam*.011)*(1.-cover.y*.7);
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
    float grain=pow(texture(asphalt,at*.7).r,2.2);
    vec4 decay=stationDecay_0(detail,stain,runs,grain,metal,world.y,facing.y,wear);
    vec3 oxide=pow(terrainSample(at*vec2(.445,.42),2.).rgb,vec3(2.2));
    vec3 velvet=vec3(.098,.233,.019)*(.26+detail.r*.85+grain*2.24);
    vec3 sprigs=pow(terrainSample(at*.39,1.).rgb,vec3(2.2))*vec3(1.08,1.77,.94);
    vec3 green=mix(sprigs,velvet,.43);
    vec3 worn=stationRuin_0(color,decay,detail.r,grain,seam,decay.y*.94,oxide,green,wear);
    float bed=smoothstep(.002,.03,min(abs(world.x)-4.25,8.35-abs(world.x)))*step(world.y,-1.07);
    color=mix(worn,stationDrowned_0(world,color,detail,stain,grain,runs,oxide,green),bed);
    roughness=clamp(.66+detail.r*.27-smoothstep(.08,.52,metal)*.14,.47,1.);
    float relief=grain*.002+detail.r*.0014+decay.y*.00085-seam*.002;
    if(!reflectionPass)n=stationEmboss_0(n,dFdx(world),dFdy(world),vec2(dFdx(relief),dFdy(relief)));
    metal*=.24*(1.-decay.y);
  }
  float sunlit=plant>=0.?visibility(world+sun*.011,sun):visibility(world,geometric);
  if(summer)sunlit*=stationCloud_0(world,sun,time);
  vec3 incoming=power*sunlit*reliefLight;
  vec3 f0=mix(vec3(.04),color,metal);
  vec3 ray=normalize(path);
  roughness=stationRough_0(roughness,max(abs(dFdx(geometric)),abs(dFdy(geometric))),dFdx(n),dFdy(n));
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
    float thickness=distant!=0?.95:stationThickness_0(plant,st,pow(tex.rgb,vec3(2.2)));
    vec3 through=stationTransmission_0(color,thickness);
    direct+=incoming*stationLeaf_0(through,thickness,-dot(n,sun),dot(ray,sun));
    bounce+=probeLight(world,-n)*through*.46;
  }
  vec3 lit=stationEclipse_0(world,n,color,direct,bounce,eclipse)+emission*stationElectricity_0(world,eclipse);
  vec4 air=stationAir_0(path,eye.y,sun,density,fall);
  vec3 radiance=mix(fogColor+glow*air.w,lit,air.xyz);
  pixel=vec4(encode(radiance),plant>=0.?1.:tex.a*tint.a);
}
