// Browser adapters supply linear resolved color and positive view depth at lower-left UVs.
Texture2D<float4> resolved;
Texture2D<float> depths;
SamplerState clamped;
float3 filmRead(float2 uv) { return resolved.SampleLevel(clamped,uv,0).rgb; }
float filmDepth(float2 uv) { return depths.SampleLevel(clamped,uv,0); }

// Contrast-adaptive sharpening after Lottes. Inputs are luminance / (1 + luminance).
float stationCrisp(float middle,float4 around) {
    float low=min(middle,min(min(around.x,around.y),min(around.z,around.w)));
    float high=max(middle,max(max(around.x,around.y),max(around.z,around.w)));
    float room=sqrt(saturate(min(low,1-high)/max(high,.001)));
    float sharp=clamp(middle+(middle-dot(around,float4(.25)))*room*.7,low*.94,min(high*1.05,.99));
    return sharp*(1-middle)/max(middle*(1-sharp),.0001);
}

float stationToned(float3 rgb) {
    float y=max(dot(rgb,float3(.2126,.7152,.0722)),.0001);
    return y/(1+y);
}

// The cubic filter belongs to temporal reprojection. The lens samples the resolved frame linearly.
float3 stationFocus(float2 lens,float2 source,float4 effect,float walking,float2 size) {
    float edge=dot(lens,lens);
    float2 warped=lens*(.935+edge*.032);
    float2 fringe=warped*edge*(.00037+walking*.00014)
        +(warped*.5+.5-source)*effect.w*.008+lens*effect.z*.003;
    float2 uv=effect.xy;
    float3 center=filmRead(uv);
    float3 color=float3(filmRead(uv+fringe).r,center.g,filmRead(uv-fringe).b);
    float2 dx=float2(1/size.x,0),dy=float2(0,1/size.y);
    float4 around=float4(stationToned(filmRead(uv+dx)),stationToned(filmRead(uv-dx)),
                         stationToned(filmRead(uv+dy)),stationToned(filmRead(uv-dy)));
    return color*stationCrisp(stationToned(center),around);
}

// Reject samples across silhouettes and limit the shutter travel to eleven pixels.
float3 stationShutter(float2 uv,float3 color,float depth,float3 before,float elapsed,float2 size) {
    if(before.z<.01)return color;
    float2 smear=(uv-(before.xy/before.z*.5+.5))*min(.72,.006/max(.001,elapsed));
    float extent=length(smear*size);
    if(extent<1)return color;
    smear*=min(1.,11/extent);
    float3 sum=0;
    float weights=0;
    for(int i=-3;i<=3;i++){
        float2 along=uv+smear*float(i)*.16667;
        float weight=1-smoothstep(.01,.15,abs(filmDepth(along)/depth-1));
        sum+=filmRead(along)*weight;
        weights+=weight;
    }
    return lerp(color,sum/max(weights,1.),smoothstep(1.,3.5,extent)*.76);
}

Texture2D<float4> glow;
float3 glowRead(float2 uv,float level) { return glow.SampleLevel(clamped,uv,level).rgb; }
float3 stationGlow(float2 uv) {
    return glowRead(uv,0)*.25+glowRead(uv,1)*.23+glowRead(uv,2)*.22
        +glowRead(uv,3)*.3+glowRead(uv,4)*.35;
}

float stationSunVisibility(float2 uv,float forward) {
    if(forward<.01||any(abs(uv-.5)>.49))return 0;
    float visible=0;
    for(int i=0;i<5;i++){
        float angle=float(i)*1.257;
        visible+=step(392.,filmDepth(uv+float2(cos(angle),sin(angle))*.004))*.2;
    }
    return visible;
}
float stationGrain(float2 pixel,float time,bool summer,float luma) {
    float2 at=pixel+frac(time*13)*243;
    float noise=frac(52.9829189*frac(dot(at,float2(.06711056,.00583715))))-.5;
    return noise*((summer?.016:.025)-luma*.012);
}

cbuffer FilmFrame {
    float3 sunPlace;
    float time;
    bool summer;
    float2 size;
    float2 source;
    float walking;
    float elapsed;
};
[shader("fragment")]
float4 filmFragment(float2 lens:TEXCOORD0,float4 effect:TEXCOORD1,float3 before:TEXCOORD2,float3 glare:TEXCOORD3,float luma:TEXCOORD4):SV_Target {
    float3 color=stationFocus(lens,source,effect,walking,size);
    color=stationShutter(effect.xy,color,filmDepth(effect.xy),before,elapsed,size)+stationGlow(effect.xy);
    color+=glare*stationSunVisibility(sunPlace.xy,sunPlace.z);
    return float4(color,stationGrain((lens*.5+.5)*size,time,summer,luma));
}
