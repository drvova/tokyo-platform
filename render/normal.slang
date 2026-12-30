float3 stationTilt(float3 n,float3 dx,float3 dy,float2 du,float2 dv,float3 slope) {
    float3 across=cross(n,dx),down=cross(dy,n);
    float3 tangent=down*du.x+across*dv.x;
    float3 bitangent=down*du.y+across*dv.y;
    float longest=max(dot(tangent,tangent),dot(bitangent,bitangent));
    float scale=longest>0?rsqrt(longest):0;
    return normalize((tangent*slope.x+bitangent*slope.y)*scale+n*slope.z);
}
