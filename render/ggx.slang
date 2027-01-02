float stationFilterLevel(float x,float a2,float size,float samples) {
    float bias=log2(size)+.5*log2(6/(samples*a2))+.5;
    return max(log2(a2/(1-x+a2*x))+bias,0.);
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
