// Concourse and stair geometry follows model/concourse.odin and stairs/stairs.odin.
float stationRoom(float3 p) {
    return abs(p.x)>1.1&&p.z>-21.12?sign(p.x):0.;
}
float stationPassage(float3 start,float3 p) {
    float a=stationRoom(start),b=stationRoom(p);
    if(a==b)return 1.;
    bool nextDoor=a*b==0&&abs(p.x)>1.1&&(b!=0||a*p.x>0);
    return nextDoor?.7*(1-smoothstep(0.,1.6,abs(p.z+21.12))):0.;
}
float3 stationLampColor(float3 color,bool summer,float day) {
    return summer?color*float3(.75,1.25,1.55)*day:color;
}
float3 stationLamp(float3 p,float3 n,float wrap,float4 start,float4 end,float3 color,bool summer) {
    float3 line=end.xyz-start.xyz;
    float3 offset=start.xyz+line*saturate(dot(p-start.xyz,line)/max(dot(line,line),.00001))-p;
    float facing=saturate(lerp(dot(normalize(offset),n),1.,wrap));
    return stationLampColor(color,summer,end.w)*facing*stationFalloff(start.w,offset)*stationPassage(start.xyz,p);
}
// A tube reflects from the point closest to the mirrored view (Karis).
float3 stationLampShine(float3 p,float3 n,float3 v,float3 f0,float rough,float4 start,float4 end,float3 color,bool summer) {
    float3 mirrored=reflect(-v,n);
    float3 a=start.xyz-p,line=end.xyz-start.xyz;
    float ahead=dot(mirrored,line);
    float t=(dot(mirrored,a)*ahead-dot(a,line))/max(dot(line,line)-ahead*ahead,.0001);
    float3 offset=a+line*saturate(t);
    float3 toward=normalize(offset);
    float nl=dot(n,toward);
    if(nl<=0)return 0;
    float alpha=rough*rough;
    float spread=alpha/saturate(alpha+length(line)/(3*max(length(offset),.0001)));
    float3 h=normalize(toward+v);
    float3 fresnel=f0+(1-f0)*pow(1-saturate(dot(v,h)),5.);
    float lobe=stationLobe(rough,nl,max(dot(n,v),.001),saturate(dot(n,h)));
    return stationLampColor(color,summer,end.w)*fresnel*(3.14159265359*nl*lobe*spread*stationFalloff(start.w,offset)*stationPassage(start.xyz,p));
}
// Sky irradiance outside the probe volume and the blend weight at its boundary.
float4 stationAmbient(float3 p,float3 n,bool summer) {
    float outside=smoothstep(6.4,8.,abs(p.x))+smoothstep(51.,56.,abs(p.z))
        +smoothstep(3.9,5.,p.y)+smoothstep(.3,1.8,-p.y);
    float up=n.y*.5+.5;
    float3 sky=lerp(float3(.125,.098,.082),float3(.48,.57,.73),up);
    float3 bounced=lerp(float3(.2,.19,.17),float3(.17,.17,.16),up);
    if(summer){
        float foot=stationRoom(p)!=0?3+p.z+21.12:max(-19.5-p.z,0.);
        float day=min(foot,abs(p.z+35.8));
        bounced=float3(.05,.068,.066)+float3(.11,.15,.14)*exp(-day*.3);
    }
    return float4(lerp(sky,bounced,stationInside(p)),saturate(outside));
}
float3 stationProbeCell(float3 p,float3 n) {
    float3 count=float3(32,12,224);
    float3 cell=clamp((p+n*.185-float3(-7.75,-.75,-55.75))/.5,0.,count-1);
    return (cell+.5)/count;
}
float3 stationProbeFace(float3 n) {
    return float3(1,3,5)-step(float3(0),n);
}
float3 stationProbe(float4 sky,float3 n,float3 x,float3 y,float3 z) {
    float3 w=n*n;
    return lerp(x*w.x+y*w.y+z*w.z,sky.xyz,sky.w);
}
float2 stationTrainRange(float3 p,float3 sun,float nose) {
    float3 a=(float3(-7.42,-.37,nose-240)-p)/sun;
    float3 b=(float3(-4.56,2.72,nose)-p)/sun;
    float3 enter=min(a,b),leave=max(a,b);
    return float2(max(enter.x,max(enter.y,enter.z)),min(leave.x,min(leave.y,leave.z)));
}
float stationTrainShadow(float3 p,float3 sun,float nose) {
    float2 interval=stationTrainRange(p,sun,nose);
    float covered=interval.y-max(0.,interval.x);
    return 1-smoothstep(0.,.138,covered);
}
float stationLocalShine(float3 p,float rough) {
    return abs(p.x)>7.6||abs(p.z)>55.5||p.y>4.4||p.y<-.9||rough<=.12?0.:1.;
}

float stationDepthWeight(float stored,float away,float2 share,float nearest,float softness,float sharpness) {
    float gap=abs(stored-away)/max(away,nearest);
    return share.x*share.y/(softness+gap*gap*sharpness);
}
float3 stationFilmLight(float3 glow,float3 air,float3 glare,bool summer,float night,float disk,float flash,float3 ray,float3 sun) {
    float3 center=normalize(sun+float3(.041,.061,.03)*disk);
    float hole=night*(1-smoothstep(.099,.143,length(ray-center)/max(.001,disk)));
    float3 shafts=lerp(float3(summer?.82:1.),float3(.42,.17,.074)*disk,night);
    float3 scattered=glow*((summer?.063:.105)+night*.046)+air*shafts;
    float3 sunLight=glare*(summer?float3(.71,1.26,2.1):float3(1))*(1-night);
    return (1-hole*.94)*scattered+sunLight+float3(.19,.154,.102)*flash;
}
float3 stationEncode(float3 light) {
    return lerp(light*12.92,pow(max(light,0.),.41666)*1.055-.055,step(.0031308,light));
}

// Lens coordinates, the shock-wave flash and the extra radial fringe.
float4 stationLens(float2 lens,float2 sunPlace,float aspect,float seconds,float disk) {
    float2 place=lens*(.935+dot(lens,lens)*.032)*.5+.5;
    if(seconds<=0)return float4(place,0,0);
    float since=seconds-REVEAL;
    float age=since>6?seconds-COLLAPSE:since;
    float2 radial=place-sunPlace;
    float radius=length(radial*float2(aspect,1));
    float flash=smoothstep(-.16,.012,age)*exp(max(0.,age)*-6.8);
    float shell=exp(-abs((radius-age*2.76)*11))*smoothstep(-.04,.06,age)*(1-smoothstep(.27,.82,age));
    place+=radial*shell*.024+lens*flash*.011-lens*disk*.008;
    return float4(place,flash,shell);
}
