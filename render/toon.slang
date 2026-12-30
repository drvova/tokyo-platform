float stationSoften(float3 p,float3 eyes,float3 neck,float aroundEyes,float atThroat) {
    float face=1-smoothstep(.055,.145,distance(p,eyes));
    float throat=1-smoothstep(.052,.089,distance(p,neck));
    return max(face*aroundEyes,throat*atThroat);
}
float2 stationScroll(float2 uv,float2 scroll,float turn,float share) {
    float a=turn*share;
    float2 p=uv-.5;
    return float2(p.x*cos(a)+p.y*sin(a),p.y*cos(a)-p.x*sin(a))+.5+scroll*share;
}
float2 stationBall(float3 view,float3 normal) {
    float3 across=normalize(float3(view.z,0,-view.x));
    return float2(dot(across,normal),-dot(cross(view,across),normal))*.495+.5;
}
float3 stationToon(float3 base,float3 shade,float3 n,float3 toEye,float3 sun,float3 keyLight,
                   float fillLight,float inside,float3 lamps,float edge,float toony,float3 sphere,
                   float3 rim,float lift,float power,float rimLit,float3 rimMap,float3 glow) {
    float feather=max(.00001,1-toony);
    float lit=saturate((dot(n,sun)+edge+feather)/(2*feather));
    float3 key=keyLight/3.14159265359;
    float3 daylight=lerp(float3(.7913,.5972,.46208),float3(.70838,.81485,1),n.y*.5+.5);
    float3 fill=daylight*fillLight/3.14159265359*(1-.6*inside)+lamps*.6;
    float3 shine=(pow(saturate(1-dot(n,toEye)+lift),power)*rim+sphere)*rimMap;
    return key*lerp(shade,base,lit)+fill*base+shine*lerp(float3(1),key,rimLit)+glow;
}
