#include "ripples.slang"

// Aim at a level bed before sampling scene depth so rails stay continuous.
float3 stationBend(float3 ray,float3 normal,bool hall) {
    float3 bent=refract(ray,normal,.751);
    return bent*((hall?.16:.69)/max(-bent.y,.3));
}

float2 stationThrough(float2 place,float2 aim,float2 slope) {
    return lerp(place,aim,.24)+slope*.116;
}

float3 stationBed(float3 base,float depth,float3 bent,float gathered,float sun,float tint) {
    float shimmer=gathered*smoothstep(0.,.34,depth);
    float3 clear=exp(-float3(.66,.28,.19)*depth/max(-normalize(bent).y,.3));
    float3 cloudy=lerp(float3(.009,.153,.205),float3(.016,.47,.54),sun)
        *lerp(float3(.86,1.17,.83),float3(.81,.82,1.17),tint);
    return base*(.93+shimmer)*clear+cloudy*(1-clear)*(.74+shimmer*.49);
}

// Both the bed and its reflection are in linear light.
float3 stationWater(float3 base,float3 reflection,float3 ray,float3 n,float3 sun,float visibility,
                    float wet,bool deep,float range,float3 fog) {
    float fresnel=.024+pow(1-saturate(dot(n,-ray)),4.7)*.957;
    float3 color;
    if(deep)color=lerp(base,reflection*float3(.88,.99,1.04),min(.94,.047+fresnel*.86));
    else color=lerp(base,lerp(base*float3(.53,.59,.61),reflection,min(.96,.25+fresnel*.95)),wet);
    float glint=max(dot(reflect(ray,n),sun),0.);
    color+=float3(1,.99,.91)*visibility*wet*(pow(glint,1860.)*17+pow(glint,140.)*.67);
    return lerp(color,fog,1-exp(range*range*-.000045));
}

// View space looks down -Z. Browser adapters supply distance in meters at a lower-left UV.
Texture2D<float> sceneDepth;
cbuffer TraceView {
    float2 scale;
    float2 jitter;
    float2 viewport;
    float2 depthToNearness;
};
float screenDistance(float2 uv) {
    int2 pixel=int2(clamp(floor(float2(uv.x,1-uv.y)*viewport),0.,viewport-1));
    return 1/(sceneDepth.Load(int3(pixel,0))*depthToNearness.x+depthToNearness.y);
}
float3 stationTrace(float3 origin,float3 direction,float2 projection,float2 shift) {
    float last=0;
    bool inFront=true;
    for(int i=1;i<=40;i++){
        float j=float(i);
        float t=.018+j*(.042+j*(.011+j*.00062));
        float3 p=origin+direction*t;
        float2 place=p.xy*.5*projection/max(-p.z,.05)+.5-shift*.5;
        if(p.z>=-.05||any(place<0)||any(place>1))break;
        float behind=-p.z-screenDistance(place);
        if(inFront&&behind>=0){
            float low=last;
            float high=t;
            for(int k=0;k<5;k++){
                float middle=(low+high)*.5;
                float3 q=origin+direction*middle;
                float2 at=q.xy*.5*projection/(-q.z)+.5-shift*.5;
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
// Only the texture layout and depth encoding differ between browser backends.
Texture2D<float4> dry, waves, erosion, lightMap;
Texture2D<float> banks, openness;
Texture2DArray<float4> mirrors;
TextureCube<float4> surroundings;
SamplerState linearClamp, tiled;
cbuffer WaterFrame {
    float3 eye;
    float time;
    float3 sun;
    bool planar;
    float3 fog;
    float2 levels;
    float2 mirrorSize;
    float2 puddleShare;
    float3 right, up, back;
    float4 footsteps[6];
    float4 lightRows[2];
};
float3 waveRead(float2 at) { return waves.SampleLevel(tiled,at,0).rgb; }
float3 footRead(int i) { return footsteps[i].xyz; }
float bankRead(float2 at) { return banks.SampleLevel(linearClamp,at,0); }
float stainRead(float2 at) { return erosion.SampleLevel(tiled,at,0).r; }
float waterLight(float3 point) {
    float4 p=float4(point,1);
    return lightMap.SampleLevel(linearClamp,float2(dot(lightRows[0],p),dot(lightRows[1],p)),0).r;
}
float3 skyRead(float3 dir,float level) { return surroundings.SampleLevel(linearClamp,dir,level).rgb; }
float3 mirrorRead(float2 uv,bool deep) { return mirrors.SampleLevel(linearClamp,float3(uv,deep?0:1),0).rgb; }
float3 dryRead(float2 uv) { return dry.SampleLevel(linearClamp,float2(uv.x,1-uv.y),0).rgb; }
float3 bedRead(float2 uv,float away) {
    return dryRead(uv)*openness.SampleLevel(linearClamp,float2(uv.x,1-uv.y),0);
}

float3 stationView(float3 v,float3 r,float3 u,float3 b) {
    return float3(dot(v,r),dot(v,u),dot(v,b));
}
float2 stationProject(float3 v,float2 projection) {
    return v.xy*.5*projection/max(-v.z,.001)+.5;
}
float3 stationWaves(float2 at,float seconds,bool track,float range) {
    float4 coords=stationWaveUV(at,seconds);
    float2 a=waveRead(coords.xy).rg-.5;
    float2 b=waveRead(coords.zw).gr-.5;
    float2 c=waveRead(stationFineWaveUV(at,seconds)).rg-.5;
    float2 slope=stationSlope(a,b,c,track,at,seconds);
    if(!track)for(int i=0;i<6;i++)slope+=stationFootRipple(at,seconds,footRead(i));
    return stationWaterNormal(slope,range);
}

// Pixel centers start at the upper left. All water UVs start at the lower left.
// Half extents measure the view one meter ahead. Alpha holds surface distance.
float4 stationFlood(float2 pixel,float2 extent,float2 halfView,float2 shift,float3 r,float3 u,float3 b,float3 viewer,
                    float2 heights,float seconds,float3 key,float3 haze,bool flatMirror,float2 size,float2 share) {
    float2 uv=pixel/extent;
    uv.y=1-uv.y;
    float2 projection=1/halfView;
    float away=screenDistance(uv);
    // Scene depth was rasterized with a subpixel shift. Undo it before comparing
    // the bed to the water plane. The tactile plates are only 1 mm below it.
    float3 p=float3((uv*2-1+shift)/projection,-1)*away;
    float3 delta=p.x*r+p.y*u+p.z*b;
    float3 bed=viewer+delta;
    float4 crossing=stationCrossing(viewer,delta,heights);
    float level=crossing.x;
    bool track=crossing.z>0,hall=crossing.w>0;
    bool deep=track||hall;
    float3 hit=viewer+delta*crossing.y;
    float margin=deep?0.:(bankRead(hit.xz/float2(8.5,108)+.5)-.5)*1.244;
    float wet=stationWet(crossing,hit.xz,viewer.y,bed.y,margin);
    if(wet<=0)return float4(bedRead(uv,away),max(1.,away));

    float3 ray=normalize(delta);
    float range=distance(viewer,hit);
    float3 n=stationWaves(hit.xz,seconds,track,range);
    float3 reflected=reflect(ray,n);
    float3 reflection;
    if(flatMirror&&(!hall||viewer.y<0)){
        float3 v=stationView(reflected*float3(1,-1,1),r,u,b);
        float2 sampleAt=stationMirrorUV(stationProject(v,projection),size,deep?float2(1):share);
        reflection=mirrorRead(sampleAt,deep);
    }else{
        float3 traced=0;
        if(reflected.y>0)traced=stationTrace(p*crossing.y,stationView(reflected,r,u,b),projection,shift);
        reflection=stationReflected(skyRead(reflected,.95),dryRead(traced.xy),traced.z,hall);
    }
    float lit=waterLight(hit+float3(0,.019,0));
    float3 below;
    if(deep){
        float3 bent=stationBend(ray,n,hall);
        float3 aim=stationView(hit+bent-viewer,r,u,b);
        float2 there=stationThrough(uv,stationProject(aim,projection)-shift*.5,n.xz/n.y);
        float2 at=uv;
        float bedDepth=away;
        // Reject foreground rails and silhouettes that the bent ray cannot reach.
        if(all(there>.001)&&all(there<.999)){
            float d=screenDistance(there);
            float2 xy=(there*2-1+shift)/projection;
            float3 candidate=viewer+(xy.x*r+xy.y*u-b)*d;
            if(candidate.y<level&&abs(candidate.x)<=8.36){
                at=there;
                bed=candidate;
                bedDepth=d;
            }
        }
        float depth=clamp(level-bed.y,0.,2.);
        float4 coords=stationCausticUV(bed.xz+key.xz*depth*.72,seconds);
        float gathered=min(2.6,stationCaustic(waveRead(coords.xy).b,waveRead(coords.zw).b)*1.43);
        below=stationBed(bedRead(at,bedDepth),depth,bent,gathered*waterLight(bed+float3(0,.045,0)),lit,stainRead(hit.xz*.123));
    }else below=bedRead(uv,away);
    return float4(stationWater(below,reflection,ray,n,key,lit,wet,deep,range,haze),max(1.,away*crossing.y));
}

[shader("fragment")]
float4 watertraceFragment(float4 pixel:SV_Position):SV_Target {
    return stationFlood(pixel.xy,viewport,1/scale,jitter,right,up,back,eye,levels,time,sun,fog,planar,mirrorSize,puddleShare);
}
