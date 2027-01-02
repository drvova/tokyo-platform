float stationScramble(float2 cell) {
    uint2 h=uint2(int2(cell))*uint2(0x9e3779b1u,0x85ebca77u);
    h.x=(h.x^h.y^(h.x>>15))*0xc2b2ae3du;
    return float((h.x^(h.x>>13))>>8)/16777215.;
}

// All material passes derive their choices from the same station and cell.
float4 stationSeeded(float2 cell) {
    return frac(stationScramble(cell+2026.)*float4(.9999,57.31,911.7,7919.3));
}
