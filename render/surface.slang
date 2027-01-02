// The shadow adapters return reversed depth and a filtered visibility respectively.
// The browser bindings implement these two reads with their native depth formats.
DepthTexture2D depthMap;
SamplerComparisonState depthSampler;
float readBlocker(int2 p) { return depthMap.Load(int3(p,0)); }
float compareShadow(float2 uv,float z) { return depthMap.SampleCmpLevelZero(depthSampler,uv,z); }

#include "shadow.slang"
#include "atmosphere.slang"

#include "normal.slang"
#include "rooms.slang"

float stationTileVariation(float2 cell) {
    return frac(frac(dot(cell,float2(.06711,.5306)))*52.982);
}
// Atlas coordinates and signed gradient scale for one of sixteen mirrored tiles.
float4 stationTileUV(float2 grid,float4 own) {
    float pick=floor(own.x*16);
    float2 corner=float2(pick-4*floor(pick*.25),floor(pick*.25));
    float2 turn=sign(own.yz-.5);
    return float4(corner+((frac(grid)-.5)*turn+.5),turn)*.25;
}
float stationGrout(float2 grid,float2 footprint) {
    float2 blur=min(footprint,.28)*.5;
    float2 gap=.5-abs(frac(grid)-.5);
    float2 lines=1-smoothstep(float2(.003,.001)-blur,float2(.009,.005)+blur,gap);
    return max(lines.x,lines.y);
}

float4 stationPaving(float3 color,float roughness,float x,float variation,float grout,
                     float pits,float dirt,float scuffs,float2 relief) {
    float broken=(1-grout)*(1-smoothstep(.6,.76,relief.x));
    color*=float3(.96,.99,1)*(.875+variation*.2);
    color*=.97+clamp((pits-.108)*1.12,-.13,.21);
    color*=clamp(scuffs*1.05-.05,.28,1.);
    color*=lerp(.965,1.125,smoothstep(.06,.29,dirt));
    color*=1-(1-smoothstep(0.,.43,abs(abs(x)-3)))*.22;
    color*=(1-grout*.6)*(1+broken*.16)*lerp(.35,1.,relief.y);
    float r=roughness-.105+variation*.072+grout*.35+abs(pits-.09)*.34+(1-scuffs)*.36+broken*.3;
    return float4(color,clamp(r,.32,.94));
}

float4 stationPaint(float3 color,float roughness,float metal,float height,float fine,float stains,float cracks,float coating) {
    float splash=1-smoothstep(.018,.51,abs(height));
    float patina=clamp(.86+min(.31,fine)*.84+(stains-.11)*.66,.54,1.23);
    float bare=smoothstep(.46,.7,coating);
    float pits=smoothstep(.21,.52,fine*1.2+stains*.3)*bare*.6;
    color*=lerp(1.,patina*(.74+cracks*.26),.45+.55*bare);
    color*=1-splash*(.14+stains*.46);
    color=lerp(color,float3(.106,.056,.027),pits*.4*(1-metal*.6));
    return float4(color,clamp(roughness+pits*.25+(1-cracks)*.22,.08,.98));
}

// Damage, paint loss, living cover and corrosion share the same erosion samples.
float4 stationDecay(float3 detail,float stain,float runs,float grain,float metal,float height,float facing,float wear) {
    float damage=stain*.58+detail.r*.35+runs*.26+detail.b*.076+.052+grain*.63;
    float solid=smoothstep(.08,.52,metal);
    float loss=smoothstep(.77,1.08,damage+solid*.078);
    float low=1-smoothstep(.05,.89,abs(height));
    float growth=smoothstep(.92,1.21,damage+low*.348+step(.68,facing)*.141);
    float corrosion=clamp(.07+solid*.84+step(2.8,height)*.26,0.,.89);
    return float4(damage,wear==2?loss*.47:loss,growth,wear==2?.3:corrosion);
}

float3 stationRuin(float3 color,float4 decay,float detail,float grain,float seam,float flaked,
                   float3 oxide,float3 green,float wear) {
    float3 faded=lerp(color,float3(dot(color,float3(.26,.6,.14))),.43);
    faded=pow(max(faded,.001),.84)*float3(.89,.93,.887)*(wear==2?1.14:1.);
    float worn=smoothstep(.47,.99,decay.x);
    float shading=clamp(.89+grain*.22+detail*.26-worn*.35-seam*.25,.14,1.05);
    float3 bare=lerp(float3(.115,.124,.103)*(grain*4+.5),oxide,decay.w);
    return lerp(lerp(faded,bare,flaked)*shading,green,decay.z*.94);
}

float4 stationGrowth(float x,float margin,float stain,float detail,float grain,float mudHeight) {
    float edge=abs(x);
    float gutters=1-smoothstep(.21,1.23,min(edge,abs(edge-3.86)));
    float shore=1-smoothstep(.015,.35,abs(margin));
    float growth=smoothstep(.623,.851,stain*.57+detail*.46+grain*.69+gutters*.29+shore*.31+(mudHeight-.5)*.24);
    float pool=smoothstep(-.022,.091,margin);
    float mud=smoothstep(.52,.64,stain+(mudHeight-.5)*.2);
    float wet=growth*mud*(1-smoothstep(0.,.5,abs(margin)));
    return float4(growth,pool,mud,wet);
}

// Neighboring patches share the same offsets across soil, moss and oxide.
float stationTrackBed(float3 p) {
    float x=abs(p.x);
    return smoothstep(.002,.03,min(x-4.25,8.35-x))*step(p.y,-1.07);
}
// Project streaks down walls and across horizontal surfaces.
float2 stationWeatherUV(float3 p,float3 normal) {
    if(abs(normal.y)>.68)return p.xz;
    return float2(abs(normal.x)>.7?p.z:p.x,-p.y);
}
float2 stationSoilFinish(float metal,float flaked,float cover) {
    return float2(.9-cover*.5,metal*.24*(1-flaked));
}
// Roughness and remaining metal after weathering.
float2 stationWeather(float metal,float detail,float flaked) {
    float solid=smoothstep(.08,.52,metal);
    return float2(clamp(.66+detail*.27-solid*.14,.47,1.),metal*.24*(1-flaked));
}
float stationPatchIndex(float2 at) {
    return stationNoise(at*.33)*8;
}
float4 stationPatches(float index) {
    float first=floor(index)+2026;
    return sin(float4(3,7,3,7)*float4(first,first,first+1,first+1));
}
float3 stationMoss(float3 sprigs,float detail,float grain) {
    float3 velvet=float3(.098,.233,.019)*(.26+detail*.85+grain*2.24);
    return lerp(sprigs*float3(1.08,1.77,.94),velvet,.43);
}
float stationFlakes(float grain,float detail,float flaked,float seam) {
    return grain*.002+detail*.0014+flaked*.00085-seam*.002;
}
// RGB is diffuse reflectance. Alpha is the relief height in meters for the normal gradient.
float4 stationSoil(float3 base,float4 earth,float3 moss,float4 cover,float detail,float seam,float flakes) {
    float3 soil=lerp(moss,earth.rgb*float3(1.25,1.2,1.1),cover.z)*(1-cover.w*.45);
    float3 color=lerp(base*1.27*(.57+detail),soil,cover.x*(1-cover.y*.81))*(1-seam*.81);
    float height=(flakes+cover.x*(.006+earth.a*cover.z*.014)+dot(color,float3(.3,.62,.08))*.006-seam*.009)*(1-cover.y*.7);
    return float4(color,height);
}

float4 stationMirror(float3 ray,float3 n,float roughness) {
    float r2=roughness*roughness;
    return float4(normalize(lerp(reflect(ray,n),n,r2*r2)),roughness*(2-roughness));
}

// Packed scan result is normal slope, color multiplier and roughness.
float stationRelief(float scan) {
    return scan<=41?.06:(scan<=63?.35:1.);
}
// Slant the patch grid so vertical walls also vary. Depth changes slowly across seams.
float3 stationVariation(float3 at,float kind,float seed) {
    float2 place=at.xz+at.y*float2(.37,-.61)+kind*float2(17.3,5.9)+seed;
    float patches=stationNoise(place*.8)*7;
    return float3(floor(patches),smoothstep(.35,.65,frac(patches)),.975+.425*sin(patches*1.7+kind));
}

float stationWear(float scan,float roughness,float metal,bool summer) {
    if(summer)return 1;
    if(scan>63&&scan<=89)return .2;
    if(scan<=41&&roughness<.5)return .3;
    return (scan<=63&&(scan>41||metal<=.2))?.5:1.;
}
// Project the scan along the unperturbed surface. A normal map must never
// change which pair of axes the scan uses.
float2 stationScanFrame(float3 at,float3 geometric,out float3 right,out float3 up) {
    bool floorFace=abs(geometric.y)>.62;
    right=abs(geometric.x)>.7&&!floorFace?float3(0,0,1):float3(1,0,0);
    up=floorFace?float3(0,0,1):float3(0,1,0);
    return float2(dot(at,right),dot(at,up))/1.4;
}
float stationScanRange(float2 dx,float2 dy,bool mirror) {
    float pixel=min(length(dx),length(dy))*1.4;
    return mirror?0.:1-smoothstep(.0025,.01,pixel);
}
float stationDepth(float strength,float near,float relief,float metal) {
    return .011*strength*near*relief*(1-.85*saturate(metal*1.6));
}
float4 stationScan(float scan,float3 sampleHeights,float3 fine,float strength,float near,float metal,float rough) {
    float relief=stationRelief(scan);
    float detail=sampleHeights.x-.5;
    float2 slope=sampleHeights.yz-sampleHeights.x;
    if(scan>=105)slope*=.012*384/1.4;
    else {
        slope*=.4+near*relief*1.6;
        detail+=(fine.x-.5)*.45*near*relief;
        slope+=(fine.yz-fine.x)*.7*near*relief;
    }
    slope*=strength*(1-metal*.6);
    float hollow=1-near*relief*strength*.5*smoothstep(.02,.3,-detail)*(1-metal*.7);
    float contrast=scan>=105?.25:(scan<=41?.3:1.7);
    float gain=max(1+detail*strength*contrast,.1)*hollow;
    return float4(slope*.95,gain,clamp(rough-detail*strength*(scan<=41?.9:.6),.06,1.));
}
float3 stationEmboss(float3 n,float3 across,float3 along,float2 gradient) {
    float3 a=cross(along,n),b=cross(n,across);
    float area=dot(across,a);
    return normalize(n-sign(area)*(a*gradient.x+b*gradient.y)/max(abs(area),.000001));
}
float2 stationTileSlope(float3 heights,float2 reach,float2 tile) {
    return (heights.yz-heights.x)*.012/(reach*tile);
}

// Blend the photographed normal with the slope of the sculpted tile underneath.
float3 stationTileNormal(float3 mapped,float3 heights,float2 reach,float2 span) {
    float2 slope=stationTileSlope(heights,reach,span);
    return normalize(mapped-float3(slope.x,0,slope.y));
}

// Optical thickness and reflected shine. Distant cells represent many overlapping leaves.
float2 stationLeafOptics(float kind,float2 uv,float3 base,bool distant) {
    if(distant)return float2(.95,1);
    if(kind==4)return float2(.86,1); // Falling leaves.
    return float2(stationThickness(kind,uv,base),kind>=2?1.:0.);
}

// The underside receives both forward-scattered sun and diffuse probe light.
float3 stationLeafSun(float3 transmission,float thickness,float3 normal,float3 sun,float3 ray) {
    return stationLeaf(transmission,thickness,-dot(normal,sun),dot(ray,sun));
}
float3 stationLeafBounce(float3 light,float3 transmission) {
    return light*transmission*.46;
}
// Keep the two contributions separate until the eclipse has attenuated the sun.
float3 stationLeafLight(float3 color,float thickness,float3 n,float3 sun,float3 ray,
                        float3 arriving,float3 probe,out float3 bounce) {
    float3 through=stationTransmission(color,thickness);
    bounce=stationLeafBounce(probe,through);
    return arriving*stationLeafSun(through,thickness,n,sun,ray);
}
float3 stationCrown(float3 color,float age) {
    return color*lerp(float3(.62,.78,.55),float3(1.42,1.16,.82),smoothstep(.15,.7,age));
}
// Only the street canopy ages in place. Wild branches carry per-vertex color.
float2 stationLeafUV(float3 p,bool crown) {
    return crown?p.xz*.047+p.yy*.031:p.xz*4.47;
}
float4 stationLeafFinish(float3 color,float rough,float kind,bool crown,bool distant,float2 variation) {
    if(distant)return float4(color,.8);
    if(crown)return float4(stationCrown(color,variation.x),rough);
    if(kind==3)return stationLily(color,variation);
    return float4(color,rough);
}
float3 stationSteel(float3 p,float3 n,float pixel) {
    float across=p.y-p.x*sign(n.x+.001);
    float fine=stationNoise(float2(p.z*9,across*2900))-.5;
    float broad=stationNoise(float2(p.z*3.1+40,across*460))-.5;
    float lines=fine*(1-smoothstep(.0001,.0004,pixel))+broad*(1-smoothstep(.0008,.003,pixel));
    float slid=smoothstep(.55,.85,stationNoise(float2(p.z*95,across*4+7)))*smoothstep(.3,.9,n.y);
    float dull=stationNoise(p.zy*31+p.xx*31);
    return float3(1+.16*lines+.22*slid-.12*dull,.12*dull+.08*lines-.1*slid,lines*.16);
}
float2 stationCoat(float strength,float nv,float vh) {
    return strength*(.04+.96*pow(1-saturate(float2(nv,vh)),5.));
}
float stationCoating(float metal,float rough) {
    return (1-smoothstep(.3,.4,metal))*(1-smoothstep(.42,.52,rough));
}

// Slides share a sheet. Scale the gradients along with the horizontal coordinate.
float3 stationSlide(float2 uv,float slides,float seconds,bool summer) {
    float turn=summer?0:seconds/6;
    float gone=floor(turn)+smoothstep(1-.7/6,1.,frac(turn));
    return float3(frac((uv.x+gone)/slides),uv.y,1/slides);
}

// Front and back surface reflections remain visible through a clear pane.
float4 stationGlass(float3 lit,float3 mirrored,float opacity,float roughness,float facing) {
    float polish=1-smoothstep(.2,.32,roughness);
    float face=.04+.96*pow(1-saturate(facing),5.);
    float reflected=polish*2*face/(1+face)*(1-opacity);
    float covered=opacity+reflected;
    return float4((lit*opacity+mirrored*reflected)/max(covered,1e-4),covered);
}

struct DetailInput {
    float3 world : TEXCOORD0;
    float3 normal : TEXCOORD1;
    float2 uv : TEXCOORD2;
    float3 albedo : TEXCOORD3;
    float3 slope : TEXCOORD4;
    float4 wear : TEXCOORD5;
    float4 finish : TEXCOORD6;
    float4 position : SV_Position;
};
cbuffer SurfaceView {
    float4 sunRows[3];
    float4 sunDirection;
    float4 eyePosition;
    float2 depthSize;
    float2 viewport;
    float2 sunPlace;
    float time;
    float averageLogLight;
    float slides;
    float opacity;
};
Texture2D<float2> tileMap;
Texture2D<float4> soilMap;
Texture2D<float4> erosionMap;
TextureCube<float4> environmentMap;
SamplerState environmentSampler;

[shader("fragment")]
float4 surfaceFragment(DetailInput s) : SV_Target {
    if(slides>0)s.uv=stationSlide(s.uv,slides,time,s.finish.w>=2).xy;
    float3 n=stationTilt(normalize(s.normal),ddx(s.world),-ddy(s.world),ddx(s.uv),-ddy(s.uv),s.slope);
    if(s.finish.w>0&&s.finish.w<2){
        n=stationTileNormal(n,s.wear.xyz,max(fwidth(s.uv),1./512.),float2(.295,.59));
    }
    if(s.finish.w<0)n=stationEmboss(n,ddx(s.world),ddy(s.world),float2(ddx(s.wear.x),ddy(s.wear.x)));
    float4 p=float4(s.world+n*.008,1);
    float3 clip=float3(dot(sunRows[0],p),dot(sunRows[1],p),dot(sunRows[2],p));
    float visibility=stationShadow(clip,n,sunRows[0].xyz,sunRows[1].xyz,sunRows[2].xyz,depthSize,s.position.xy,-1.);
    if(s.finish.w>=2)visibility*=stationCloud(s.world,sunDirection.xyz,time);
    float grout=stationGrout(s.uv,fwidth(s.uv));
    float2 sculpt=float2(1);
    if(s.finish.w>0&&s.finish.w<2){
        float4 own=stationSeeded(floor(s.uv));
        float4 atlas=stationTileUV(s.uv,own);
        sculpt=tileMap.SampleGrad(environmentSampler,atlas.xy,ddx(s.uv)*atlas.zw,ddy(s.uv)*atlas.zw);
        sculpt.x*=lerp(.94,1.,own.w);
    }
    float4 surface=s.finish.w>0?
        stationPaving(s.albedo,s.finish.x,s.world.x,stationTileVariation(floor(s.uv)),grout,s.wear.x,s.wear.y,s.wear.z,sculpt):
        stationPaint(s.albedo,s.finish.x,s.finish.y,s.world.y,s.wear.x,s.wear.y,s.wear.z,s.finish.x);
    if(s.finish.w==0&&s.finish.z>0){
        float scan=s.finish.z;
        float strength=stationWear(scan,s.finish.x,s.finish.y,false)*stationVariation(s.world,scan,2026).z;
        float3 right,up;
        float2 uv=stationScanFrame(s.world,normalize(s.normal),right,up);
        float nearView=stationScanRange(ddx(uv),ddy(uv),false);
        float depth=stationDepth(strength,nearView,stationRelief(scan),s.finish.y);
        float4 sampled=stationScan(scan,s.wear.xyz,s.slope,strength,nearView,s.finish.y,s.finish.x);
        surface.rgb*=sampled.z;
        surface.w=sampled.w;
        n=normalize(n-right*sampled.x-up*sampled.y-normalize(s.normal)*depth);
    }
    if(s.finish.w<0){
        float2 at=stationWeatherUV(s.world,s.normal);
        float stain=erosionMap.Sample(environmentSampler,at*.143).r;
        float4 decay=stationDecay(s.wear.xyz,stain,s.wear.y,s.wear.z,s.finish.y,s.world.y,abs(n.y),-s.finish.w);
        surface.w=stationWeather(s.finish.y,s.wear.x,decay.y).x;
        surface.rgb=stationRuin(surface.rgb,decay,s.wear.x,s.wear.z,s.wear.w,decay.y*.94,s.albedo,s.slope,-s.finish.w);
    }
    if(s.finish.w==2){
        float index=stationPatchIndex(s.world.xz);
        float4 patchUV=stationPatches(index);
        float4 earth=lerp(soilMap.SampleLevel(environmentSampler,s.world.xz*.77+patchUV.xy,0),
                          soilMap.SampleLevel(environmentSampler,s.world.xz*.77+patchUV.zw,0),
                          smoothstep(.42,.58,frac(index)));
        float4 growth=stationGrowth(s.world.x,s.finish.z,s.wear.x,s.wear.y,s.wear.z,earth.a);
        float3 moss=stationMoss(s.slope,s.wear.y,s.wear.z);
        float4 ground=stationSoil(surface.rgb,earth,moss,growth,s.wear.y,s.wear.w,stationFlakes(s.wear.z,s.wear.y,0,s.wear.w));
        surface.rgb=ground.rgb;
        surface.w=stationSoilFinish(s.finish.y,0,growth.w).x;
    }
    if(s.finish.w==1.5){
        float3 steel=stationSteel(s.world,n,max(fwidth(s.world.z),fwidth(s.world.y-s.world.x*sign(n.x+.001))));
        surface.rgb*=steel.x;
        surface.w+=steel.y;
        n=normalize(n+cross(float3(0,0,1),n)*steel.z);
    }
    float3 path=s.world-eyePosition.xyz;
    float3 ray=normalize(path);
    float4 mirror=stationMirror(ray,n,surface.w);
    float3 reflected=environmentMap.SampleLevel(environmentSampler,mirror.xyz,mirror.w*6).rgb;
    float3 base=surface.rgb*(.2+visibility*saturate(dot(sunDirection.xyz,n)));
    if(s.finish.w==0){
        float2 coat=stationCoat(stationCoating(s.finish.y,s.finish.x),dot(n,-ray),dot(-ray,normalize(sunDirection.xyz-ray)));
        base=lerp(base,reflected,coat.x)+visibility*coat.y;
    }
    if(s.finish.w==3)
        base=lerp(base,stationDrowned(s.world,base,s.wear.xyz,s.wear.x,s.wear.y,s.wear.z,s.albedo,s.slope),stationTrackBed(s.world));
    if(s.finish.w==-4){
        float3 emission;
        float4 pane=stationWindow(s.uv,fwidth(s.uv),normalize(s.normal),ray,round(s.wear.w),s.finish.y,s.wear.x,emission);
        base=lerp(base,pane.rgb,pane.a)+emission;
    }
    if(s.finish.w>=4){
        float kind=s.finish.w-4;
        float thickness=stationLeafOptics(kind,s.uv,s.albedo,false).x;
        bool crown=kind==1;
        float2 variation=erosionMap.Sample(environmentSampler,stationLeafUV(s.world,crown)).rb;
        base=stationLeafFinish(base,surface.w,kind,crown,false,variation).rgb;
        float3 bounce;
        base+=stationLeafLight(s.albedo,thickness,n,sunDirection.xyz,ray,visibility,
                               environmentMap.SampleLevel(environmentSampler,-n,5).rgb,bounce);
        base+=bounce;
    }
    float reach=min(length(path),39.);
    float3 origin=float3(dot(sunRows[0],float4(eyePosition.xyz,1)),dot(sunRows[1],float4(eyePosition.xyz,1)),dot(sunRows[2],float4(eyePosition.xyz,1)));
    float3 scale=float3(.5,-.5,1);
    float3 stride=(clip-origin)*scale*reach/(32*max(length(path),.001));
    float3 air=stationShafts(origin*scale+float3(.5,.5,0),stride,s.position.xy,reach,dot(ray,sunDirection.xyz),s.finish.w>=2);
    air+=stationGlare(s.position.xy/viewport,sunPlace,viewport.x/viewport.y,visibility);
    float exposure=stationExposure(averageLogLight,s.finish.w>=2,0);
    return stationGlass(exposure*(air+base),reflected*exposure,opacity,surface.w,dot(n,-ray));
}
