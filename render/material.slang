#include "seed.slang"

Texture2D<float4> materialMap;
SamplerState texels;
float materialRead(float2 uv,float2 dx,float2 dy) {
    return materialMap.SampleGrad(texels,uv,dx,dy).r;
}

// xy selects a patch. zw mirrors the gradients and the tangent-space normal together.
float4 stationMaterialPlace(float2 uv,float2 dx,float2 dy,float2 cells,float4 shifts,float share,out float height) {
    if(cells.x>0){
        float2 grid=uv*cells;
        float2 cell=floor(grid);
        float4 random=stationSeeded(cell);
        float2 turn=sign(random.yz-.5);
        float2 own=(float2(floor(random.x*cells.x),cell.y)+(grid-cell-.5)*turn+.5)/cells;
        height=materialRead(own,dx*turn,dy*turn)*lerp(.86,1.,random.w);
        return float4(own,turn);
    }
    // Adjacent patches meet where one stands above the other.
    float first=-1,second=-1;
    if(share<1)first=materialRead(uv+shifts.xy,dx,dy);
    if(share>0)second=materialRead(uv+shifts.zw,dx,dy);
    bool pick=first+1-share>=second+share;
    height=pick?first:second;
    return float4(uv+(pick?shifts.xy:shifts.zw),1,1);
}

// View and sun travel through the same height field. Reflections keep the patch
// selection but skip parallax, as do surfaces smaller than a pixel.
float4 stationMaterialTrace(float2 uv,float2 dx,float2 dy,float3 across,float3 down,float3 normal,
                            float3 toEye,float3 sun,float depth,float2 cells,float4 shifts,float2 variation,
                            bool mirror,out float light) {
    light=1;
    float pixel=min(length(across),length(down));
    float nearView=mirror?0.:1-smoothstep(depth*.3,depth*.9,pixel);
    float3 n=dot(normal,toEye)>0?normal:-normal;
    float3 a=cross(down,n),b=cross(n,across);
    float area=dot(across,a);
    float h;
    float4 start=stationMaterialPlace(uv,dx,dy,cells,shifts,variation.x,h);
    if(nearView==0||abs(area)<1e-12)return start;
    float3 u=(a*dx.x+b*dy.x)/area,v=(a*dx.y+b*dy.y)/area;
    float span=depth*variation.y*nearView;
    float3 ray=-toEye/max(dot(toEye,n),.25)*span;
    float2 whole=float2(dot(u,ray),dot(v,ray));
    float steps=clamp(ceil(length(cross(ray,n))/pixel),2.,14.);
    float share=1,above=1-h;
    for(float k=1;k<=steps;k+=1){
        float next=k/steps;
        stationMaterialPlace(uv+whole*next,dx,dy,cells,shifts,variation.x,h);
        float below=1-h-next;
        if(below<=0){
            share=next-1/steps*below/min(below-above,-.0001);
            break;
        }
        above=below;
    }
    uv+=whole*share;
    float facing=dot(sun,n);
    if(facing>0&&share>.02){
        float3 beam=sun/max(facing,.15)*span;
        float2 rise=float2(dot(u,beam),dot(v,beam));
        float count=clamp(ceil(share*length(cross(beam,n))/pixel),2.,8.);
        float most=0;
        for(float j=.5;j<count;j+=1){
            float climb=share*j/count;
            stationMaterialPlace(uv+rise*climb,dx,dy,cells,shifts,variation.x,h);
            most=max(most,h-(1-share)-climb);
        }
        light=1-nearView*smoothstep(.02,.14,most);
    }
    return stationMaterialPlace(uv,dx,dy,cells,shifts,variation.x,h);
}

cbuffer MaterialFrame {
    float3 eye;
    float3 sun;
    float depth;
    float2 cells;
    float4 shifts;
    float2 variation;
    bool mirror;
};
[shader("fragment")]
float4 materialFragment(float2 uv:TEXCOORD0,float3 world:TEXCOORD1,float3 normal:TEXCOORD2):SV_Target {
    float light;
    float4 place=stationMaterialTrace(uv,ddx(uv),ddy(uv),ddx(world),ddy(world),normalize(normal),
        normalize(eye-world),sun,depth,cells,shifts,variation,mirror,light);
    return float4(place.xy,place.z,light);
}
