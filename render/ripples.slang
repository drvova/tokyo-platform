// Red and green store slopes. Blue stores light gathered on the bed.
float4 stationWaveUV(float2 at,float time) {
    float2 drift=float2(.028,-.052)*time;
    return float4(at*float2(.33,.51)+drift,at.yx*float2(.61,.38)-drift*.77);
}
float2 stationFineWaveUV(float2 at,float time) {
    return at*float2(1.64,2.1)+float2(.028,-.052)*time*1.62;
}
float4 stationCausticUV(float2 at,float time) {
    float2 drift=float2(.019,-.031)*time;
    return float4(at*.446+drift,at.yx*.446*1.38-drift*.81);
}
float stationCaustic(float a,float b) {
    return a*b*1.8+(a+b)*.54;
}
float2 stationRing(float2 v,float age,float speed) {
    float r=length(v);
    float u=r-age*speed;
    float band=exp(abs(u)*-11)+exp(abs(u+.19)*-6)*.44;
    float height=cos(u*59)*band*smoothstep(0.,.09,age)*(1-smoothstep(.17,1.68,age));
    return v*height/max(r,.014);
}
float stationDropSeed(float2 cell) {
    return frac(52.9829189*frac(dot(cell,float2(.06711056,.00583715))));
}
float2 stationSlope(float2 a,float2 b,float2 c,bool flooded,float2 at,float time) {
    float2 slope=(a*.047+b*.031+c*.015)*(flooded?1.:.33);
    float2 cell=floor(at*.48);
    float seed=stationDropSeed(cell);
    float t=time+seed*24;
    float age=t-4.8*floor(t/4.8);
    float2 origin=(cell+.3+float2(seed,stationDropSeed(cell+16))*.4)/.48;
    return slope+stationRing(at-origin,age,.47)*.023;
}
float2 stationFootRipple(float2 at,float time,float3 stepAt) {
    float age=time-stepAt.z;
    if(age<0||age>=1.68)return 0;
    return stationRing(at-stepAt.xy,age,.9)*.13;
}
float3 stationWaterNormal(float2 slope,float range) {
    slope*=1-smoothstep(6.,25.,range)*.83;
    return normalize(float3(slope.x,1,slope.y));
}
