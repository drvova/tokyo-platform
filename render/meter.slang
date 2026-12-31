Texture2D<float4> scene;
SamplerState clamped;
float3 meterRead(float2 uv) { return scene.SampleLevel(clamped,uv,0).rgb; }

// Center-weighted log luminance and the fraction of the old exposure to replace.
float2 stationMeter(float elapsed) {
    float sum=0,weights=0;
    for(int i=0;i<160;i++){
        float2 uv=(float2(i%16,i/16)+.5)/float2(16,10);
        float2 offset=uv*2-1;
        float weight=exp(-dot(offset,offset));
        float light=dot(meterRead(uv),float3(.2126,.7152,.0722));
        sum+=log2(clamp(light,.002,8.))*weight;
        weights+=weight;
    }
    return float2(sum/weights,1-exp(-1.5*clamp(elapsed,0.,.5)));
}
[shader("fragment")]
float2 meterFragment(float elapsed:TEXCOORD0):SV_Target {
    return stationMeter(elapsed);
}
