// View space looks down -Z. Browser adapters supply distance in meters at a lower-left UV.
Texture2D<float> sceneDepth;
cbuffer TraceView {
    float2 scale;
    float2 viewport;
    float2 depthToNearness;
};
float screenDistance(float2 uv) {
    int2 pixel=int2(clamp(floor(float2(uv.x,1-uv.y)*viewport),0.,viewport-1));
    return 1/(sceneDepth.Load(int3(pixel,0))*depthToNearness.x+depthToNearness.y);
}
float3 stationTrace(float3 origin,float3 direction,float2 projection) {
    float last=0;
    bool inFront=true;
    for(int i=1;i<=40;i++){
        float j=float(i);
        float t=.018+j*(.042+j*(.011+j*.00062));
        float3 p=origin+direction*t;
        float2 place=p.xy*.5*projection/max(-p.z,.05)+.5;
        if(p.z>=-.05||any(place<0)||any(place>1))break;
        float behind=-p.z-screenDistance(place);
        if(inFront&&behind>=0){
            float low=last;
            float high=t;
            for(int k=0;k<5;k++){
                float middle=(low+high)*.5;
                float3 q=origin+direction*middle;
                float2 at=q.xy*.5*projection/(-q.z)+.5;
                float gap=-q.z-screenDistance(at);
                if(gap>=0){
                    high=middle;
                    behind=gap;
                    place=at;
                }else low=middle;
            }
            float thickness=.04-(origin.z+direction.z*high)*.012;
            if(behind<thickness){
                float2 border=min(place,1-place);
                float weight=smoothstep(.003,.054,min(border.x,border.y))*(1-smoothstep(thickness*.24,thickness,behind));
                return float3(place,weight);
            }
        }
        inFront=behind<0;
        last=t;
    }
    return 0;
}
[shader("fragment")]
float4 watertraceFragment(float3 origin:TEXCOORD0,float3 direction:TEXCOORD1):SV_Target {
    return float4(stationTrace(origin,direction,scale),1);
}
