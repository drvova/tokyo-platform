// VRM matrices are stored as four consecutive columns in Wasm.
#ifdef WEBGL
Sampler2D jointMap;
float4 columnAt(uint j, int i) {
    return jointMap.Load(int3(i, j, 0));
}
#else
[[vk::binding(0,1)]] StructuredBuffer<float4> jointColumns;
float4 columnAt(uint j, int i) {
    return jointColumns[4*j+i];
}
#endif

struct Input {
    float3 position : POSITION;
    float3 normal : NORMAL;
    float2 uv : TEXCOORD0;
    uint4 indices : BLENDINDICES;
    float4 weights : BLENDWEIGHT;
};
struct Output {
    float4 clip : SV_Position;
    float3 world : TEXCOORD0;
    float3 normal : TEXCOORD1;
    float2 uv : TEXCOORD2;
    float3 fabric : TEXCOORD3;
};
float4 weighted(uint4 ids, float4 weights, int i) {
    return columnAt(ids.x,i)*weights.x + columnAt(ids.y,i)*weights.y
         + columnAt(ids.z,i)*weights.z + columnAt(ids.w,i)*weights.w;
}
float3 transformVRM(uint4 ids, float4 weights, float4 v) {
    return (weighted(ids,weights,0)*v.x + weighted(ids,weights,1)*v.y
          + weighted(ids,weights,2)*v.z + weighted(ids,weights,3)*v.w).xyz;
}

[[vk::binding(0,0)]] cbuffer Camera : register(b0) {
    float4 eye;
    float4 right;
    float4 up;
    float4 forward;
#ifdef WEBGL
    float4 waistTravel;
    float4 directionFlowGrip;
    float4 tabShorts;
#endif
};
#include "toon.slang"
#ifdef WEBGL
// The first row controls this draw. The remaining 36 rows match Toon in avatar.odin.
cbuffer Material {
    float4 drawInfo;
    float4 toon[36];
};
Sampler2D outlineMap;
Sampler2D movementMap;
float2 mapUV(int slot,float2 uv){
    int start=9+slot*3;
    return toon[start].xy*uv.x+toon[start+1].xy*uv.y+toon[start+2].xy;
}
float2 moved(float2 uv){
    return stationScroll(uv,toon[7].xy,toon[7].z,movementMap.SampleLevel(mapUV(8,uv),0).r);
}
#else
cbuffer Material {
    float4 tint;
    float4 sunKey;
    float4 fillShade;
};
#endif
[shader("vertex")]
Output avatarVertex(Input v) {
    Output o;
    o.fabric=1;
#ifdef WEBGL
    // The fitted shorts and fly use the same pose rows as fly_pose.wgsl.
    if(right.w>0) {
        float3 local=v.position;
        float part=abs(v.weights.x);
        float travel=waistTravel.w;
        float spread=sign(v.weights.x);
        if(right.w==2) {
            float above=max(0.,local.y-.96);
            local.x*=-1.36;
            local.y=min(0.,local.y-.96)*1.7+above*.48;
            float fit=smoothstep(.005,.066,local.z)*(1-smoothstep(.165,.31,-local.y));
            float seam=.095+min(0.,local.y)*.142;
            float nearPull=(1-smoothstep(.045,.105,abs(local.x)))*(1-smoothstep(0.,.035,above));
            float contour=lerp(local.z-seam,clamp(local.z-seam,-.006,.003),nearPull);
            local.z=lerp(local.z,.139-.5*local.y+contour,fit)-above*2.45;
            spread*=-fit*(1-smoothstep(0.,.036,above));
        } else if(part==5) {
            local.z+=.147-.5*local.y;
        } else if(part==1||part==7) {
            if(tabShorts.z>0)local=0;
            o.fabric=float3(.14,.14,.17);
        } else {
            spread=0;
            if(part==4)local+=float3(0,tabShorts.x+.034,tabShorts.y-.5*(local.y+.034));
            else if(part==6)o.fabric=float3(.13,.14,.17);
            else if(part==2){
                float lift=1-directionFlowGrip.w;
                float a=.65*lift;
                float2 base=float2(-.106,.145);
                float2 q=local.yz-base;
                local.yz=base+float2(cos(a)*q.x-sin(a)*q.y,sin(a)*q.x+cos(a)*q.y-.068*lift*lift);
                if(directionFlowGrip.w==0)local=0;
                o.fabric=float3(.75,.52,.43);
            } else {
                local*=directionFlowGrip.z;
                o.fabric=float3(.91,.82,.53);
            }
        }
        local.x+=spread*.038*smoothstep(0.,.045,travel+local.y)*smoothstep(0.,.06,travel)*(1-smoothstep(.01,.18,abs(local.x)));
        float2 dir=directionFlowGrip.xy;
        o.world=waistTravel.xyz+float3(-dir.y*local.x+dir.x*local.z,local.y,dir.x*local.x+dir.y*local.z);
        o.normal=v.normal;
    } else
#endif
    {
    o.world=transformVRM(v.indices,v.weights,float4(v.position,1));
    o.normal=normalize(transformVRM(v.indices,v.weights,float4(v.normal,0)));
    }
    o.uv=v.uv;
#ifdef WEBGL
    if(drawInfo.y>0){
        float width=toon[5].w*outlineMap.SampleLevel(mapUV(7,moved(v.uv)),0).g;
        if(drawInfo.z>0)width*=dot(forward.xyz,o.world-eye.xyz)/length(up.xyz);
        o.world+=o.normal*width;
    }
#endif
    float3 p=o.world-eye.xyz;
    float depth=dot(forward.xyz,p);
    o.clip=float4(dot(right.xyz,p),dot(up.xyz,p),depth*forward.w-eye.w,depth);
#ifdef WEBGL
    // The shadow pass supplies three rows of the same world-to-texture matrix as WebGPU.
    if(up.w>0){
        float4 q=float4(o.world,1);
        o.clip=float4(2*dot(waistTravel,q)-1,2*dot(directionFlowGrip,q)-1,1-2*dot(tabShorts,q),1);
    }
#endif
    return o;
}

#ifdef WEBGL
Sampler2D picture;
Sampler2D stationDepth;
cbuffer Sun {
    float4 axisX;
    float4 axisY;
    float4 axisZ;
    float4 mapSize;
    float4 sunlight;
    float4 keyFill;
    float4 fogDensity;
    float4 glowFall;
    float4 shadowRows[3];
    float4 lamps[72];
    float4 eyes;
    float4 neck;
};
float readBlocker(int2 at) { return 1-stationDepth.Load(int3(at,0)).r; }
float compareShadow(float2 uv,float z) {
    return step(1-stationDepth.SampleLevel(saturate(uv),0).r,z);
}
#include "shadow.slang"
#include "normal.slang"
#include "atmosphere.slang"
#include "environment.slang"
Sampler2D normalMap,glowMap,shadeMap,shiftMap,rimMap,matcapMap,bodyDepth;
float3 viewVector(float3 p){
    return float3(dot(normalize(right.xyz),p),dot(normalize(up.xyz),p),-dot(forward.xyz,p));
}
float3 avatarLamps(float3 p,float3 n,float inside){
    float3 result=0;
    if(inside>0){
        for(int i=0;i<72;i+=3){
            float4 a=lamps[i],b=lamps[i+1];
            if(a.w==0)break;
            float3 line=b.xyz-a.xyz;
            float3 delta=a.xyz+line*saturate(dot(p-a.xyz,line)/max(dot(line,line),.00001))-p;
            float3 light=lamps[i+2].rgb*(mapSize.z>0?float3(.75,1.25,1.55)*b.w:float3(1));
            result+=light*saturate(.5+.5*dot(normalize(delta),n))*stationFalloff(a.w,delta);
        }
    }
    return result*inside;
}
#else
Texture2D<float4> picture;
SamplerState texels;
#endif
#ifdef WEBGL
struct AvatarPixel {
    float4 color : SV_Target0;
    float4 diffuse : SV_Target1;
};
[shader("fragment")]
AvatarPixel avatarFragment(Output input, bool front: SV_IsFrontFace) {
#else
[shader("fragment")]
float4 avatarFragment(Output input, bool front: SV_IsFrontFace) : SV_Target {
#endif
    float3 n=normalize(input.normal)*(front?1:-1);
    float3 toEye=normalize(eye.xyz-input.world);
#ifdef WEBGL
    // Toon lighting already includes fill. Mask the underlying surface during relighting.
    AvatarPixel pixel;
    pixel.diffuse=float4(0,0,0,1);
    float2 uv=moved(input.uv);
    float4 base=picture.Sample(mapUV(0,uv));
    if(base.a*toon[0].a<=toon[8].x)discard;
    if(up.w>0){pixel.color=1;return pixel;}
    float3 slope=normalMap.Sample(mapUV(1,uv)).xyz*2-1;
    slope.xy*=toon[6].xy;
    if(any(toon[6].xy!=0))n=stationTilt(n,ddx(input.world),-ddy(input.world),ddx(input.uv),-ddy(input.uv),slope);
    if(drawInfo.y>0)n=-n;
    float4 world=float4(input.world+normalize(input.normal)*.008,1);
    float3 clip=float3(dot(axisX,world),dot(axisY,world),dot(axisZ,world));
    float open=stationShadow(clip,input.normal,axisX.xyz,axisY.xyz,axisZ.xyz,mapSize.xy,input.clip.xy,1.);
    if(mapSize.z>0)open*=stationCloud(world.xyz,sunlight.xyz,sunlight.w);
    float3 q=float3(dot(shadowRows[0],world),dot(shadowRows[1],world),dot(shadowRows[2],world));
    if(mapSize.w>0&&all(abs(q-.5)<.5)){
        float visible=0;
        for(int i=0;i<4;i++){
            float2 delta=(float2(i&1,i>>1)-.5)/512.;
            visible+=step(1-q.z-.001,bodyDepth.SampleLevel(q.xy+delta,0).r)*.25;
        }
        open*=lerp(visible,1.,stationSoften(input.world,eyes.xyz,neck.xyz,.68,.42));
    }
    float3 color=pow(base.rgb,2.2)*toon[0].rgb*input.fabric;
    float3 shade=pow(shadeMap.Sample(mapUV(3,uv)).rgb,2.2)*toon[1].rgb*input.fabric;
    float edge=toon[2].w+shiftMap.Sample(mapUV(4,uv)).r*toon[3].w;
    float2 ball=stationBall(viewVector(toEye),viewVector(n));
    float3 sphere=pow(matcapMap.Sample(mapUV(6,ball)).rgb,2.2)*toon[3].rgb;
    float3 rim=pow(rimMap.Sample(mapUV(5,uv)).rgb,2.2);
    float3 glow=pow(glowMap.Sample(mapUV(2,uv)).rgb,2.2)*toon[2].rgb;
    float inside=stationInside(input.world);
    float3 lit=stationToon(color,shade,n,toEye,sunlight.xyz,keyFill.xyz*open,keyFill.w,inside,
        avatarLamps(input.world,n,inside),edge,toon[1].w,sphere,toon[4].rgb,toon[4].w,toon[6].z,toon[6].w,rim,glow);
    if(drawInfo.y>0)lit=toon[5].rgb*lerp(float3(1),lit,toon[7].w);
    float4 air=stationAir(input.world-eye.xyz,eye.y,sunlight.xyz,fogDensity.w,glowFall.w);
    lit=lerp(fogDensity.rgb+glowFall.xyz*air.w,lit,air.xyz);
    pixel.color=float4(lit/(1+lit),base.a*toon[0].a*drawInfo.x);
    return pixel;
#else
    float4 base=picture.Sample(texels,input.uv)*tint;
    if(base.a<.35)discard;
    float3 color=stationToon(base.rgb,base.rgb*fillShade.rgb,n,toEye,sunKey.xyz,sunKey.www,
        fillShade.w,0.,0.,0.,.8,0.,0.,0.,1.,0.,1.,0.);
    return float4(color,base.a);
#endif
}
