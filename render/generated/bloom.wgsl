fn stationBright_0( uv_1 : vec2<f32>,  first_0 : bool) -> vec3<f32>
{
    var c_0 : vec3<f32> = bloomRead_0(uv_1);
    var _S1 : vec3<f32>;
    if(first_0)
    {
        _S1 = clamp(c_0 - vec3<f32>(0.68999999761581421f), vec3<f32>(0.0f), vec3<f32>(8.3100004196166992f));
    }
    else
    {
        _S1 = max(c_0, vec3<f32>(0.0f));
    }
    return _S1;
}

fn stationBloom_0( uv_2 : vec2<f32>,  size_0 : vec2<f32>,  first_1 : bool) -> vec3<f32>
{
    var _S2 : vec3<f32> = stationBright_0(uv_2, first_1) * vec3<f32>(4.0f);
    var i_0 : i32 = i32(0);
    var total_0 : vec3<f32> = _S2;
    loop
    {
        if((i_0 < i32(4)))
        {
        }
        else
        {
            break;
        }
        var corner_0 : vec2<f32> = (vec2<f32>(f32((i_0 & (i32(1)))), f32((i_0 >> (u32(1))))) * vec2<f32>(2.0f) - vec2<f32>(1.0f)) / size_0;
        var total_1 : vec3<f32> = total_0 + (stationBright_0(uv_2 + corner_0 * vec2<f32>(0.94999998807907104f), first_1) * vec3<f32>(2.0f) + stationBright_0(uv_2 + corner_0 * vec2<f32>(2.1600000858306885f), first_1));
        i_0 = i_0 + i32(1);
        total_0 = total_1;
    }
    return total_0 / vec3<f32>(16.0f);
}
