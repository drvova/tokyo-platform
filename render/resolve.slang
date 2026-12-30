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

// Contrast-adaptive sharpening after Lottes. Inputs are luminance / (1 + luminance).
float stationCrisp(float middle,float4 around) {
    float low=min(middle,min(min(around.x,around.y),min(around.z,around.w)));
    float high=max(middle,max(max(around.x,around.y),max(around.z,around.w)));
    float room=sqrt(saturate(min(low,1-high)/max(high,.001)));
    float sharp=clamp(middle+(middle-dot(around,float4(.25)))*room*.7,low*.94,min(high*1.05,.99));
    return sharp*(1-middle)/max(middle*(1-sharp),.0001);
}

Texture2D<float4> currentColor,previousColor;
Texture2D<float> distanceMap;
SamplerState clamped;
cbuffer ResolveFrame {
    float2 size;
    float2 halfExtent;
    float2 jitter;
    float4 previousRows[3];
    bool first;
};
float3 towards(float2 uv,float2 offset,float3 p) {
    float2 at=uv+offset/size;
    float z=distanceMap.SampleLevel(clamped,at,0);
    return float3((at*2-1)*halfExtent,-1)*z-p;
}
[shader("fragment")]
float4 resolveFragment(float4 position:SV_Position):SV_Target {
    float2 uv=position.xy/size;
    float distance=distanceMap.SampleLevel(clamped,uv,0);
    float3 p=float3((uv*2-1)*halfExtent,-1)*distance;
    float3 n=stationFacing(-towards(uv,float2(-1,0),p),towards(uv,float2(1,0),p),
                           towards(uv,float2(0,1),p),-towards(uv,float2(0,-1),p));
    float turn=frac(52.9829189*frac(dot(position.xy,float2(.06711056,.00583715))))*6.283;
    float2 d=float2(cos(turn),sin(turn));
    float blocked=0;
    for(int i=0;i<18;i++){
        blocked+=stationBlock(n,towards(uv,stationRay(d,i,size.y,distance),p));
        d=stationTurn(d);
    }
    float3 color=currentColor.SampleLevel(clamped,uv,0).rgb;
    float luminance=max(.0001,dot(color,float3(.2126,.7152,.0722)));
    float4 neighbors=0;
    for(int tap=0;tap<4;tap++){
        float2 offset=tap<2?float2(1,0):float2(0,1);
        float3 sampleColor=currentColor.SampleLevel(clamped,uv+offset*(tap%2==0?1:-1)/size,0).rgb;
        neighbors[tap]=max(.0001,dot(sampleColor,float3(.2126,.7152,.0722)));
    }
    if(!first){
        float3 mean=0,squares=0;
        for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){
            float3 c=stationCompress(currentColor.SampleLevel(clamped,uv+float2(x,y)/size,0).rgb);
            mean+=c/9;
            squares+=c*c/9;
        }
        float4 point=float4(p,1);
        float3 before=float3(dot(previousRows[0],point),dot(previousRows[1],point),dot(previousRows[2],point));
        float2 motion=stationMotion(uv,jitter,before);
        float2 source=uv-motion;
        if(all(source>0)&&all(source<1)&&before.z>.01){
            float2 at=source*size-.5;
            float4 wx=stationCubic(frac(at.x)),wy=stationCubic(frac(at.y));
            float3 past=0;
            for(int j=0;j<4;j++)for(int k=0;k<4;k++)
                past+=previousColor.SampleLevel(clamped,(floor(at)+float2(k,j)-.5)/size,0).rgb*wx[k]*wy[j];
            color=stationTemporal(color,max(past,0.),mean,squares,motion*size);
        }
    }
    color*=stationCrisp(luminance/(1+luminance),neighbors/(1+neighbors));
    return float4(stationOccluded(color,stationOpen(blocked,step(40.,distance)),false),1);
}
