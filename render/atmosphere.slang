// The caller supplies the shadow projection in texture space, including its Y convention.
float3 stationShafts(float3 origin,float3 stride,float2 pixel,float reach,float alignment,bool summer) {
    float jitter=frac(52.9829189*frac(dot(pixel,float2(.06711056,.00583715))));
    float3 at=origin+stride*jitter;
    float lit=0;
    for(int i=0;i<32;i++){
        lit+=compareShadow(at.xy,at.z);
        at+=stride;
    }
    float towards=1/(.056+max(0.,1-alignment));
    float air=lit/32.*reach*(.00052+towards*.0004);
    return (summer?float3(.94,.98,.89):float3(1,.557,.187))*air;
}

// Plant_Kind in plants.odin. Stems in the branch atlas block more light than leaves.
float stationThickness(float kind,float2 uv,float3 base) {
    if(kind==1){
        float stem=1-smoothstep(-.005,.04,base.g-base.r);
        return 1.04-smoothstep(.04,.45,base.g)*.51+stem*4;
    }
    if(kind==2)return lerp(1.48,.49,uv.y);
    if(kind==3)return uv.x;
    float2 local=frac(uv*2);
    float center=abs(local.x-.5);
    float rib=1-smoothstep(.005,.026,center);
    float tip=smoothstep(.04,.93,local.y);
    float veins=smoothstep(.66,.93,base.r);
    float leaf=.98-tip*.34-center*.35+rib*.64+veins*.34;
    return lerp(leaf,lerp(1.28,.32,tip),step(.5,uv.x)*step(uv.y,.5));
}

float4 stationLily(float3 color,float2 blotches) {
    float speck=smoothstep(.64,.88,blotches.x+blotches.y*.09);
    float3 mottled=color*(.69+blotches.x*.48+blotches.y*.12+float3(.37,-.45,-.26)*speck);
    return float4(mottled,.37+blotches.x*.26);
}

float3 stationTransmission(float3 color,float thickness) {
    float3 pigment=saturate(color);
    return lerp(pigment,sqrt(pigment),.54)*exp(-float3(.82,.73,1.95)*thickness);
}

// Forward scattering through the leaf, separate from diffuse light on its back.
float3 stationLeaf(float3 transmission,float thickness,float behind,float ahead) {
    float phase=(1-.52*.52)*pow(max(.01,1+.52*.52-ahead*2*.52),-1.5);
    float3 filtered=transmission*exp(-float3(.82,.73,1.95)*thickness*.42*(1-abs(behind)));
    return filtered*max(0.,(behind+.24)/1.24)*(.63+phase*.33)/3.14159265359;
}

float2 stationSlope(float2 a,float2 b,float2 c,bool flooded) {
    return (a*.047+b*.031+c*.015)*(flooded?1.:.33);
}

// Aim at a level bed before sampling scene depth so rails stay continuous.
float3 stationBend(float3 ray,float3 normal,bool hall) {
    float3 bent=refract(ray,normal,.751);
    return bent*((hall?.16:.69)/max(-bent.y,.3));
}

float2 stationThrough(float2 place,float2 aim,float2 slope) {
    return lerp(place,aim,.24)+slope*.116;
}

float3 stationBed(float3 base,float depth,float3 bent,float gathered,float sun,float tint) {
    float shimmer=gathered*smoothstep(0.,.34,depth);
    float3 clear=exp(-float3(.66,.28,.19)*depth/max(-normalize(bent).y,.3));
    float3 cloudy=lerp(float3(.009,.153,.205),float3(.016,.47,.54),sun)
        *lerp(float3(.86,1.17,.83),float3(.81,.82,1.17),tint);
    return base*(.93+shimmer)*clear+cloudy*(1-clear)*(.74+shimmer*.49);
}

float3 stationGlare(float2 place,float2 sun,float aspect,float visible) {
    float2 v=(place-sun)*float2(aspect,1);
    float l=length(v);
    float star=pow(abs(cos(atan2(v.y,v.x)*5+.325)),68.)*exp(l*-47);
    float ghost=length(place-.5+(sun-.5)*.64);
    float ring=smoothstep(.048,.072,ghost)*(1-smoothstep(.072,.085,ghost));
    float3 halo=float3(1,.462,.104)*(exp(l*-4.9)*.128+exp(l*-24)*.52)+float3(1,.77,.47)*star*3.4;
    return (halo+float3(.002,.003,.001)*ring)*visible;
}

float3 stationDrowned(float3 position,float3 color,float3 detail,float stain,float grain,float runs,
                      float3 oxide,float3 green) {
    float center=abs(abs(position.x)-5.99);
    if(abs(center-.5675)<.083&&position.y>-1.27){
        float3 steel=lerp(float3(.17,.062,.019),float3(.51,.24,.078),detail.r*.66+detail.b*.24);
        return lerp(steel,oxide,.48)*(.74+grain+stain*.24);
    }
    float algae=smoothstep(.54,.87,detail.r*.66+stain*.41+grain*.22);
    float tie=step(abs(frac(position.z/.625)-.5),.199)*step(center,1.045);
    float3 stone=color*float3(1.47,1.34,1.14);
    float3 timber=lerp(color*float3(1.37,1.01,.76),oxide,.18)*(.58+runs*.66+detail.b*.16);
    return lerp(lerp(stone,timber,tie),green*float3(.84,1.17,.71),algae*.72);
}

float stationScramble(float2 cell) {
    uint2 h=uint2(int2(cell))*uint2(0x9e3779b1u,0x85ebca77u);
    h.x=(h.x^h.y^(h.x>>15))*0xc2b2ae3du;
    return float((h.x^(h.x>>13))>>8)/16777215.;
}
float stationNoise(float2 at) {
    float2 cell=floor(at);
    float2 f=frac(at);
    float2 ease=f*f*(3-2*f);
    float2 row=lerp(float2(stationScramble(cell),stationScramble(cell+float2(0,1))),
                    float2(stationScramble(cell+float2(1,0)),stationScramble(cell+1)),ease.x);
    return lerp(row.x,row.y,ease.y);
}
float stationCloud(float3 position,float3 sun,float time) {
    float2 at=(position.xz-sun.xz/sun.y*position.y+time*float2(1.7,.8))/44;
    float cover=stationNoise(at)*.6+stationNoise(at*2.3+17)*.28+stationNoise(at*5.1+5)*.12;
    return 1-.6*smoothstep(.5,.7,cover);
}

float stationExposure(float average,bool summer,float night) {
    float gap=(summer?-3.5:-2.7)-average;
    return exp2(clamp(gap*.35,-.5,.7)*(1-night));
}
