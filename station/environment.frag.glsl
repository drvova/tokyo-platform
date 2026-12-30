precision highp float;
precision highp sampler3D;
in vec3 world, direction, albedo;
in vec2 st;
uniform sampler2D picture;
uniform sampler3D probes;
uniform sampler2D normalMap,roughMap,asphalt,marks;
uniform sampler2D erosion,banks,mud,rust;
uniform float wear;
uniform highp sampler2D avatarDepth;
uniform bool castsShadow,painted;
uniform mat4 avatarProjection;
uniform mat4 sunMatrix;
uniform vec3 sun, power, eye, fogColor, glow;
uniform float density, fall, night;
uniform bool summer, skyPass;
uniform vec4 tint;
in vec3 finish;
uniform vec2 viewport;
uniform int tile;
uniform bool reflectionPass;
uniform float plant,cutoff,time;
uniform float clipHeight;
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
  return playerShadow(p)*stationShadow_0(q,n,axes[0],axes[1],axes[2],vec2(textureSize(shadow,0)),pixel,1.);
}

// Both the dry scene and mirrors store bounded radiance until the final composite.
vec3 encode(vec3 color){
  return color/(1.+color);
}

vec3 skyColor(vec3 ray){
  vec2 uv=stationPanorama_0(ray,sun,summer);
  return stationSky_0(ray,sun,textureLod(panorama,uv,0.).rgb,summer);
}

void main(){
  if(skyPass){
    pixel=vec4(encode(skyColor(normalize(direction))),1);
    return;
  }
  if(reflectionPass&&world.y<clipHeight)discard;
  vec4 tex=texture(picture,st);
  if(tex.a<=cutoff)discard;
  vec3 n=normalize(direction)*(gl_FrontFacing?1.:-1.);
  vec3 path=world-eye;
  vec3 color=albedo*tint.rgb*pow(tex.rgb,vec3(2.2));
  vec3 geometric=n;
  float roughness=finish.x;
  if(plant==3.){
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
    vec2 grid=world.xz/(tile==1?vec2(.295,.59):vec2(.32,.45));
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
    float pits=pow(textureGrad(asphalt,world.xz*.525+castFrom,dFdx(world.xz)*.525,dFdy(world.xz)*.525).g,2.2);
    float dirt=pow(texture(asphalt,world.xz*.089).g,2.2);
    float scuffs=texture(marks,world.xz*.126).r;
    color=tint.rgb*pow(textureGrad(picture,uv,dx,dy).rgb,vec3(2.2));
    if(tile==2&&!farPlatform)color*=2.35;
    float rough=textureGrad(roughMap,uv,dx,dy).g;
    vec4 paving=stationPaving_0(color,roughness*rough,world.x,variation,grout,pits,dirt,scuffs,vec2(1.-grout,1.-.5*grout));
    color=paving.rgb;
    roughness=paving.a;
    if(summer){
      float margin=all(lessThanEqual(abs(world.xz),vec2(4.25,54.)))?(textureLod(banks,world.xz/vec2(8.5,108.)+.5,0.).r-.5)*1.244:-.62;
      float stain=texture(erosion,world.xz*.143).r;
      float detail=texture(erosion,world.xz*.851).r;
      float grain=pow(texture(asphalt,world.xz*.7).r,2.2);
      float seam=texture(erosion,world.xz*.151).g;
      vec3 earth=pow(texture(mud,world.xz*.77).rgb,vec3(2.2));
      vec4 cover=stationGrowth_0(world.x,margin,stain,detail,grain,.5);
      vec3 velvet=vec3(.098,.233,.019)*(.26+detail*.85+grain*2.24);
      vec3 sprigs=pow(texture(moss,world.xz*.39).rgb,vec3(2.2))*vec3(1.08,1.77,.94);
      vec3 soil=mix(mix(sprigs,velvet,.43),earth*vec3(1.25,1.2,1.1),cover.z)*(1.-cover.w*.45);
      color=mix(color*1.27*(.57+detail),soil,cover.x*(1.-cover.y*.81))*(1.-seam*.81);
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
    vec3 oxide=pow(texture(rust,at*vec2(.445,.42)).rgb,vec3(2.2));
    vec3 velvet=vec3(.098,.233,.019)*(.26+detail.r*.85+grain*2.24);
    vec3 sprigs=pow(texture(moss,at*.39).rgb,vec3(2.2))*vec3(1.08,1.77,.94);
    vec3 green=mix(sprigs,velvet,.43);
    vec3 worn=stationRuin_0(color,decay,detail.r,grain,seam,decay.y*.94,oxide,green,wear);
    float bed=smoothstep(.002,.03,min(abs(world.x)-4.25,8.35-abs(world.x)))*step(world.y,-1.07);
    color=mix(worn,stationDrowned_0(world,color,detail,stain,grain,runs,oxide,green),bed);
    roughness=clamp(.66+detail.r*.27-smoothstep(.08,.52,metal)*.14,.47,1.);
    metal*=.24*(1.-decay.y);
  }
  float sunlit=(plant>=0.?visibility(world+sun*.011,sun):visibility(world,geometric))*(1.-night);
  if(summer)sunlit*=stationCloud_0(world,sun,time);
  vec3 incoming=power*sunlit;
  vec3 f0=mix(vec3(.04),color,metal);
  vec3 direct=stationDirect_0(n,-normalize(path),sun,incoming,color*(1.-metal),f0,clamp(roughness,.12,1.),vec2(.8,.05));
  vec3 lit=direct+color*(probeLight(world,n)*(1.-.45*metal)+finish.z);
  vec3 ray=normalize(path);
  vec4 spec=stationMirror_0(ray,n,roughness);
  vec3 ambient=mix(skyColor(spec.xyz),probeLight(world,n),spec.w);
  float grazing=pow(1.-clamp(dot(-ray,n),0.,1.),5.);
  lit+=ambient*mix(f0,vec3(1),grazing)*(1.-.85*spec.w)*(1.-stationInside_0(world))*.45;
  if(plant>=0.&&!reflectionPass){
    float thickness=stationThickness_0(plant,st,pow(tex.rgb,vec3(2.2)));
    vec3 through=stationTransmission_0(color,thickness);
    lit+=incoming*stationLeaf_0(through,thickness,-dot(n,sun),dot(ray,sun));
    lit+=probeLight(world,-n)*through*.46/(summer?1.28:1.);
  }
  vec4 air=stationAir_0(path,eye.y,sun,density,fall);
  vec3 radiance=mix(fogColor+glow*air.w,lit,air.xyz);
  pixel=vec4(encode(radiance),plant>=0.?1.:tex.a*tint.a);
}
