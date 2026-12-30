float2 stationSpiral(int tap,float turn) {
    float angle=float(tap)*2.399963229728653+turn;
    return float2(cos(angle),sin(angle))*sqrt((float(tap)+.5)/8.);
}

float stationShadow(float3 clip,float3 lean,float3 axisX,float3 axisY,float3 axisZ,
                    float2 size,float2 pixel,float flip) {
    float2 uv=clip.xy*float2(.5,.5*flip)+.5;
    if(any(uv<0)||any(uv>1)||clip.z>1)return 1;
    float bias=.000013;
    if(dot(lean,lean)==0)return compareShadow(uv,clip.z+bias);
    float3 scale=float3(length(axisX),length(axisY),length(axisZ));
    float3 n=normalize(lean);
    float3 local=float3(dot(n,axisX),dot(n,axisY),dot(n,axisZ))/scale;
    float2 slope=-local.xy/max(local.z,.1)*scale.z;
    float2 texels=scale.xy*float2(.5,.5*flip);
    float turn=6.28318530718*frac(52.9829189*frac(dot(pixel,float2(.06711056,.00583715))));
    float distanceSum=0;
    int count=0;
    for(int i=0;i<8;i++){
        float2 delta=stationSpiral(i,turn)*.12;
        int2 p=int2(saturate(uv+delta*texels)*(size-1));
        float gap=readBlocker(p)-clip.z-dot(slope,delta)-bias;
        if(gap>0){count++;distanceSum+=gap/scale.z;}
    }
    if(count==0)return 1;
    if(count==8)return 0;
    float radius=clamp(distanceSum/count*.00465,.014,.12);
    float lit=0;
    for(int j=0;j<8;j++){
        float2 delta=stationSpiral(j,turn)*radius;
        lit+=compareShadow(uv+delta*texels,clip.z+dot(slope,delta)+bias);
    }
    return lit/8;
}
