// Linear-light functions. Resource bindings and depth conventions belong to the backend.
float2 stationPanorama(float3 ray,float3 sun,bool summer) {
    float elevation=asin(clamp(ray.y,-1.,1.));
    float azimuth=atan2(ray.z,ray.x)-atan2(sun.z,sun.x);
    float height=asin(sun.y);
    float lift=summer?0.:(height-.0399)*(1-smoothstep(height,1.55,elevation));
    return float2((summer?.595:.60034)+azimuth/6.28318530718,.5+(elevation-lift)/3.14159265359);
}

float3 stationSky(float3 ray, float3 sun, float3 radiance, bool summer) {
    float d=distance(ray,sun);
    if(summer){
        float clouds=smoothstep(.46,.93,radiance.r/max(.001,radiance.b));
        float3 clearSky=lerp(float3(.097,.41,1.04),float3(.012,.146,.69),smoothstep(.02,.75,ray.y));
        float3 blue=clearSky*(.67+min(2.,radiance.b)*1.34);
        float3 disc=float3(1,.94,.82)*(.006/(d*d+.002)+(1-smoothstep(.005,.008,d))*35);
        return min(lerp(blue,radiance*float3(1.83,2.02,2.26),clouds)+disc,42.);
    }
    float3 high=lerp(float3(.19,.4,.78),radiance*float3(.38,.46,.65),.71);
    float3 horizon=lerp(float3(.89,.485,.232),float3(.27,.51,.85),smoothstep(.015,.52,ray.y));
    float3 base=lerp(horizon,high,smoothstep(.23,.57,ray.y));
    float3 halo=float3(1,.465,.091)*(.047/(d*d+.014)+(1-smoothstep(.007,.009,d))*38);
    return base+halo+float3(1,.53,.19)*min(.53,radiance*.049)*exp(d*-2.9);
}

float4 stationAir(float3 path, float height, float3 sun, float density, float fall) {
    float away=length(path);
    float rise=path.y*fall;
    float along=(abs(rise)>.001?(1-exp(-rise))/rise:1)*exp(-max(height,-2.)*fall);
    float depth=density*away;
    float ahead=dot(path,sun)/max(away,.001);
    float phase=pow(.38*.38/(1+.62*.62-1.24*ahead),1.5);
    return float4(exp(-depth*depth*along*float3(.84,1,1.22)),phase);
}

float stationLobe(float roughness,float nl,float nv,float nh) {
    float alpha=roughness*roughness;
    float a2=alpha*alpha;
    float visibility=.5/max(nl*sqrt(a2+(1-a2)*nv*nv)+nv*sqrt(a2+(1-a2)*nl*nl),1e-6);
    float d=1-nh*nh*(1-a2);
    return visibility*a2/(d*d*3.14159265359);
}

float3 stationDirect(float3 n,float3 eyeDir,float3 sun,float3 arriving,float3 diffuse,float3 f0,float roughness,float2 dfg) {
    float nl=saturate(dot(n,sun));
    float3 h=normalize(sun+eyeDir);
    float vh=saturate(dot(eyeDir,h));
    float grazing=exp2((-5.55473*vh-6.98316)*vh);
    float transmitted=1-lerp(.04,1.,grazing);
    float lobe=stationLobe(roughness,nl,saturate(dot(n,eyeDir)),saturate(dot(n,h)));
    float3 repeated=1+f0*(1/(dfg.x+dfg.y)-1);
    return nl*arriving*(diffuse/3.14159265359*transmitted+lerp(f0,float3(1),grazing)*lobe*repeated);
}

float stationFalloff(float reach,float3 offset) {
    float d2=dot(offset,offset);
    float share=d2/(reach*reach);
    float window=saturate(1-share*share);
    return window*window/max(d2,.02);
}

float stationInside(float3 p) {
    if(p.x>=3.8||p.x<=-5.7||p.z>=-12||p.z<=-38.5||p.y>=-.7)return 0;
    float roof=max(1-smoothstep(-21.,-19.4,p.z),step(1.1,abs(p.x)))*step(p.y,-1.7);
    return max(smoothstep(1.2,3.,-p.y),roof);
}

#include "eclipse.slang"
#include "lighting.slang"

// AgX by Troy Sobotka, fitted by Benjamin Wrensch.
float3 stationAgx(float3 light) {
    float3 inset=light.r*float3(.842479062,.0423282423,.0423756549)
        +light.g*float3(.0784336,.878468636,.0784336)+light.b*float3(.0792237451,.0791661275,.879142974);
    float3 x=saturate((log2(max(inset,1e-10))+12.47393)/16.5);
    float3 x2=x*x, x4=x2*x2;
    float3 curve=15.5*x4*x2-40.14*x4*x+31.96*x4-6.868*x2*x+.4298*x2+.1191*x-.00232;
    float3 ink=pow(saturate(curve),1.36);
    float luma=dot(ink,float3(.2126,.7152,.0722));
    float3 p=max(lerp(float3(luma),ink,1.3),0.);
    float3 outset=p.r*float3(1.19687901,-.0528968518,-.0529716355)
        +p.g*float3(-.0980208811,1.15190313,-.0980434501)+p.b*float3(-.0990297441,-.0989611768,1.15107367);
    return pow(saturate(outset),2.2);
}

float4 stationGrade(float3 color,float edge,bool summer) {
    float exposure=summer?1.95:1.82;
    float3 tone=stationAgx(color*exposure*(1-(summer?.109:.204)*edge));
    float luma=dot(tone,float3(.23,.69,.08));
    tone=lerp(float3(luma),tone,summer?1.086:.868);
    if(summer)tone*=lerp(float3(.78,.996,1.17),float3(1.014,1.005,.978),smoothstep(.03,.55,luma));
    tone+=(summer?float3(.0075,.018,.025):float3(.0015,.006,.012))*(1-smoothstep(0.,.32,luma));
    return float4(max(tone,0.),luma);
}

float3 stationLeaving(float3 p,float3 n,float3 color,float3 key,float3 bounce,float3 emission,
                      float3 eclipse,float4 air,float3 fog,float3 glow) {
    float3 lit=stationEclipse(p,n,color,key,bounce,eclipse)+emission*stationElectricity(p,eclipse);
    return lerp(fog+glow*air.w,lit,air.xyz);
}

// Return linear color and pre-tint luminance so both film paths use the same grain amplitude.
float4 stationDevelop(float3 color,float3 glow,float3 air,float3 glare,bool summer,float night,
                      float disk,float flash,float3 ray,float3 sun,float metered,float edge) {
    color+=stationFilmLight(glow,air,glare,summer,night,disk,flash,ray,sun);
    return stationGrade(color*metered,edge,summer);
}

// Standalone forward pass for renderers without the station's deferred effects.
struct SurfaceInput {
    float3 path : TEXCOORD0;
    float3 normal : TEXCOORD1;
    float3 albedo : TEXCOORD2;
    float3 irradiance : TEXCOORD3;
    float3 sun : TEXCOORD4;
    float3 power : TEXCOORD5;
    float4 fog : TEXCOORD6;
    float4 glow : TEXCOORD7;
    float4 eye : TEXCOORD8;
    float4 lamp : TEXCOORD9;
};
cbuffer StationLight {
    float2 lensUV;
    float2 sunPlace;
    float4 lampEnd;
    float4 lampColor;
    float trainNose;
    float3 eclipse;
    float3 emission;
    float aspect;
    float4 glare;
    float4 bloom;
    float4 shafts;
    float4 depthFilter;
};
Texture3D<float4> probeVolume;
Texture2D<float4> panorama;
SamplerState panoramaSampler;
[shader("fragment")]
float4 environmentFragment(SurfaceInput s) : SV_Target {
    float3 n=normalize(s.normal);
    float4 air=stationAir(s.path,s.eye.y,s.sun,s.fog.w,s.glow.w);
    bool summer=s.eye.w<-1||s.eye.w>0;
    float3 p=s.path+s.eye.xyz;
    float3 v=-normalize(s.path);
    float sunlit=summer?1.:stationTrainShadow(p,s.sun,trainNose);
    float3 direct=stationDirect(n,v,s.sun,s.power*sunlit,s.albedo,.04,.65,float2(1,0));
    float3 cell=stationProbeCell(p,n);
    float3 axes=(stationProbeFace(n)+cell.x)/6;
    float3 incoming=stationProbe(stationAmbient(p,n,summer),n,
        probeVolume.SampleLevel(panoramaSampler,float3(axes.x,cell.yz),0).rgb,
        probeVolume.SampleLevel(panoramaSampler,float3(axes.y,cell.yz),0).rgb,
        probeVolume.SampleLevel(panoramaSampler,float3(axes.z,cell.yz),0).rgb);
    float3 indirect=incoming+stationInside(p)*stationLamp(p,n,0.,s.lamp,lampEnd,lampColor.rgb,summer);
    float3 shine=stationLampShine(p,n,v,.04,.65,s.lamp,lampEnd,lampColor.rgb,summer);
    float3 lit=direct+indirect*s.albedo+shine*stationInside(p)+s.irradiance*lerp(1.,lampColor.w,stationLocalShine(p,.65));
    float3 color=stationLeaving(p,n,s.albedo,direct,lit-direct,emission,eclipse,air,s.fog.xyz,s.glow.xyz);
    if(s.eye.w<0){
        float3 ray=normalize(s.path);
        float2 uv=stationPanorama(ray,s.sun,summer);
        color=stationSky(ray,s.sun,panorama.SampleLevel(panoramaSampler,uv,0).rgb,summer);
    }
    float4 lens=stationLens(lensUV*2-1,sunPlace,aspect,eclipse.x,eclipse.y);
    float weight=stationDepthWeight(depthFilter.x,length(s.path),depthFilter.yz,.5,.004,120.);
    float4 grade=stationDevelop(color,bloom.rgb,shafts.rgb*weight/max(shafts.w,.0001),glare.rgb,
                                summer,bloom.w,eclipse.y,lens.z,-v,s.sun,1.,0.);
    return float4(stationEncode(grade.rgb),1);
}
