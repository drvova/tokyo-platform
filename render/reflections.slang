// Cube prefilter after the PMREM generator of three.js r187 (MIT).
#include "ggx.slang"

TextureCube<float4> environment;
SamplerState linearClamp;
float3 cubeLight(float3 dir,float level) {
    return environment.SampleLevel(linearClamp,dir,level).rgb;
}

// Each sample reads the source mip covering its share of the lobe.
float3 stationSampleLobe(float3 n,float a2,float size) {
    float3 sum=0;
    float total=0;
    for(int i=0;i<256;i++){
        float x=float(i)/256.;
        // Reverse eight bits for the Hammersley sequence on GLSL ES 3.0 too.
        int bits=((i&85)<<1)|((i&170)>>1);
        bits=((bits&51)<<2)|((bits&204)>>2);
        bits=((bits&15)<<4)|(bits>>4);
        float4 ray=stationGGX(n,x,float(bits)*6.28318530718/256.,a2);
        if(ray.w>0){
            sum+=cubeLight(ray.xyz,stationFilterLevel(x,a2,size,256.))*ray.w;
            total+=ray.w;
        }
    }
    return sum/total;
}

// For rough surfaces, visit every pair of opposite texels on the 16x16 mip.
// Only the member facing the normal can contribute.
float3 stationIntegrateLobe(float3 n,float a2,float size) {
    float3 sum=0;
    float total=0;
    float level=log2(size/16.);
    for(int face=0;face<3;face++)for(int y=0;y<16;y++)for(int x=0;x<16;x++){
        float2 at=(float2(x,y)+.5)/8.-1.;
        float3 dir=face==0?float3(1,at):face==1?float3(at.x,1,at.y):float3(at,1);
        float nearScale=rsqrt(dot(at,at)+1);
        float facing=dot(n,dir);
        float weight=stationWeight(abs(facing)*nearScale,nearScale,a2);
        sum+=cubeLight(facing<0?-dir:dir,level)*weight;
        total+=weight;
    }
    return sum/total;
}

float3 stationPrefilter(float3 direction,float fraction,float size,bool integrate) {
    float3 n=normalize(direction);
    if(fraction==0)return cubeLight(n,0.);
    float roughness=1-sqrt(1-fraction);
    float alpha=roughness*roughness;
    if(integrate)return stationIntegrateLobe(n,alpha*alpha,size);
    return stationSampleLobe(n,alpha*alpha,size);
}

cbuffer Filter { float fraction; float size; bool integrate; };
[shader("fragment")]
float4 reflectionsFragment(float3 direction:TEXCOORD0):SV_Target {
    return float4(stationPrefilter(direction,fraction,size,integrate),1);
}
