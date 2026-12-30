Texture2D<float4> source;
SamplerState clamping;
float3 bloomRead(float2 uv) { return source.SampleLevel(clamping,uv,0).rgb; }
float3 stationBright(float2 uv,bool first) {
    float3 c=bloomRead(uv);
    return first?clamp(c-.69,0.,8.31):max(c,0.);
}
// Nine taps per level. Only the first pass removes the diffuse floor.
float3 stationBloom(float2 uv,float2 size,bool first) {
    float3 total=stationBright(uv,first)*4;
    for(int i=0;i<4;i++){
        float2 corner=(float2(i&1,i>>1)*2-1)/size;
        total+=stationBright(uv+corner*.95,first)*2+stationBright(uv+corner*2.16,first);
    }
    return total/16;
}
cbuffer BloomView { float2 extent; uint firstLevel; };
[shader("fragment")]
float4 bloomFragment(float2 uv:TEXCOORD0):SV_Target {
    return float4(stationBloom(uv,extent,firstLevel!=0),1);
}
