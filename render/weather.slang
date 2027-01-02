#include "surface.slang"

// The browser adapters bind the same samples from separate textures or arrays.
// Layers 0..2 are mud, moss and rust, followed by erosion, asphalt and banks.
Texture2DArray<float4> weatherMaps;
SamplerState weatherRepeat, weatherClamp;
float4 weatherRead(int layer,float2 at,float2 dx,float2 dy) {
    if(layer==5)return weatherMaps.SampleLevel(weatherClamp,float3(at,layer),0);
    return weatherMaps.SampleGrad(weatherRepeat,float3(at,layer),dx,dy);
}

float4 stationBlendedPatch(int layer,float2 at,float2 dx,float2 dy,float2 span,float4 shifts,float share) {
    float4 value=0;
    if(share<1)value+=(1-share)*weatherRead(layer,at*span+shifts.xy,dx*span,dy*span);
    if(share>0)value+=share*weatherRead(layer,at*span+shifts.zw,dx*span,dy*span);
    return value;
}

// RGB is reflectance, alpha is the height from which the fragment derives its normal.
// Wear follows textured.odin. Plaster can fall away in sheets, revealing moss beneath.
float4 stationWeathered(float3 p,float3 geometric,float3 color,float metal,float wear,bool paving,
                        float2 at,float2 dx,float2 dy,out float2 finish) {
    float stain=weatherRead(3,at*.143,dx*.143,dy*.143).r;
    float3 detail=weatherRead(3,at*.851,dx*.851,dy*.851).rgb;
    float2 streak=float2(2.64,.149);
    float runs=weatherRead(3,at*streak,dx*streak,dy*streak).r;
    float seam=weatherRead(3,at*.151,dx*.151,dy*.151).g;
    float grain=weatherRead(4,at*.7,dx*.7,dy*.7).r;
    float4 decay=stationDecay(detail,stain,runs,grain,metal,p.y,abs(geometric.y),wear);
    float height=stationFlakes(grain,detail.r,decay.y,seam);
    float index=stationPatchIndex(at);
    float4 shifts=stationPatches(index);
    float share=smoothstep(.42,.58,frac(index));
    float3 green=0;
    if(paving){
        float margin=-.62;
        if(all(abs(at)<=float2(4.25,54)))
            margin=(weatherRead(5,at/float2(8.5,108)+.5,0,0).r-.5)*1.244;
        float4 earth=stationBlendedPatch(0,at,dx,dy,.77,shifts,share);
        float4 cover=stationGrowth(at.x,margin,stain,detail.r,grain,earth.a);
        if(cover.x>0&&cover.z<1)
            green=stationMoss(stationBlendedPatch(1,at,dx,dy,.39,shifts,share).rgb,detail.r,grain);
        finish=stationSoilFinish(metal,decay.y,cover.w);
        return stationSoil(color,earth,green,cover,detail.r,seam,height);
    }
    float flaked=decay.y*.94;
    if(wear==3){
        float left=stationBlendedPatch(1,at,dx,dy,.4,shifts,share).a+(.5-stain)*.5;
        float fallen=1-smoothstep(.6,.72,left);
        flaked=max(flaked,fallen*.85);
        height-=fallen*.02;
    }
    float bed=stationTrackBed(p);
    float3 oxide=0;
    if((flaked>0&&decay.z<1)||bed>0)
        oxide=stationBlendedPatch(2,at,dx,dy,float2(.445,.42),shifts,share).rgb;
    if(decay.z>0||bed>0)
        green=stationMoss(stationBlendedPatch(1,at,dx,dy,.39,shifts,share).rgb,detail.r,grain);
    float3 worn=stationRuin(color,decay,detail.r,grain,seam,flaked,oxide,green,wear);
    if(bed>0)worn=lerp(worn,stationDrowned(p,color,detail,stain,grain,runs,oxide,green),bed);
    finish=stationWeather(metal,detail.r,decay.y);
    return float4(worn,height);
}

struct WeatherOutput {
    float4 surface:SV_Target0;
    float2 finish:SV_Target1;
};
[shader("fragment")]
WeatherOutput weatherFragment(DetailInput s) {
    WeatherOutput result;
    bool paving=s.finish.w==0;
    float2 at=paving?s.world.xz:stationWeatherUV(s.world,s.normal);
    result.surface=stationWeathered(s.world,s.normal,s.albedo,s.finish.y,paving?1:s.finish.w,paving,
                            at,ddx(at),ddy(at),result.finish);
    return result;
}
