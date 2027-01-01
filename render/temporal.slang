// Compress highlights before measuring the 3x3 neighborhood in luminance and two hues.
float3 stationCompress(float3 color) {
    float3 c=color/(1+max(dot(color,float3(.2126,.7152,.0722)),0.));
    float orange=c.r-c.b;
    float middle=c.b+orange*.5;
    float green=c.g-middle;
    return float3(middle+green*.5,orange,green);
}
float3 stationExpand(float3 c) {
    float middle=c.x-c.z*.5;
    float blue=middle-c.y*.5;
    float3 color=max(float3(blue+c.y,c.z+middle,blue),0.);
    return color/max(1-dot(color,float3(.2126,.7152,.0722)),.001);
}
float4 stationCubic(float f) {
    float a=f*f-f*f*f*.5-f*.5;
    float b=f*f*f*1.5-f*f*2.5+1;
    float d=f*f*f*.5-f*f*.5;
    return float4(a,b,1-a-b-d,d);
}
float2 stationMotion(float2 followed,float2 jitter,float3 before) {
    return followed-jitter*.5-(before.xy/max(before.z,.0001)*.5+.5);
}
float3 stationTemporal(float3 color,float3 history,float3 mean,float3 squares,float2 motionPixels) {
    float3 spread=sqrt(max(squares-mean*mean,0.))*1.25;
    float3 past=clamp(stationCompress(history),mean-spread,mean+spread);
    float share=lerp(.08,.22,saturate(length(motionPixels)*.25));
    return stationExpand(lerp(past,stationCompress(color),share));
}

// Fetches use top-left texels. Motion and projection use a lower-left origin.
Texture2D<float4> currentColor,previousColor;
Texture2D<float> distanceMap;
SamplerState clamped;
cbuffer TemporalFrame {
    float2 size;
    float2 halfExtent;
    float2 jitter;
    float4 previousRows[3];
    bool first;
};
float3 currentRead(int2 at) { return currentColor.Load(int3(at,0)).rgb; }
float temporalDepth(int2 at) { return distanceMap.Load(int3(at,0)); }
float3 historyRead(float2 uv) { return previousColor.SampleLevel(clamped,uv,0).rgb; }
float3 beforeClip(float3 p) {
    float4 point=float4(p,1);
    return float3(dot(previousRows[0],point),dot(previousRows[1],point),dot(previousRows[2],point));
}

// Five bilinear taps approximate Catmull-Rom, omitting the faint corner samples.
float3 stationHistory(float2 uv,float2 extent) {
    float2 pos=uv*extent;
    float2 center=floor(pos-.5)+.5;
    float2 f=pos-center;
    float4 x=stationCubic(f.x),y=stationCubic(f.y);
    float2 middle=float2(x.y+x.z,y.y+y.z);
    float2 mid=(center+float2(x.z,y.z)/middle)/extent;
    float2 low=(center-1)/extent,high=(center+2)/extent;
    float4 w=float4(middle.x*y.x,x.x*middle.y,x.w*middle.y,middle.x*y.w);
    float central=middle.x*middle.y;
    float3 sum=historyRead(float2(mid.x,low.y))*w.x
        +historyRead(float2(low.x,mid.y))*w.y
        +historyRead(mid)*central
        +historyRead(float2(high.x,mid.y))*w.z
        +historyRead(float2(mid.x,high.y))*w.w;
    return max(sum/(w.x+w.y+central+w.z+w.w),0.);
}

float3 stationResolve(float2 pixel,float2 extent,float2 halfView,float2 shift,bool reset) {
    int2 texel=int2(floor(pixel));
    float3 color=currentRead(texel);
    if(reset)return color;
    float3 mean=0,squares=0;
    float nearest=1e9;
    float2 aside=0;
    // Traverse in the same order on both backends so equal-depth ties agree.
    for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){
        int2 neighbor=clamp(texel+int2(x,y),int2(0),int2(extent)-1);
        float d=temporalDepth(neighbor);
        if(d<nearest){nearest=d;aside=float2(x,-y);}
        float3 c=stationCompress(currentRead(neighbor));
        mean+=c/9;
        squares+=c*c/9;
    }
    float2 place=pixel/extent;
    place.y=1-place.y;
    float2 followed=place+aside/extent;
    float3 before=beforeClip(float3((followed*2-1-shift)*halfView,-1)*nearest);
    float2 motion=stationMotion(followed,shift,before);
    float2 source=place-motion;
    if(any(source<=0)||any(source>=1)||before.z<=.01)return color;
    float3 past=stationHistory(float2(source.x,1-source.y),extent);
    return stationTemporal(color,past,mean,squares,motion*extent);
}
[shader("fragment")]
float4 temporalFragment(float4 position:SV_Position):SV_Target {
    return float4(stationResolve(position.xy,size,halfExtent,jitter,first),1);
}
