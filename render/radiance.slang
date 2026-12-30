#include "toon.slang"

// Roughness broadens over creases and where mapped normals change within a pixel.
float stationRough(float rough,float3 curvature,float3 dx,float3 dy) {
    float rounded=min(max(rough,.045)+max(curvature.x,max(curvature.y,curvature.z)),1.);
    float spread=min(.5*(dot(dx,dx)+dot(dy,dy)),.18);
    return sqrt(sqrt(min(pow(rounded,4.)+spread,1.)));
}
float3 stationMultiple(float3 f0,float2 dfg) {
    float escaped=1-(dfg.x+dfg.y);
    float3 single=f0*dfg.x+dfg.y;
    float3 average=f0+(1-f0)*.047619;
    return single*average/(1-escaped*average)*escaped;
}
float stationSpecularOpen(float here,float there,float rough) {
    return lerp(1.,clamp(here/max(there,.001),.15,1.),smoothstep(.12,.55,rough));
}
float3 stationIndirect(float3 color,float metal,float2 dfg,float3 irradiance,float3 reflection,
                       float above,float inside,float visibility) {
    float3 dielectric=float3(.04);
    float3 multiple=stationMultiple(dielectric,dfg);
    float3 scatter=lerp(multiple,stationMultiple(color,dfg),metal);
    float3 diffuse=color*(1-metal)*(1-(dielectric*dfg.x+dfg.y)-multiple);
    float3 specular=lerp(dielectric,color,metal)*dfg.x+dfg.y;
    float open=saturate(1+1.3*above);
    return irradiance*(diffuse+scatter)+reflection*specular*open*open*(1-.8*inside)*visibility;
}
// The color and glow volumes share one 3D texture. Guard the seam at both mip levels.
float3 stationVolume(float3 at,float level) {
    float edge=exp2(ceil(level))/128.;
    return float3(clamp(at.x,edge,1-edge)*.5,at.yz);
}
float stationFilterLevel(float x,float a2,float size,float samples) {
    float bias=log2(size)+.5*log2(6/(samples*a2))+.5;
    return max(log2(a2/(1-x+a2*x))+bias,0.);
}
float stationBlurWeight(float gap,float2 offset) {
    return exp(-gap*gap-dot(offset,offset)*.22);
}
// Importance sample the GGX distribution in the basis of a cube face.
float4 stationGGX(float3 n,float x,float phi,float a2) {
    float3 up=abs(n.z)<.999?float3(0,0,1):float3(1,0,0);
    float3 tangent=normalize(cross(up,n));
    float q=1/(1-x+a2*x);
    float nl=(1-x-a2*x)*q;
    float sine=2*sqrt(a2*x*(1-x))*q;
    return float4(n*nl+(tangent*cos(phi)+cross(n,tangent)*sin(phi))*sine,max(0.,nl));
}
float stationWeight(float nl,float nearness,float a2) {
    float d=a2+1+(a2-1)*nl;
    return nl*nearness*nearness*nearness/(d*d);
}
float3 stationBounceRay(float3 normal,float2 seed,float number) {
    float3 across=normalize(cross(normal,abs(normal.y)>.7?float3(1,0,0):float3(0,1,0)));
    float2 sampleUV=frac(seed+number*float2(.7548777,.5698403));
    float turn=sampleUV.y*6.28318530718;
    return sqrt(sampleUV.x)*(across*cos(turn)+cross(normal,across)*sin(turn))+normal*sqrt(1-sampleUV.x);
}
float3 stationEntered(float3 direction) {
    float3 size=abs(direction);
    if(size.x>size.y&&size.x>size.z)return float3(-sign(direction.x),0,0);
    return size.y>size.z?float3(0,-sign(direction.y),0):float3(0,0,-sign(direction.z));
}
float3 stationRelight(float3 here,float3 albedo,float3 bounce,float3 clear,float night) {
    return max(here+albedo*bounce*clear*(1-.9*night),here*.2);
}
struct LightInput {
    float3 normal:TEXCOORD7;
    float3 view:TEXCOORD0;
    float3 color:TEXCOORD1;
    float3 irradiance:TEXCOORD2;
    float3 reflection:TEXCOORD3;
    float3 sun:TEXCOORD4;
    float4 finish:TEXCOORD5;
    float2 uv:TEXCOORD6;
};
Texture2D<float4> matcap;
TextureCube<float4> radiance;
SamplerState filtered;
[shader("fragment")]
float4 radianceFragment(LightInput s):SV_Target {
    float3 n=normalize(s.normal),v=normalize(s.view);
    if(s.finish.w<0){
        float2 ball=stationScroll(stationBall(v,n),s.uv,0.,1.);
        return float4(stationToon(s.color,s.color*.5,n,v,s.sun,s.irradiance,1.,stationSoften(s.view,s.color,s.sun,.68,.42),0.,0.,.8,
          matcap.Sample(filtered,ball).rgb,s.reflection,0.,3.,0.,1.,0.),1);
    }
    float r=stationRough(s.finish.x,fwidth(n),ddx(n),ddy(n));
    float3 ray=stationBounceRay(n,s.uv,s.finish.y);
    float3 bounce=radiance.SampleLevel(filtered,ray,4).rgb*max(dot(stationEntered(ray),s.sun),0.);
    float a2=max(.0001,r*r*r*r);
    float4 sampleRay=stationGGX(n,s.uv.x,s.uv.y*6.28318530718,a2);
    float level=stationFilterLevel(s.uv.x,a2,256.,256.);
    float3 reflected=radiance.SampleLevel(filtered,sampleRay.xyz,level).rgb;
    float3 at=stationVolume(s.color,level);
    bounce*=stationBlurWeight(s.finish.z,at.xy);
    float weight=stationWeight(sampleRay.w,1.,a2);
    float open=stationSpecularOpen(s.irradiance.g,s.reflection.g,r);
    float3 light=stationIndirect(s.color,s.finish.y,s.finish.zw,s.irradiance,lerp(s.reflection,reflected,saturate(weight)),1.,0.,open);
    return float4(stationRelight(light,s.color,bounce,1.,0.),1.);
}
