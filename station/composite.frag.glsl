// All screen coordinates here start at the lower left. The scene projection has
// clip.z = 1.0001 * distance - .08, with the default WebGL depth range.
in vec2 uv;
out vec4 pixel;
uniform highp sampler2D sceneDepth;
uniform sampler2D dry,mirror,puddles,erosion,banks,waves,shafts,meter,bloom;
uniform mat4 sunMatrix;
uniform mat3 camera;
uniform vec3 sun,eye,fogColor;
uniform vec2 scale,levels;
uniform float time,light,night,elapsed;
uniform bool summer;
uniform int stage;

float distanceAt(vec2 place){
  return .08/(2.0001-2.*textureLod(sceneDepth,place,0.).r);
}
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
float visible(vec3 p){
  vec3 q=(sunMatrix*vec4(p,1.)).xyz;
  return compareShadow_0(q.xy*.5+.5,q.z)*stationCloud_0(p,sun,time);
}
vec2 slopeAt(vec2 at,bool flooded){
  vec2 drift=vec2(.028,-.052)*time;
  vec2 a=textureLod(waves,at*vec2(.33,.51)+drift,0.).rg-.5;
  vec2 b=textureLod(waves,at.yx*vec2(.61,.38)-drift*.77,0.).gr-.5;
  vec2 c=textureLod(waves,at*vec2(1.64,2.1)+drift*1.62,0.).rg-.5;
  return stationSlope_0(a,b,c,flooded);
}
float caustic(vec2 at){
  vec2 drift=vec2(.019,-.031)*time;
  float a=textureLod(waves,at*.446+drift,0.).b;
  float b=textureLod(waves,at.yx*.446*1.38-drift*.81,0.).b;
  return a*b*1.8+(a+b)*.54;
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
  vec2 slope=slopeAt(hit.xz,flooded)*(1.-smoothstep(6.,25.,range)*.83);
  vec3 n=normalize(vec3(slope.x,1,slope.y));
  float lit=visible(hit+vec3(0,.019,0));
  if(deep){
    vec3 bent=stationBend_0(ray,n,hall);
    vec2 there=stationThrough_0(uv,project(hit+bent-eye),slope);
    vec3 bed=eye+sight(there)*distanceAt(there);
    // Reject foreground rails and silhouettes that the bent ray cannot reach.
    if(all(lessThan(abs(there-.5),vec2(.499)))&&bed.y<level&&abs(bed.x)<=8.36){
      bottom=bed;
      base=decode(textureLod(dry,there,0.).rgb);
    }
    float depth=clamp(level-bottom.y,0.,2.);
    float gathered=min(2.6,caustic(bottom.xz+sun.xz*depth*.72)*1.43);
    float stain=textureLod(erosion,hit.xz*.123,0.).r;
    base=stationBed_0(base,depth,bent,gathered*visible(bottom+vec3(0,.045,0)),lit,stain);
  }
  vec2 at=project(reflect(ray,n)*vec3(1,-1,1));
  vec3 reflection=decode(deep?textureLod(mirror,at,0.).rgb:textureLod(puddles,at,0.).rgb);
  return stationWater_0(base,reflection,ray,n,sun,lit,wet,deep,range,fogColor);
}

vec3 glare(){
  vec2 at=project(sun);
  if(dot(sun,camera[2])<.01||any(greaterThan(abs(at-.5),vec2(.49))))return vec3(0);
  float open=0.;
  for(int i=0;i<5;i++){
    float a=float(i)*1.257;
    open+=step(392.,distanceAt(at+vec2(cos(a),sin(a))*.004))*.2;
  }
  return stationGlare_0(uv,at,scale.y/scale.x,open)*(summer?vec3(.71,1.26,2.1):vec3(1));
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
  vec3 delta=sight(uv)*distanceAt(uv);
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
  vec3 color=decode(textureLod(dry,uv,0.).rgb);
  if(summer)color=water(color,delta);
  vec3 air=decode(textureLod(shafts,uv,0.).rgb);
  vec3 glow=textureLod(bloom,uv,0.).rgb*.25+textureLod(bloom,uv,1.).rgb*.23
    +textureLod(bloom,uv,2.).rgb*.22+textureLod(bloom,uv,3.).rgb*.3+textureLod(bloom,uv,4.).rgb*.35;
  color+=glow*8.31*((summer?.063:.105)+night*.046);
  color+=(air*(summer?.82:1.)+glare())*(1.-night);
  vec2 lens=uv*2.-1.;
  float exposure=textureLod(meter,vec2(.5),0.).r*2.;
  vec3 tone=stationGrade_0(color*light*exposure,dot(lens,lens),summer).xyz;
  pixel=vec4(pow(tone,vec3(1./2.2)),1);
  gl_FragDepth=textureLod(sceneDepth,uv,0.).r;
}
