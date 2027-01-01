// View space looks down -Z. Screen samples are point loads from the same texel as the depth.
Texture2D<float4> scene;
Texture2D<float> distances;
Texture3D<float4> cubes;
TextureCube<float4> ambient;
SamplerState clamped;
cbuffer BounceFrame {
    float2 viewport;
    float2 projection;
    float3 power;
    float3 sun;
    float gain;
};
int2 pixelAt(float2 uv) {
    return int2(clamp(floor(float2(uv.x,1-uv.y)*viewport+.001),0.,viewport-1));
}
float bounceDepth(float2 uv) { return distances.Load(int3(pixelAt(uv),0)); }
float3 bounceRead(float2 uv) { return scene.Load(int3(pixelAt(uv),0)).rgb; }
float4 cubeRead(float3 uv,float level) { return cubes.SampleLevel(clamped,uv,level); }
float3 bounceSky(float3 p,float3 n) { return ambient.SampleLevel(clamped,n,0).rgb; }
float3 bounceLight(float3 p,float3 n) { return bounceSky(p,n)+power*saturate(dot(n,sun))/3.14159265; }

float3 stationVolume(float3 at,float level) {
    float edge=exp2(ceil(level))/128.;
    return float3(clamp(at.x,edge,1-edge)*.5,at.yz);
}

// First follow nearby detail on screen, then widen the footprint in the station volume.
// The train is dynamic and has its own intersection interval outside the static volume.
float3 stationFollow(float3 p,float3 toward,float3 start,float3 dir,float3 face,
                     float offset,float2 scale,float2 trainRange,float boost) {
    for(int i=0;i<9;i++){
        float share=(float(i)+offset)/9.;
        float3 q=p+toward*(.9*share*share+.012);
        if(q.z>-.06)break;
        float2 uv=.5+.5*q.xy*scale/(-q.z);
        if(any(abs(uv-.5)>=.5))break;
        float behind=-q.z-bounceDepth(uv);
        if(behind>.006&&behind<.05+.3*share)return min(float3(3),bounceRead(uv));
    }

    // Match LOW, COUNT, CUBE and LEVELS in bounces.odin.
    float4 met=0;
    float3 glow=0;
    float middle=0,t=.25*(.7+offset*.6);
    for(int i=0;i<9;i++){
        float width=max(.25,t*.42);
        float3 at=(start+dir*t-float3(-8,-1,-56))/float3(16,6,112);
        if(all(abs(at-.5)<.5)){
            float level=min(3.,log2(width*4));
            float3 uv=stationVolume(at,level);
            float4 hit=cubeRead(uv,level)*(1-met.a);
            glow+=cubeRead(uv+float3(.5,0,0),level).rgb*(1-met.a)*8;
            middle+=hit.a*t;
            met+=hit;
            if(met.a>.96)break;
        }
        t+=width;
    }
    float3 light=glow;
    if(met.a>.02)light+=met.rgb*bounceLight(start+dir*max(middle/met.a-.25,0.),face);
    if(trainRange.x>.05&&trainRange.y>trainRange.x&&trainRange.x<t)
        light+=.42*(1-met.a)*bounceLight(start+dir*(trainRange.x-.05),face);
    else light+=(1-met.a)*bounceSky(start+dir*t,dir);
    return light*boost;
}

// Eight ages per log-distance bin fit exactly in the half-float history alpha.
float stationRemember(float away,float age) {
    return floor(log2(1+min(away,90.)*8)*24)*8+age;
}
float2 stationRecall(float code) {
    float bin=floor(code/8);
    return float2((exp2((bin+.5)/24)-1)/8,code-bin*8);
}

// Reject reprojected samples on a different surface. Age zero starts a new sequence.
float stationBounceAge(float2 known,float depth) {
    return abs(known.x-depth)<.04+depth*.06?min(known.y+1,7.):0;
}

[shader("fragment")]
float4 bouncesFragment(float3 p:TEXCOORD0,float3 toward:TEXCOORD1,float3 start:TEXCOORD2,
                       float3 dir:TEXCOORD3,float3 face:TEXCOORD4,float offset:TEXCOORD5,
                       float2 trainRange:TEXCOORD6,float2 history:TEXCOORD7):SV_Target {
    float2 known=stationRecall(history.x);
    float age=stationBounceAge(known,history.y);
    return float4(stationFollow(p,toward,start,dir,face,offset,projection,trainRange,gain),stationRemember(-p.z,age));
}
