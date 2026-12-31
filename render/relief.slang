// The browser bindings supply a filtered tile or scan height with explicit gradients.
Texture2D<float> heights;
Texture2DArray<float2> scans;
SamplerState repeating;
// The scan selector contains layer, channel and blend. A negative layer selects paving.
float reliefRead(float2 uv,float2 dx,float2 dy,float3 selector,float4 shifts) {
    if(selector.x<0)return heights.SampleGrad(repeating,uv,dx,dy);
    float a=scans.SampleGrad(repeating,float3(uv+shifts.xy,selector.x),dx,dy)[int(selector.y)];
    float b=scans.SampleGrad(repeating,float3(uv+shifts.zw,selector.x),dx,dy)[int(selector.y)];
    return lerp(a,b,selector.z);
}

// xy is the displaced position in texture space, z the surviving direct light.
// The view and sun travel in the same coordinates as the height samples.
float3 stationMarch(float2 uv,float2 dx,float2 dy,float2 view,float2 rise,float nearView,
                    int steps,int lightSteps,float3 selector,float4 shifts) {
    float hit=1.;
    float above=1-reliefRead(uv,dx,dy,selector,shifts);
    for(int i=1;i<=steps;i++){
        float t=float(i)/float(steps);
        float below=1-reliefRead(uv+view*t,dx,dy,selector,shifts)-t;
        if(below<=0){
            hit=t-below/min(below-above,-.0001)/float(steps);
            break;
        }
        above=below;
    }
    uv+=view*hit;
    float most=0;
    for(int j=0;j<lightSteps;j++){
        float climb=hit*(float(j)+.5)/float(lightSteps);
        most=max(most,reliefRead(uv+rise*climb,dx,dy,selector,shifts)-(1-hit)-climb);
    }
    return float3(uv,1-nearView*smoothstep(.02,.12,most));
}

float3 stationTileDepth(float2 ground,float2 tile,float2 dx,float2 dy,float3 toEye,float3 sun,bool reflected) {
    float pixel=min(length(dx*tile),length(dy*tile));
    float nearView=reflected?0.:1-smoothstep(.002,.009,pixel);
    if(nearView<=0)return float3(ground,1);
    float2 view=-toEye.xz/max(toEye.y,.25)*.012*nearView/tile;
    float2 rise=sun.xz/max(sun.y,.1)*.012/tile;
    float3 hit=stationMarch(ground/tile,dx,dy,view,rise,nearView,12,8,float3(-1,0,0),float4(0));
    return float3(hit.xy*tile,hit.z);
}

float3 stationScanDepth(float2 uv,float2 dx,float2 dy,float3 toEye,float3 sun,
                        float depth,float nearView,bool sculpted,float3 selector,float4 shifts) {
    if(depth<=.0004)return float3(uv,1);
    float2 view=-toEye.xy*depth/(1.4*max(toEye.z,.3));
    float2 rise=sun.xy*depth/(1.4*max(sun.z,.1));
    return stationMarch(uv,dx,dy,view,rise,nearView,10,sculpted?6:0,selector,shifts);
}

cbuffer ReliefView {
    float3 toEye;
    float3 sun;
    float2 tile;
    float depth;
    float nearView;
    bool reflected;
    bool sculpted;
    bool paving;
    float3 selector;
    float4 shifts;
};
[shader("fragment")]
float4 reliefFragment(float2 uv:TEXCOORD0):SV_Target {
    float2 dx=ddx(uv),dy=ddy(uv);
    float3 result=paving?stationTileDepth(uv,tile,dx/tile,dy/tile,toEye,sun,reflected)
                        :stationScanDepth(uv,dx,dy,toEye,sun,depth,nearView,sculpted,selector,shifts);
    return float4(result,1);
}
