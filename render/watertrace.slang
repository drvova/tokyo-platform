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
// Return the water height, fraction along the view ray, and track and hall flags.
float4 stationCrossing(float3 eye,float3 delta,float2 levels) {
    float3 bed=eye+delta;
    bool hall=bed.y<levels.y&&bed.x> -5.7&&bed.x<3.8&&bed.z> -38.5&&bed.z< -16.;
    bool track=bed.y<levels.x&&!hall;
    float level=hall?levels.y:(track?levels.x:.008);
    return float4(level,(level-eye.y)/min(delta.y,-.0001),track?1.:0.,hall?1.:0.);
}
float stationWet(float4 crossing,float2 hit,float eyeY,float bottomY,float margin) {
    if(eyeY<=crossing.x||bottomY>=crossing.x)return 0;
    if(crossing.w>0)return 1;
    float2 p=abs(hit);
    if(crossing.z>0)return p.x<8.35&&p.y<177&&(p.x>4.25||p.y>54)?1.:0.;
    return bottomY>-.014&&p.x<4.25&&p.y<54?smoothstep(-.018,.026,margin):0.;
}
float2 stationMirrorUV(float2 uv,float2 size,float2 used) {
    float2 halfTexel=.5/size;
    return clamp(uv*used,halfTexel,used-halfTexel);
}
float3 stationReflected(float3 around,float3 seen,float confidence,bool hall) {
    return lerp(hall?float3(.03,.046,.044):around,seen,confidence);
}
Texture2D<float4> reflectionColor;
SamplerState linearClamp;
[shader("fragment")]
float4 watertraceFragment(float3 origin:TEXCOORD0,float3 direction:TEXCOORD1,float3 eye:TEXCOORD2,
                          float3 delta:TEXCOORD3,float2 levels:TEXCOORD4,float margin:TEXCOORD5,
                          float3 around:TEXCOORD6):SV_Target {
    float4 crossing=stationCrossing(eye,delta,levels);
    float wet=stationWet(crossing,(eye+delta*crossing.y).xz,eye.y,eye.y+delta.y,margin);
    float3 hit=stationTrace(origin,direction,scale);
    float2 uv=stationMirrorUV(hit.xy,viewport,float2(1));
    float3 seen=reflectionColor.SampleLevel(linearClamp,uv,0).rgb;
    return float4(stationReflected(around,seen,hit.z,crossing.w>0),wet);
}
