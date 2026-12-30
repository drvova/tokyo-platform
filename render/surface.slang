// The shadow adapters return reversed depth and a filtered visibility respectively.
// The browser bindings implement these two reads with their native depth formats.
DepthTexture2D depthMap;
SamplerComparisonState depthSampler;
float readBlocker(int2 p) { return depthMap.Load(int3(p,0)); }
float compareShadow(float2 uv,float z) { return depthMap.SampleCmpLevelZero(depthSampler,uv,z); }

#include "shadow.slang"
#include "atmosphere.slang"

float3 stationTilt(float3 n,float3 dx,float3 dy,float2 du,float2 dv,float3 slope) {
    float3 across=cross(n,dx),down=cross(dy,n);
    float3 tangent=down*du.x+across*dv.x;
    float3 bitangent=down*du.y+across*dv.y;
    float longest=max(dot(tangent,tangent),dot(bitangent,bitangent));
    float scale=longest>0?rsqrt(longest):0;
    return normalize((tangent*slope.x+bitangent*slope.y)*scale+n*slope.z);
}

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
};
TextureCube<float4> environmentMap;
SamplerState environmentSampler;

[shader("fragment")]
float4 surfaceFragment(DetailInput s) : SV_Target {
    float3 n=stationTilt(normalize(s.normal),ddx(s.world),-ddy(s.world),ddx(s.uv),-ddy(s.uv),s.slope);
    float4 p=float4(s.world+n*.008,1);
    float3 clip=float3(dot(sunRows[0],p),dot(sunRows[1],p),dot(sunRows[2],p));
    float visibility=stationShadow(clip,n,sunRows[0].xyz,sunRows[1].xyz,sunRows[2].xyz,depthSize,s.position.xy,-1.);
    if(s.finish.w>=2)visibility*=stationCloud(s.world,sunDirection.xyz,time);
    float grout=stationGrout(s.uv,fwidth(s.uv));
    float4 surface=s.finish.w>0?
        stationPaving(s.albedo,s.finish.x,s.world.x,s.wear.w,grout,s.wear.x,s.wear.y,s.wear.z,float2(1,1)):
        stationPaint(s.albedo,s.finish.x,s.finish.y,s.world.y,s.wear.x,s.wear.y,s.wear.z,s.finish.x);
    if(s.finish.w<0){
        float4 decay=stationDecay(s.wear.xyz,s.wear.x,s.wear.y,s.wear.z,s.finish.y,s.world.y,abs(n.y),-s.finish.w);
        surface.rgb=stationRuin(surface.rgb,decay,s.wear.x,s.wear.z,s.wear.w,decay.y*.94,s.albedo,s.slope,-s.finish.w);
    }
    if(s.finish.w>1){
        float4 growth=stationGrowth(s.world.x,s.finish.z,s.wear.x,s.wear.y,s.wear.z,s.wear.w);
        surface.w=.9-growth.w*.5;
    }
    float3 path=s.world-eyePosition.xyz;
    float3 ray=normalize(path);
    float4 mirror=stationMirror(ray,n,surface.w);
    float3 reflected=environmentMap.SampleLevel(environmentSampler,mirror.xyz,mirror.w*6).rgb;
    float3 base=surface.rgb*(.2+visibility*saturate(dot(sunDirection.xyz,n)));
    bool deep=s.finish.w==3;
    if(deep){
        float2 slope=stationSlope(s.slope.xy,s.wear.xy,s.wear.zw,true);
        float3 bent=stationBend(ray,normalize(float3(slope.x,1,slope.y)),false);
        float2 through=stationThrough(s.uv,s.uv+bent.xz,slope);
        float3 bed=environmentMap.SampleLevel(environmentSampler,float3(through.x,-1,through.y),0).rgb;
        bed=stationDrowned(s.world+bent,bed,s.wear.xyz,s.wear.x,s.wear.y,s.wear.z,s.albedo,s.slope);
        base=stationBed(bed,s.finish.z,bent,s.wear.x,visibility,s.wear.y);
    }
    if(s.finish.w>=4){
        float kind=s.finish.w-4;
        float thickness=stationThickness(kind,s.uv,s.albedo);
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
