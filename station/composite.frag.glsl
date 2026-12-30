// All screen coordinates here start at the lower left. The scene projection has
// clip.z = 1.0001 * distance - .08, with the default WebGL depth range.
in vec2 uv;
layout(location=0) out vec4 pixel;
layout(location=1) out vec4 info;
uniform float density,fall;
uniform highp sampler2D sceneDepth;
uniform highp sampler2D dry,mirror,puddles,erosion,banks,waves,shafts,bloom;
uniform highp samplerCube reflectionCube;
uniform bool planar;
uniform mat4 sunMatrix;
uniform mat3 camera;
uniform vec3 sun,eye,fogColor;
uniform vec2 scale,levels,puddleShare;
uniform vec4 footsteps[6];
uniform float time,light,night,elapsed;
uniform highp sampler3D cubes;
uniform vec3 power,eyes,neck;
uniform int stage;
uniform highp sampler2D occlusion,currentFrame,history;
uniform vec2 jitter,previousScale;
uniform vec3 previousEye,train;
uniform mat3 previousCamera;
uniform bool firstFrame,linearFrames;

float distanceAt(vec2 place){
  return .08/(2.0001-2.*textureLod(sceneDepth,place,0.).r);
}
float screenDistance_0(vec2 place){return distanceAt(place);}
vec3 stationTrace_0(vec3 origin,vec3 direction,vec2 projection);
vec3 sight(vec2 place){
  return camera*vec3((place*2.-1.)/scale,1);
}
vec2 project(vec3 ray){
  vec3 view=ray*camera;
  return .5+.5*view.xy*scale/max(view.z,.001);
}
vec3 decode(vec3 encoded){
  return encoded/max(1.-encoded,vec3(.005));
}
vec3 frameLight(vec3 sampleColor){
  return linearFrames?sampleColor:decode(sampleColor);
}
float visible(vec3 p){
  vec3 q=(sunMatrix*vec4(p,1.)).xyz;
  return compareShadow_0(q.xy*.5+.5,q.z)*stationCloud_0(p,sun,time);
}
vec2 slopeAt(vec2 at,bool flooded){
  vec4 coords=stationWaveUV_0(at,time);
  vec2 a=textureLod(waves,coords.xy,0.).rg-.5;
  vec2 b=textureLod(waves,coords.zw,0.).gr-.5;
  vec2 c=textureLod(waves,stationFineWaveUV_0(at,time),0.).rg-.5;
  vec2 slope=stationSlope_0(a,b,c,flooded,at,time);
  if(!flooded){
    for(int i=0;i<footsteps.length();i++)slope+=stationFootRipple_0(at,time,footsteps[i].xyz);
  }
  return slope;
}
float caustic(vec2 at){
  vec4 coords=stationCausticUV_0(at,time);
  return stationCaustic_0(textureLod(waves,coords.xy,0.).b,textureLod(waves,coords.zw,0.).b);
}

vec3 viewPoint(vec2 place){
  return vec3((place*2.-1.-jitter)/scale,-1)*distanceAt(place);
}
// Trace nearby detail on screen before widening the ray through the station volume.
vec3 follow(vec3 p,vec3 start,vec3 dir,float offset){
  vec3 toward=dir*camera;
  toward.z*=-1.;
  for(int i=0;i<9;i++){
    float share=(float(i)+offset)/9.;
    vec3 q=p+toward*(.9*share*share+.012);
    if(q.z>-.06)break;
    vec2 at=.5+.5*(q.xy*scale/(-q.z)+jitter);
    if(any(greaterThanEqual(abs(at-.5),vec2(.5))))break;
    float behind=-q.z-distanceAt(at);
    if(behind>.006&&behind<.05+.3*share)return min(vec3(3),decode(textureLod(dry,at,0.).rgb));
  }
  vec4 met=vec4(0);
  vec3 glow=vec3(0);
  float middle=0.,t=.25*(.7+offset*.6);
  for(int i=0;i<9;i++){
    float width=max(.25,t*.42);
    vec3 at=(start+dir*t-vec3(-8,-1,-56))/vec3(16,6,112);
    if(any(greaterThanEqual(abs(at-.5),vec3(.5))))break;
    float level=min(3.,log2(width*4.));
    at=stationVolume_0(at,level);
    vec4 hit=textureLod(cubes,at,level)*(1.-met.a);
    glow+=textureLod(cubes,at+vec3(.5,0,0),level).rgb*(1.-met.a)*8.;
    middle+=hit.a*t;
    met+=hit;
    if(met.a>.96)break;
    t+=width;
  }
  float gain=summer?1.28:1.;
  vec3 result=gain*glow+(1.-met.a)*bakedLight(start+dir*t,dir);
  if(met.a>.02){
    vec3 there=start+dir*max(middle/met.a-.25,0.);
    vec3 face=stationEntered_0(dir);
    vec3 sunlight=power*max(dot(face,sun),0.)*visible(there)*gain*(1.-night)/3.14159;
    result+=met.rgb*(bakedLight(there,face)+sunlight);
  }
  return result;
}
vec3 unpackBounce(vec3 encoded){
  vec3 delta=encoded-128./255.;
  return delta/max(.49-abs(delta),vec3(.01));
}
vec4 openness(){
  info=vec4(1,1,0,1);
  vec2 size=vec2(textureSize(sceneDepth,0));
  vec2 stepUV=1./size;
  vec3 p=viewPoint(uv);
  if(-p.z>40.)return vec4(vec3(128./255.),1);
  vec3 normal=stationFacing_0(p-viewPoint(uv-vec2(stepUV.x,0)),viewPoint(uv+vec2(stepUV.x,0))-p,
                             viewPoint(uv+vec2(0,stepUV.y))-p,p-viewPoint(uv-vec2(0,stepUV.y)));
  float turn=fract(52.9829189*fract(dot(gl_FragCoord.xy,vec2(.06711056,.00583715))))*6.283;
  vec2 d=vec2(cos(turn),sin(turn));
  float blocked=0.;
  for(int i=0;i<18;i++){
    vec2 offset=stationRay_0(d,float(i),size.y,-p.z);
    blocked+=stationBlock_0(normal,viewPoint(uv+offset*stepUV)-p);
    d=stationTurn_0(d);
  }
  vec3 position=eye+camera*vec3(p.xy,-p.z);
  vec3 bounce=vec3(0);
  float age=0.;
  if(abs(position.x)<7.6&&abs(position.z)<55.5&&position.y>-.95&&position.y<4.8){
    vec3 n=normalize(camera*vec3(normal.xy,-normal.z));
    vec2 seed=vec2(turn/6.283,fract(52.9829189*fract(dot(gl_FragCoord.yx+vec2(47,17),vec2(.06711056,.00583715)))));
    vec3 prior=vec3(0);
    if(!firstFrame){
      vec3 before=(position-previousEye)*previousCamera;
      vec2 at=.5+.5*before.xy*previousScale/max(.01,before.z);
      if(before.z>.01&&all(lessThan(abs(at-.5),vec2(.5)))){
        vec3 known=texelFetch(shafts,ivec2(at*vec2(textureSize(shafts,0))),0).rgb;
        if(abs(known.g*known.g*40.-before.z)<.04+before.z*.06){
          age=min(7.,round(known.b*7.)+1.);
          prior=unpackBounce(textureLod(occlusion,at,0.).rgb);
        }
      }
    }
    int rays=age<2.?6:2;
    for(int i=0;i<rays;i++){
      float number=mod(floor(time*60.),64.)*6.+float(i);
      vec3 dir=stationBounceRay_0(n,seed,number);
      vec2 pair=fract(seed+number*vec2(.7548777,.5698403));
      bounce+=follow(p+normal*(.004-p.z*.002),position+n*.375,dir,fract(pair.x*7.13+pair.y));
    }
    bounce=mix(prior,bounce/float(rays)-bakedLight(position,n),1./(1.+age*2.2));
  }
  info=vec4(stationOpen_0(blocked,stationSoften_0(position,eyes,neck,.85,.78)),sqrt(-p.z/40.),age/7.,1);
  return vec4(128./255.+.49*bounce/(1.+abs(bounce)),1);
}
vec3 dryAt(vec2 place){
  vec3 color=decode(textureLod(dry,place,0.).rgb);
  float away=distanceAt(place);
  if(away>40.)return color;
  vec2 size=vec2(textureSize(occlusion,0));
  vec2 middle=floor(place*size);
  float age=round(textureLod(shafts,(middle+.5)/size,0.).b*7.);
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
  // Unit four holds the diffuse attachment until the history pass.
  vec3 albedo=textureLod(currentFrame,place,0.).rgb;
  color=stationRelight_0(color,albedo,sum/max(total,.001),clear,night);
  return stationOccluded_0(color,textureLod(shafts,place,0.).r,true);
}

// Five bilinear taps reconstruct the previous frame at a subpixel position.
vec3 remembered(vec2 source,vec2 size){
  vec2 pos=source*size;
  vec2 center=floor(pos-.5)+.5;
  vec2 f=pos-center;
  vec4 x=stationCubic_0(f.x),y=stationCubic_0(f.y);
  vec2 middle=vec2(x.y+x.z,y.y+y.z);
  vec2 mid=(center+vec2(x.z,y.z)/middle)/size;
  vec2 low=(center-1.)/size,high=(center+2.)/size;
  vec3 sum=frameLight(textureLod(history,mid,0.).rgb)*middle.x*middle.y
    +frameLight(textureLod(history,vec2(low.x,mid.y),0.).rgb)*x.x*middle.y
    +frameLight(textureLod(history,vec2(high.x,mid.y),0.).rgb)*x.w*middle.y
    +frameLight(textureLod(history,vec2(mid.x,low.y),0.).rgb)*y.x*middle.x
    +frameLight(textureLod(history,vec2(mid.x,high.y),0.).rgb)*y.w*middle.x;
  return max(sum/(middle.x+middle.y-middle.x*middle.y),vec3(0));
}
vec3 temporal(){
  vec3 color=frameLight(textureLod(currentFrame,uv,0.).rgb);
  if(firstFrame)return color;
  vec2 size=vec2(textureSize(sceneDepth,0));
  vec3 mean=vec3(0),squares=vec3(0);
  float nearest=1e9;
  vec2 followed=uv;
  for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){
    vec2 at=uv+vec2(x,y)/size;
    float z=distanceAt(at);
    if(z<nearest){nearest=z;followed=at;}
    vec3 c=stationCompress_0(frameLight(textureLod(currentFrame,at,0.).rgb));
    mean+=c/9.;
    squares+=c*c/9.;
  }
  vec3 world=eye+sight(followed-jitter*.5)*nearest;
  if(!summer&&abs(world.x-train.x)<1.55&&world.y>-.9&&world.y<3.99&&world.z<train.y&&world.z>train.y-240.)world.z-=train.z;
  vec3 previous=(world-previousEye)*previousCamera;
  vec2 motion=stationMotion_0(followed,jitter,vec3(previous.xy*previousScale,previous.z));
  vec2 source=uv-motion;
  if(previous.z<=.01||any(greaterThanEqual(abs(source-.5),vec2(.5))))return color;
  return stationTemporal_0(color,remembered(source,size),mean,squares,motion*size);
}

vec3 water(vec3 base,vec3 delta){
  vec3 bottom=eye+delta;
  bool hall=bottom.y<levels.y&&bottom.x> -5.7&&bottom.x<3.8&&bottom.z> -38.5&&bottom.z< -16.;
  bool flooded=bottom.y<levels.x&&!hall;
  bool deep=flooded||hall;
  float level=hall?levels.y:(flooded?levels.x:.008);
  if(bottom.y>=level||eye.y<=level)return base;
  vec3 hit=eye+delta*((level-eye.y)/min(delta.y,-.0001));
  vec2 extent=abs(hit.xz);
  float wet=1.;
  if(flooded){
    if(extent.x>=8.35||extent.y>=177.||(extent.x<=4.25&&extent.y<=54.))return base;
  }else if(!hall){
    if(bottom.y<=-.014||extent.x>=4.25||extent.y>=54.)return base;
    float margin=(textureLod(banks,hit.xz/vec2(8.5,108.)+.5,0.).r-.5)*1.244;
    wet=smoothstep(-.018,.026,margin);
    if(wet<=0.)return base;
  }
  vec3 ray=normalize(delta);
  float range=distance(eye,hit);
  vec3 n=stationWaterNormal_0(slopeAt(hit.xz,flooded),range);
  vec2 slope=n.xz/n.y;
  float lit=visible(hit+vec3(0,.019,0));
  if(deep){
    vec3 bent=stationBend_0(ray,n,hall);
    vec2 there=stationThrough_0(uv,project(hit+bent-eye),slope);
    vec3 bed=eye+sight(there)*distanceAt(there);
    // Reject foreground rails and silhouettes that the bent ray cannot reach.
    if(all(lessThan(abs(there-.5),vec2(.499)))&&bed.y<level&&abs(bed.x)<=8.36){
      bottom=bed;
      base=dryAt(there);
    }
    float depth=clamp(level-bottom.y,0.,2.);
    float gathered=min(2.6,caustic(bottom.xz+sun.xz*depth*.72)*1.43);
    float stain=textureLod(erosion,hit.xz*.123,0.).r;
    base=stationBed_0(base,depth,bent,gathered*visible(bottom+vec3(0,.045,0)),lit,stain);
  }
  vec3 direction=reflect(ray,n);
  vec3 reflection;
  if(planar&&(!hall||eye.y<0.)){
    vec2 at=project(direction*vec3(1,-1,1));
    // Puddles occupy the lower-left part of a track-sized attachment.
    vec2 halfTexel=.5/vec2(textureSize(mirror,0));
    vec2 used=deep?vec2(1):puddleShare;
    at=clamp(at*used,halfTexel,used-halfTexel);
    reflection=frameLight(deep?textureLod(mirror,at,0.).rgb:textureLod(puddles,at,0.).rgb);
  }else{
    vec3 traced=vec3(0);
    if(direction.y>0.){
      vec3 origin=(hit-eye)*camera;
      vec3 toward=direction*camera;
      traced=stationTrace_0(vec3(origin.xy,-origin.z),vec3(toward.xy,-toward.z),scale);
    }
    vec3 around=hall?vec3(.03,.046,.044):decode(textureLod(reflectionCube,direction,.95).rgb);
    reflection=mix(around,decode(textureLod(dry,traced.xy,0.).rgb),traced.z);
  }
  return stationWater_0(base,reflection,ray,n,sun,lit,wet,deep,range,fogColor);
}

vec3 glare(vec2 place){
  vec2 at=project(sun);
  if(dot(sun,camera[2])<.01||any(greaterThan(abs(at-.5),vec2(.49))))return vec3(0);
  float open=0.;
  for(int i=0;i<5;i++){
    float a=float(i)*1.257;
    open+=step(392.,distanceAt(at+vec2(cos(a),sin(a))*.004))*.2;
  }
  return stationGlare_0(place,at,scale.y/scale.x,open)*(summer?vec3(.71,1.26,2.1):vec3(1));
}

// Log-average brightness over the same 16 by 10 grid as the WebGPU meter.
// Half the exposure fits the normalized target. Alpha blends with the previous frame.
vec4 metered(){
  float sum=0.,weights=0.;
  for(int i=0;i<160;i++){
    vec2 at=(vec2(i%16,i/16)+.5)/vec2(16,10);
    vec2 aside=(at-.5)*2.;
    float weight=exp(-dot(aside,aside));
    float luminance=dot(decode(textureLod(dry,at,0.).rgb),vec3(.2126,.7152,.0722));
    sum+=log2(clamp(luminance,.002,8.))*weight;
    weights+=weight;
  }
  float exposure=stationExposure_0(sum/weights,summer,night);
  return vec4(vec3(exposure*.5),1.-exp(-1.5*clamp(elapsed,0.,.5)));
}

float toned(vec2 place){
  float y=max(.0001,dot(frameLight(textureLod(history,place,0.).rgb),vec3(.2126,.7152,.0722)));
  return y/(1.+y);
}
void main(){
  if(stage==1){
    pixel=metered();
    gl_FragDepth=1.;
    return;
  }
  if(stage==2){
    vec2 size=vec2(textureSize(dry,0));
    vec3 bright=vec3(0);
    for(int i=0;i<4;i++){
      vec2 at=uv+(vec2(i&1,i>>1)-.5)/size;
      bright+=clamp(decode(textureLod(dry,at,0.).rgb)-.69,0.,8.31);
    }
    pixel=vec4(bright/(4.*8.31),1);
    gl_FragDepth=1.;
    return;
  }
  vec3 delta=sight(uv-jitter*.5)*distanceAt(uv);
  if(stage==3){
    vec3 ray=normalize(delta);
    float reach=min(39.,length(delta));
    vec3 origin=(sunMatrix*vec4(eye,1)).xyz*vec3(.5,.5,1)+vec3(.5,.5,0);
    vec3 stride=mat3(sunMatrix)*ray*vec3(.5,.5,1)*reach/32.;
    vec3 air=stationShafts_0(origin,stride,gl_FragCoord.xy,reach,dot(ray,sun),summer);
    if(summer)air*=stationCloud_0(eye+ray*reach*.5,sun,time);
    pixel=vec4(air/(1.+air),1);
    gl_FragDepth=1.;
    return;
  }
  if(stage==4){
    pixel=openness();
    gl_FragDepth=1.;
    return;
  }
  if(stage==5||stage==6){
    vec3 resolved;
    if(stage==5){
      resolved=dryAt(uv);
      if(summer)resolved=water(resolved,delta);
    }else resolved=temporal();
    pixel=vec4(linearFrames?resolved:resolved/(1.+resolved),1);
    gl_FragDepth=1.;
    return;
  }
  // Apply the lens before sharpening, without resampling the graded canvas.
  vec2 lens=uv*2.-1.;
  vec2 place=lens*(.935+.032*dot(lens,lens))*.5+.5;
  vec2 size=vec2(textureSize(history,0));
  vec3 color=remembered(place,size);
  vec2 texel=1./size;
  vec4 around=vec4(toned(place+vec2(texel.x,0)),toned(place-vec2(texel.x,0)),toned(place+vec2(0,texel.y)),toned(place-vec2(0,texel.y)));
  float luma=max(.0001,dot(color,vec3(.2126,.7152,.0722)));
  color*=stationCrisp_0(luma/(1.+luma),around);
  vec3 air=decode(textureLod(shafts,place,0.).rgb);
  vec3 glow=textureLod(bloom,place,0.).rgb*.25+textureLod(bloom,place,1.).rgb*.23
    +textureLod(bloom,place,2.).rgb*.22+textureLod(bloom,place,3.).rgb*.3+textureLod(bloom,place,4.).rgb*.35;
  color+=glow*8.31*((summer?.063:.105)+night*.046);
  color+=(air*(summer?.82:1.)+glare(place))*(1.-night);
  float exposure=textureLod(mirror,vec2(.5),0.).r*2.;
  vec3 tone=stationGrade_0(color*light*exposure,dot(lens,lens),summer).xyz;
  vec3 center=pow(tone,vec3(1./2.2));
  float noise=fract(52.9829189*fract(dot(gl_FragCoord.xy+fract(time*13.)*243.,vec2(.06711056,.00583715))))-.5;
  pixel=vec4(center+noise*((summer?.016:.025)-dot(center,vec3(.23,.69,.08))*.012),1);
  gl_FragDepth=textureLod(sceneDepth,place,0.).r;
}
