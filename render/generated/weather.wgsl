fn stationBlendedPatch_0( layer_1 : i32,  at_3 : vec2<f32>,  dx_1 : vec2<f32>,  dy_1 : vec2<f32>,  span_0 : vec2<f32>,  shifts_0 : vec4<f32>,  share_0 : f32) -> vec4<f32>
{
    var _S10 : vec4<f32> = vec4<f32>(vec4<i32>(i32(0)));
    var value_0 : vec4<f32>;
    if((share_0 < 1.0f))
    {
        value_0 = vec4<f32>((1.0f - share_0)) * weatherRead_0(layer_1, at_3 * span_0 + shifts_0.xy, dx_1 * span_0, dy_1 * span_0);
    }
    else
    {
        value_0 = _S10;
    }
    if((share_0 > 0.0f))
    {
        value_0 = value_0 + vec4<f32>(share_0) * weatherRead_0(layer_1, at_3 * span_0 + shifts_0.zw, dx_1 * span_0, dy_1 * span_0);
    }
    return value_0;
}

fn stationWeathered_0( p_2 : vec3<f32>,  geometric_0 : vec3<f32>,  color_3 : vec3<f32>,  metal_3 : f32,  wear_2 : f32,  paving_0 : bool,  at_4 : vec2<f32>,  dx_2 : vec2<f32>,  dy_2 : vec2<f32>,  finish_0 : ptr<function, vec2<f32>>) -> vec4<f32>
{
    var _S19 : vec2<f32> = vec2<f32>(0.14300000667572021f);
    var stain_3 : f32 = weatherRead_0(i32(3), at_4 * _S19, dx_2 * _S19, dy_2 * _S19).x;
    var _S20 : vec2<f32> = vec2<f32>(0.85100001096725464f);
    var detail_8 : vec3<f32> = weatherRead_0(i32(3), at_4 * _S20, dx_2 * _S20, dy_2 * _S20).xyz;
    const streak_0 : vec2<f32> = vec2<f32>(2.6400001049041748f, 0.14900000393390656f);
    var runs_2 : f32 = weatherRead_0(i32(3), at_4 * streak_0, dx_2 * streak_0, dy_2 * streak_0).x;
    var _S21 : vec2<f32> = vec2<f32>(0.15099999308586121f);
    var seam_3 : f32 = weatherRead_0(i32(3), at_4 * _S21, dx_2 * _S21, dy_2 * _S21).y;
    var _S22 : vec2<f32> = vec2<f32>(0.69999998807907104f);
    var grain_6 : f32 = weatherRead_0(i32(4), at_4 * _S22, dx_2 * _S22, dy_2 * _S22).x;
    var decay_1 : vec4<f32> = stationDecay_0(detail_8, stain_3, runs_2, grain_6, metal_3, p_2.y, abs(geometric_0.y), wear_2);
    var _S23 : f32 = detail_8.x;
    var _S24 : f32 = decay_1.y;
    var height_1 : f32 = stationFlakes_0(grain_6, _S23, _S24, seam_3);
    var index_1 : f32 = stationPatchIndex_0(at_4);
    var shifts_1 : vec4<f32> = stationPatches_0(index_1);
    var share_1 : f32 = smoothstep(0.41999998688697815f, 0.57999998331069946f, fract(index_1));
    var _S25 : vec3<f32> = vec3<f32>(vec3<i32>(i32(0)));
    var margin_1 : f32;
    var _S26 : bool;
    var green_2 : vec3<f32>;
    if(paving_0)
    {
        if((all((((abs(at_4)) <= vec2<f32>(4.25f, 54.0f))))))
        {
            var _S27 : vec2<f32> = vec2<f32>(vec2<i32>(i32(0)));
            margin_1 = (weatherRead_0(i32(5), at_4 / vec2<f32>(8.5f, 108.0f) + vec2<f32>(0.5f), _S27, _S27).x - 0.5f) * 1.2439999580383301f;
        }
        else
        {
            margin_1 = -0.62000000476837158f;
        }
        var earth_1 : vec4<f32> = stationBlendedPatch_0(i32(0), at_4, dx_2, dy_2, vec2<f32>(0.76999998092651367f), shifts_1, share_1);
        var cover_2 : vec4<f32> = stationGrowth_0(at_4.x, margin_1, stain_3, _S23, grain_6, earth_1.w);
        if(((cover_2.x) > 0.0f))
        {
            _S26 = ((cover_2.z) < 1.0f);
        }
        else
        {
            _S26 = false;
        }
        if(_S26)
        {
            green_2 = stationMoss_0(stationBlendedPatch_0(i32(1), at_4, dx_2, dy_2, vec2<f32>(0.38999998569488525f), shifts_1, share_1).xyz, _S23, grain_6);
        }
        else
        {
            green_2 = _S25;
        }
        (*finish_0) = stationSoilFinish_0(metal_3, _S24, cover_2.w);
        return stationSoil_0(color_3, earth_1, green_2, cover_2, _S23, seam_3, height_1);
    }
    var flaked_4 : f32 = _S24 * 0.93999999761581421f;
    var height_2 : f32;
    if(wear_2 == 3.0f)
    {
        var fallen_0 : f32 = 1.0f - smoothstep(0.60000002384185791f, 0.72000002861022949f, stationBlendedPatch_0(i32(1), at_4, dx_2, dy_2, vec2<f32>(0.40000000596046448f), shifts_1, share_1).w + (0.5f - stain_3) * 0.5f);
        var height_3 : f32 = height_1 - fallen_0 * 0.019999999552965164f;
        margin_1 = max(flaked_4, fallen_0 * 0.85000002384185791f);
        height_2 = height_3;
    }
    else
    {
        margin_1 = flaked_4;
        height_2 = height_1;
    }
    var bed_0 : f32 = stationTrackBed_0(p_2);
    if((margin_1 > 0.0f))
    {
        _S26 = ((decay_1.z) < 1.0f);
    }
    else
    {
        _S26 = false;
    }
    if(_S26)
    {
        _S26 = true;
    }
    else
    {
        _S26 = (bed_0 > 0.0f);
    }
    var oxide_2 : vec3<f32>;
    if(_S26)
    {
        oxide_2 = stationBlendedPatch_0(i32(2), at_4, dx_2, dy_2, vec2<f32>(0.44499999284744263f, 0.41999998688697815f), shifts_1, share_1).xyz;
    }
    else
    {
        oxide_2 = _S25;
    }
    if(((decay_1.z) > 0.0f))
    {
        _S26 = true;
    }
    else
    {
        _S26 = (bed_0 > 0.0f);
    }
    if(_S26)
    {
        green_2 = stationMoss_0(stationBlendedPatch_0(i32(1), at_4, dx_2, dy_2, vec2<f32>(0.38999998569488525f), shifts_1, share_1).xyz, _S23, grain_6);
    }
    else
    {
        green_2 = _S25;
    }
    var worn_0 : vec3<f32> = stationRuin_0(color_3, decay_1, _S23, grain_6, seam_3, margin_1, oxide_2, green_2, wear_2);
    var worn_1 : vec3<f32>;
    if((bed_0 > 0.0f))
    {
        worn_1 = mix(worn_0, stationDrowned_0(p_2, color_3, detail_8, stain_3, grain_6, runs_2, oxide_2, green_2), vec3<f32>(bed_0));
    }
    else
    {
        worn_1 = worn_0;
    }
    (*finish_0) = stationWeather_0(metal_3, _S23, _S24);
    return vec4<f32>(worn_1, height_2);
}
