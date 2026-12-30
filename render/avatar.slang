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
};
float readBlocker(int2 at) { return 1-stationDepth.Load(int3(at,0)).r; }
float compareShadow(float2 uv,float z) {
    return step(1-stationDepth.SampleLevel(saturate(uv),0).r,z);
}
#include "shadow.slang"
#else
Texture2D<float4> picture;
SamplerState texels;
#endif
[[vk::binding(1,0)]] cbuffer Material : register(b1) { float4 tint; };
[shader("fragment")]
float4 avatarFragment(Output input, bool front: SV_IsFrontFace) : SV_Target {
#ifdef WEBGL
    float4 base=picture.Sample(input.uv);
#else
    float4 base=picture.Sample(texels,input.uv);
#endif
    if(base.a<0.35) discard;
    float light=dot(normalize(input.normal),float3(.48,.8,.36))*(front?1:-1);
    float shade=1;
#ifdef WEBGL
    float4 world=float4(input.world,1);
    float3 clip=float3(dot(axisX,world),dot(axisY,world),dot(axisZ,world));
    float visibility=stationShadow(clip,input.normal,axisX.xyz,axisY.xyz,axisZ.xyz,mapSize.xy,input.clip.xy,1.);
    shade=lerp(.71,1.,visibility);
#endif
    return float4(base.rgb*input.fabric*shade*sqrt(tint.rgb)*(.77+.23*smoothstep(-.3,.25,light)),base.a*tint.a);
}
