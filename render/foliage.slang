float3 stationFlutter(float3 p,float v,float time) {
    float wave=sin(p.x*2.48+p.z*1.76+time*2.3);
    float ripple=sin(p.z*4.61-time*4.1);
    return p+frac(v*2)*float3(wave*.014+ripple*.008,wave*.006,.012*cos(p.x+p.z+time*2));
}
float3 stationPush(float3 p,float v,float3 feet) {
    float3 away=p-feet;
    float apart=length(away.xz);
    if(apart>.52||away.y<-.1||away.y>1.1)return 0;
    float proximity=1-apart/.52;
    float push=frac(v*2)*proximity*(2-proximity)*(1-smoothstep(.6,1.1,away.y));
    float2 aside=away.xz/max(apart,.02)*.26*push;
    return float3(aside.x,-max(away.y,0.)*.55*push,aside.y);
}
float3 stationStream(float3 p,float v,float time) {
    float phase=p.z*2.1+time*1.66+p.x*.71;
    return p+v*v*float3(.032*sin(phase),0,.046*cos(phase*.75));
}
float3 stationRustle(float3 p,float v,float time) {
    float gust=sin(p.x*.19+p.z*.13+time*.9);
    float shake=sin(p.x*2.1+p.y*1.7+time*3.1)+sin(p.z*2.9-time*4.3);
    return p+float3(gust*.08+v*shake*.03,v*shake*.018,gust*.05);
}
float3 stationPlant(float3 p,float v,float time,float kind,float3 feet,float3 wake) {
    if(kind==4)return stationRustle(p,v,time);
    if(kind==2)return stationStream(p,v,time);
    float3 world=stationFlutter(p,v,time);
    if(kind==0){
        float3 now=stationPush(p,v,feet);
        float3 before=stationPush(p,v,wake)*.7;
        world+=dot(now,now)>dot(before,before)?now:before;
    }
    return world;
}
// The snout is at z = .5. The beat travels toward the tail.
float3 stationSwim(float3 position,float index,float time) {
    float back=saturate(.46-position.z);
    float beat=time*(7.4+frac(index*.732)*3.7)+index*1.798;
    position.x+=(.014+back*back*.158)*sin(beat-back*4.6);
    return position;
}
// Six vertices form a camera-facing square for one distant foliage cell.
float3 stationPlantCell(float3 center,float side,uint vertex,float3 right,float3 up) {
    float2 corner=float2(vertex==1||vertex>=4?1.:0.,vertex==2||vertex==3||vertex==5?1.:0.)-.5;
    return center+(right*corner.x+up*corner.y)*side;
}
cbuffer Wind { float4 feetTime; float4 wakeKind; float4 rows[4]; };
[shader("vertex")]
float4 foliageVertex(float3 position:POSITION,float2 uv:TEXCOORD0,uint index:SV_InstanceID,uint vertex:SV_VertexID):SV_Position {
    float3 world=wakeKind.w==5?stationSwim(position,float(index),feetTime.w):
        stationPlant(position,uv.y,feetTime.w,wakeKind.w,feetTime.xyz,wakeKind.xyz);
    if(wakeKind.w==6)world=stationPlantCell(position,uv.x,vertex%6,normalize(rows[0].xyz),normalize(rows[1].xyz));
    float4 p=float4(world,1);
    return float4(dot(rows[0],p),dot(rows[1],p),dot(rows[2],p),dot(rows[3],p));
}
