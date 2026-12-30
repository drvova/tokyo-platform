// The shadow adapters return reversed depth and a filtered visibility respectively.
// The browser bindings implement these two reads with their native depth formats.
DepthTexture2D depthMap;
SamplerComparisonState depthSampler;
float readBlocker(int2 p) { return depthMap.Load(int3(p,0)); }
float compareShadow(float2 uv,float z) { return depthMap.SampleCmpLevelZero(depthSampler,uv,z); }

#include "shadow.slang"
#include "atmosphere.slang"
#include "ripples.slang"

#include "normal.slang"

float stationGrout(float2 grid,float2 footprint) {
    float2 blur=min(footprint,.28)*.5;
    float2 gap=.5-abs(frac(grid)-.5);
    float2 lines=1-smoothstep(float2(.003,.001)-blur,float2(.009,.005)+blur,gap);
    return max(lines.x,lines.y);
}

float4 stationPaving(float3 color,float roughness,float x,float variation,float grout,
                     float pits,float dirt,float scuffs,float2 relief) {
    float broken=(1-grout)*(1-smoothstep(.6,.76,relief.x));
    color*=float3(.96,.99,1)*(.875+variation*.2);
    color*=.97+clamp((pits-.108)*1.12,-.13,.21);
    color*=clamp(scuffs*1.05-.05,.28,1.);
    color*=lerp(.965,1.125,smoothstep(.06,.29,dirt));
    color*=1-(1-smoothstep(0.,.43,abs(abs(x)-3)))*.22;
    color*=(1-grout*.6)*(1+broken*.16)*lerp(.35,1.,relief.y);
    float r=roughness-.105+variation*.072+grout*.35+abs(pits-.09)*.34+(1-scuffs)*.36+broken*.3;
    return float4(color,clamp(r,.32,.94));
}

float4 stationPaint(float3 color,float roughness,float metal,float height,float fine,float stains,float cracks,float coating) {
    float splash=1-smoothstep(.018,.51,abs(height));
    float patina=clamp(.86+min(.31,fine)*.84+(stains-.11)*.66,.54,1.23);
    float bare=smoothstep(.46,.7,coating);
    float pits=smoothstep(.21,.52,fine*1.2+stains*.3)*bare*.6;
    color*=lerp(1.,patina*(.74+cracks*.26),.45+.55*bare);
    color*=1-splash*(.14+stains*.46);
    color=lerp(color,float3(.106,.056,.027),pits*.4*(1-metal*.6));
    return float4(color,clamp(roughness+pits*.25+(1-cracks)*.22,.08,.98));
}

// Damage, paint loss, living cover and corrosion share the same erosion samples.
float4 stationDecay(float3 detail,float stain,float runs,float grain,float metal,float height,float facing,float wear) {
    float damage=stain*.58+detail.r*.35+runs*.26+detail.b*.076+.052+grain*.63;
    float solid=smoothstep(.08,.52,metal);
    float loss=smoothstep(.77,1.08,damage+solid*.078);
    float low=1-smoothstep(.05,.89,abs(height));
    float growth=smoothstep(.92,1.21,damage+low*.348+step(.68,facing)*.141);
    float corrosion=clamp(.07+solid*.84+step(2.8,height)*.26,0.,.89);
    return float4(damage,wear==2?loss*.47:loss,growth,wear==2?.3:corrosion);
}

float3 stationRuin(float3 color,float4 decay,float detail,float grain,float seam,float flaked,
                   float3 oxide,float3 green,float wear) {
    float3 faded=lerp(color,float3(dot(color,float3(.26,.6,.14))),.43);
    faded=pow(max(faded,.001),.84)*float3(.89,.93,.887)*(wear==2?1.14:1.);
    float worn=smoothstep(.47,.99,decay.x);
    float shading=clamp(.89+grain*.22+detail*.26-worn*.35-seam*.25,.14,1.05);
    float3 bare=lerp(float3(.115,.124,.103)*(grain*4+.5),oxide,decay.w);
    return lerp(lerp(faded,bare,flaked)*shading,green,decay.z*.94);
}

float4 stationGrowth(float x,float margin,float stain,float detail,float grain,float mudHeight) {
    float edge=abs(x);
    float gutters=1-smoothstep(.21,1.23,min(edge,abs(edge-3.86)));
    float shore=1-smoothstep(.015,.35,abs(margin));
    float growth=smoothstep(.623,.851,stain*.57+detail*.46+grain*.69+gutters*.29+shore*.31+(mudHeight-.5)*.24);
    float pool=smoothstep(-.022,.091,margin);
    float mud=smoothstep(.52,.64,stain+(mudHeight-.5)*.2);
    float wet=growth*mud*(1-smoothstep(0.,.5,abs(margin)));
    return float4(growth,pool,mud,wet);
}

float4 stationMirror(float3 ray,float3 n,float roughness) {
    float r2=roughness*roughness;
    return float4(normalize(lerp(reflect(ray,n),n,r2*r2)),roughness*(2-roughness));
}

// Both the bed and its reflection are in linear light.
float3 stationWater(float3 base,float3 reflection,float3 ray,float3 n,float3 sun,float visibility,
                    float wet,bool deep,float range,float3 fog) {
    float fresnel=.024+pow(1-saturate(dot(n,-ray)),4.7)*.957;
    float3 color;
    if(deep)color=lerp(base,reflection*float3(.88,.99,1.04),min(.94,.047+fresnel*.86));
    else color=lerp(base,lerp(base*float3(.53,.59,.61),reflection,min(.96,.25+fresnel*.95)),wet);
    float glint=max(dot(reflect(ray,n),sun),0.);
    color+=float3(1,.99,.91)*visibility*wet*(pow(glint,1860.)*17+pow(glint,140.)*.67);
    return lerp(color,fog,1-exp(range*range*-.000045));
}

// Packed scan result is normal slope, color multiplier and roughness.
float stationRelief(float scan) {
    return scan<=41?.06:(scan<=63?.35:1.);
}
float stationWear(float scan,float roughness,float metal,bool summer) {
    if(summer)return 1;
    if(scan>63&&scan<=89)return .2;
    if(scan<=41&&roughness<.5)return .3;
    return (scan<=63&&(scan>41||metal<=.2))?.5:1.;
}
float stationDepth(float strength,float near,float relief,float metal) {
    return .011*strength*near*relief*(1-.85*saturate(metal*1.6));
}
float4 stationScan(float scan,float3 sampleHeights,float3 fine,float strength,float near,float metal,float rough) {
    float relief=stationRelief(scan);
    float detail=sampleHeights.x-.5;
    float2 slope=sampleHeights.yz-sampleHeights.x;
    if(scan>=105)slope*=.012*384/1.4;
    else {
        slope*=.4+near*relief*1.6;
        detail+=(fine.x-.5)*.45*near*relief;
        slope+=(fine.yz-fine.x)*.7*near*relief;
    }
    slope*=strength*(1-metal*.6);
    float hollow=1-near*relief*strength*.5*smoothstep(.02,.3,-detail)*(1-metal*.7);
    float contrast=scan>=105?.25:(scan<=41?.3:1.7);
    float gain=max(1+detail*strength*contrast,.1)*hollow;
    return float4(slope*.95,gain,clamp(rough-detail*strength*(scan<=41?.9:.6),.06,1.));
}
float3 stationEmboss(float3 n,float3 across,float3 along,float2 gradient) {
    float3 a=cross(along,n),b=cross(n,across);
    float area=dot(across,a);
    return normalize(n-sign(area)*(a*gradient.x+b*gradient.y)/max(abs(area),.000001));
}
float2 stationTileSlope(float3 heights,float2 reach,float2 tile) {
    return (heights.yz-heights.x)*.012/(reach*tile);
}

float3 stationCrown(float3 color,float age) {
    return color*lerp(float3(.62,.78,.55),float3(1.42,1.16,.82),smoothstep(.15,.7,age));
}
float3 stationSteel(float3 p,float3 n,float pixel) {
    float across=p.y-p.x*sign(n.x+.001);
    float fine=stationNoise(float2(p.z*9,across*2900))-.5;
    float broad=stationNoise(float2(p.z*3.1+40,across*460))-.5;
    float lines=fine*(1-smoothstep(.0001,.0004,pixel))+broad*(1-smoothstep(.0008,.003,pixel));
    float slid=smoothstep(.55,.85,stationNoise(float2(p.z*95,across*4+7)))*smoothstep(.3,.9,n.y);
    float dull=stationNoise(p.zy*31+p.xx*31);
    return float3(1+.16*lines+.22*slid-.12*dull,.12*dull+.08*lines-.1*slid,lines*.16);
}
float2 stationCoat(float strength,float nv,float vh) {
    return strength*(.04+.96*pow(1-saturate(float2(nv,vh)),5.));
}
float stationCoating(float metal,float rough) {
    return (1-smoothstep(.3,.4,metal))*(1-smoothstep(.42,.52,rough));
}

struct DetailInput {
    float3 world : TEXCOORD0;
    float3 normal : TEXCOORD1;
    float2 uv : TEXCOORD2;
    float3 albedo : TEXCOORD3;
    float3 slope : TEXCOORD4;
    float4 wear : TEXCOORD5;
    float4 finish : TEXCOORD6;
    float4 position : SV_Position;
};
cbuffer SurfaceView {
    float4 sunRows[3];
    float4 sunDirection;
    float4 eyePosition;
    float4 fogColor;
    float2 depthSize;
    float2 viewport;
    float2 sunPlace;
    float time;
    float averageLogLight;
    float4 footsteps[6];
};
TextureCube<float4> environmentMap;
Texture2D<float4> waves;
SamplerState tiled;
SamplerState environmentSampler;

[shader("fragment")]
float4 surfaceFragment(DetailInput s) : SV_Target {
    float3 n=stationTilt(normalize(s.normal),ddx(s.world),-ddy(s.world),ddx(s.uv),-ddy(s.uv),s.slope);
    if(s.finish.w>0&&s.finish.w<2){
        float2 slope=stationTileSlope(s.wear.xyz,max(fwidth(s.uv),1./512.),float2(.295,.59));
        n=normalize(n-float3(slope.x,0,slope.y));
    }
    if(s.finish.w<0)n=stationEmboss(n,ddx(s.world),ddy(s.world),float2(ddx(s.wear.x),ddy(s.wear.x)));
    float4 p=float4(s.world+n*.008,1);
    float3 clip=float3(dot(sunRows[0],p),dot(sunRows[1],p),dot(sunRows[2],p));
    float visibility=stationShadow(clip,n,sunRows[0].xyz,sunRows[1].xyz,sunRows[2].xyz,depthSize,s.position.xy,-1.);
    if(s.finish.w>=2)visibility*=stationCloud(s.world,sunDirection.xyz,time);
    float grout=stationGrout(s.uv,fwidth(s.uv));
    float4 surface=s.finish.w>0?
        stationPaving(s.albedo,s.finish.x,s.world.x,s.wear.w,grout,s.wear.x,s.wear.y,s.wear.z,float2(1,1)):
        stationPaint(s.albedo,s.finish.x,s.finish.y,s.world.y,s.wear.x,s.wear.y,s.wear.z,s.finish.x);
    if(s.finish.w==0&&s.finish.z>0){
        float scan=s.finish.z;
        float strength=stationWear(scan,s.finish.x,s.finish.y,false);
        float depth=stationDepth(strength,1,stationRelief(scan),s.finish.y);
        float4 sampled=stationScan(scan,s.wear.xyz,s.slope,strength,1,s.finish.y,s.finish.x);
        surface.rgb*=sampled.z;
        surface.w=sampled.w;
        n=normalize(n-float3(sampled.x,depth,sampled.y));
    }
    if(s.finish.w<0){
        float4 decay=stationDecay(s.wear.xyz,s.wear.x,s.wear.y,s.wear.z,s.finish.y,s.world.y,abs(n.y),-s.finish.w);
        surface.rgb=stationRuin(surface.rgb,decay,s.wear.x,s.wear.z,s.wear.w,decay.y*.94,s.albedo,s.slope,-s.finish.w);
    }
    if(s.finish.w>1){
        float4 growth=stationGrowth(s.world.x,s.finish.z,s.wear.x,s.wear.y,s.wear.z,s.wear.w);
        surface.w=.9-growth.w*.5;
    }
    if(s.finish.w==1.5){
        float3 steel=stationSteel(s.world,n,max(fwidth(s.world.z),fwidth(s.world.y-s.world.x*sign(n.x+.001))));
        surface.rgb*=steel.x;
        surface.w+=steel.y;
        n=normalize(n+cross(float3(0,0,1),n)*steel.z);
    }
    float3 path=s.world-eyePosition.xyz;
    float3 ray=normalize(path);
    float4 mirror=stationMirror(ray,n,surface.w);
    float3 reflected=environmentMap.SampleLevel(environmentSampler,mirror.xyz,mirror.w*6).rgb;
    float3 base=surface.rgb*(.2+visibility*saturate(dot(sunDirection.xyz,n)));
    if(s.finish.w==0){
        float2 coat=stationCoat(stationCoating(s.finish.y,s.finish.x),dot(n,-ray),dot(-ray,normalize(sunDirection.xyz-ray)));
        base=lerp(base,reflected,coat.x)+visibility*coat.y;
    }
    bool deep=s.finish.w==3;
    if(deep||s.finish.w==2){
        float2 at=s.world.xz;
        float4 waveUV=stationWaveUV(at,time);
        float2 a=waves.SampleLevel(tiled,waveUV.xy,0).rg-.5;
        float2 b=waves.SampleLevel(tiled,waveUV.zw,0).gr-.5;
        float2 c=waves.SampleLevel(tiled,stationFineWaveUV(at,time),0).rg-.5;
        float2 slope=stationSlope(a,b,c,deep,at,time);
        if(!deep)for(int i=0;i<6;i++)slope+=stationFootRipple(at,time,footsteps[i].xyz);
        n=stationWaterNormal(slope,length(path));
        reflected=environmentMap.SampleLevel(environmentSampler,reflect(ray,n),0).rgb;
    }
    if(deep){
        float2 slope=n.xz/n.y;
        float3 bent=stationBend(ray,n,false);
        float2 through=stationThrough(s.uv,s.uv+bent.xz,slope);
        float3 bed=environmentMap.SampleLevel(environmentSampler,float3(through.x,-1,through.y),0).rgb;
        bed=stationDrowned(s.world+bent,bed,s.wear.xyz,s.wear.x,s.wear.y,s.wear.z,s.albedo,s.slope);
        float4 gatherUV=stationCausticUV(s.world.xz,time);
        float gathered=stationCaustic(waves.SampleLevel(tiled,gatherUV.xy,0).b,waves.SampleLevel(tiled,gatherUV.zw,0).b);
        base=stationBed(bed,s.finish.z,bent,gathered,visibility,s.wear.y);
    }
    if(s.finish.w>=4){
        float kind=s.finish.w-4;
        float thickness=stationThickness(kind,s.uv,s.albedo);
        if(kind==1)base=stationCrown(base,s.wear.x);
        if(kind==3)base=stationLily(base,s.wear.xy).rgb;
        float3 transmission=stationTransmission(s.albedo,thickness);
        base+=stationLeaf(transmission,thickness,-dot(n,sunDirection.xyz),dot(ray,sunDirection.xyz))*visibility;
    }
    float reach=min(length(path),39.);
    float3 origin=float3(dot(sunRows[0],float4(eyePosition.xyz,1)),dot(sunRows[1],float4(eyePosition.xyz,1)),dot(sunRows[2],float4(eyePosition.xyz,1)));
    float3 scale=float3(.5,-.5,1);
    float3 stride=(clip-origin)*scale*reach/(32*max(length(path),.001));
    float3 air=stationShafts(origin*scale+float3(.5,.5,0),stride,s.position.xy,reach,dot(ray,sunDirection.xyz),s.finish.w>=2);
    air+=stationGlare(s.position.xy/viewport,sunPlace,viewport.x/viewport.y,visibility);
    float exposure=stationExposure(averageLogLight,s.finish.w>=2,0);
    return float4(exposure*(air+stationWater(base,reflected,ray,n,sunDirection.xyz,visibility,s.finish.z,deep,length(path),fogColor.rgb)),1);
}
