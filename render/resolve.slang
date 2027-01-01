// View space looks down -Z. Choose derivatives that stay on the same surface.
float3 stationFacing(float3 left,float3 right,float3 above,float3 below) {
    float3 across=abs(right.z)<abs(left.z)?right:left;
    float3 up=abs(above.z)<abs(below.z)?above:below;
    float3 n=cross(across,up);
    return n*rsqrt(max(dot(n,n),1e-20));
}

float2 stationRay(float2 direction,float tap,float height,float distance) {
    float reach=min(128.,.38*height/distance)/(18.*18.);
    return round(direction*(1.5+reach*(tap+.5)*(tap+.5)));
}
float2 stationTurn(float2 d) {
    return float2(-.73737*d.x+.67549*d.y,-.67549*d.x-.73737*d.y);
}
float stationBlock(float3 n,float3 v) {
    float squared=dot(v,v);
    float height=max(0.,dot(n,v)*rsqrt(max(squared,1e-8))-.075);
    return height*max(0.,1-squared*3);
}
float stationOpen(float blocked,float soften) {
    return lerp(clamp(1-blocked*.128,.34,1.),1.,soften);
}
float3 stationOccluded(float3 color,float found,bool bounced) {
    float open=lerp(found,1.,bounced?.75:0.);
    return color*lerp(open,1.,smoothstep(.35,1.,dot(color,float3(.33))));
}

Texture2D<float4> currentColor;
Texture2D<float> distanceMap;
SamplerState clamped;
cbuffer ResolveFrame {
    float2 size;
    float2 halfExtent;
};
// Resolve half-resolution ties in top-left texel space before offsetting.
float resolveDepth(float2 uv,float2 offset) {
    float2 texel=floor(float2(uv.x,1-uv.y)*size+.001)+float2(offset.x,-offset.y);
    return distanceMap.Load(int3(int2(clamp(texel,0.,size-1)),0));
}
float3 stationTowards(float2 uv,float2 offset,float3 p,float2 extent,float2 halfView) {
    float z=resolveDepth(uv,offset);
    return float3((uv*2-1+offset*2/extent)*halfView,-1)*z-p;
}
float3 stationViewNormal(float2 uv,float3 p,float2 extent,float2 halfView) {
    return stationFacing(-stationTowards(uv,float2(-1,0),p,extent,halfView),
                          stationTowards(uv,float2(1,0),p,extent,halfView),
                          stationTowards(uv,float2(0,1),p,extent,halfView),
                         -stationTowards(uv,float2(0,-1),p,extent,halfView));
}
float stationBlocked(float2 uv,float3 p,float3 n,float noise,float2 extent,float2 halfView) {
    if(-p.z>40)return 0;
    float turn=noise*6.283;
    float2 d=float2(cos(turn),sin(turn));
    float blocked=0;
    for(int i=0;i<18;i++){
        float2 offset=stationRay(d,i,extent.y,-p.z);
        blocked+=stationBlock(n,stationTowards(uv,offset,p,extent,halfView));
        d=stationTurn(d);
    }
    return blocked;
}
[shader("fragment")]
float4 resolveFragment(float4 position:SV_Position):SV_Target {
    float2 at=position.xy/size;
    float2 uv=float2(at.x,1-at.y);
    float distance=resolveDepth(uv,float2(0));
    float3 p=float3((uv*2-1)*halfExtent,-1)*distance;
    float3 n=stationViewNormal(uv,p,size,halfExtent);
    float noise=frac(52.9829189*frac(dot(uv*size,float2(.06711056,.00583715))));
    float blocked=stationBlocked(uv,p,n,noise,size,halfExtent);
    float3 color=currentColor.SampleLevel(clamped,at,0).rgb;
    return float4(stationOccluded(color,stationOpen(blocked,step(40.,distance)),false),1);
}
