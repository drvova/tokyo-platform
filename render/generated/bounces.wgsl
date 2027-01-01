fn stationRecall_0( code_0 : f32) -> vec2<f32>
{
    var bin_0 : f32 = floor(code_0 / 8.0f);
    return vec2<f32>((exp2((bin_0 + 0.5f) / 24.0f) - 1.0f) / 8.0f, code_0 - bin_0 * 8.0f);
}

fn stationBounceAge_0( known_0 : vec2<f32>,  depth_0 : f32) -> f32
{
    var _S1 : f32;
    if(((abs(known_0.x - depth_0)) < (0.039999999105930328f + depth_0 * 0.059999998658895493f)))
    {
        _S1 = min(known_0.y + 1.0f, 7.0f);
    }
    else
    {
        _S1 = 0.0f;
    }
    return _S1;
}

fn stationVolume_0( at_0 : vec3<f32>,  level_0 : f32) -> vec3<f32>
{
    var edge_0 : f32 = exp2(ceil(level_0)) / 128.0f;
    return vec3<f32>(clamp(at_0.x, edge_0, 1.0f - edge_0) * 0.5f, at_0.yz);
}

fn stationFollow_0( p_2 : vec3<f32>,  toward_0 : vec3<f32>,  start_0 : vec3<f32>,  dir_0 : vec3<f32>,  face_0 : vec3<f32>,  offset_0 : f32,  scale_0 : vec2<f32>,  trainRange_0 : vec2<f32>,  boost_0 : f32) -> vec3<f32>
{
    var _S4 : bool;
    var i_0 : i32 = i32(0);
    loop
    {
        if((i_0 < i32(9)))
        {
        }
        else
        {
            break;
        }
        var share_0 : f32 = (f32(i_0) + offset_0) / 9.0f;
        var q_0 : vec3<f32> = p_2 + toward_0 * vec3<f32>((0.89999997615814209f * share_0 * share_0 + 0.012000000104308128f));
        var _S5 : f32 = q_0.z;
        if((_S5 > -0.059999998658895493f))
        {
            break;
        }
        var _S6 : vec2<f32> = vec2<f32>(0.5f);
        var _S7 : f32 = - _S5;
        var uv_4 : vec2<f32> = _S6 + _S6 * q_0.xy * scale_0 / vec2<f32>(_S7);
        if((any((((abs(uv_4 - _S6)) >= _S6)))))
        {
            break;
        }
        var behind_0 : f32 = _S7 - bounceDepth_0(uv_4);
        if((behind_0 > 0.0060000000521540642f))
        {
            _S4 = (behind_0 < (0.05000000074505806f + 0.30000001192092896f * share_0));
        }
        else
        {
            _S4 = false;
        }
        if(_S4)
        {
            return min(vec3<f32>(vec3<i32>(i32(3))), bounceRead_0(uv_4));
        }
        i_0 = i_0 + i32(1);
    }
    var _S8 : vec4<f32> = vec4<f32>(vec4<i32>(i32(0)));
    var _S9 : vec3<f32> = vec3<f32>(vec3<i32>(i32(0)));
    var _S10 : f32 = 0.25f * (0.69999998807907104f + offset_0 * 0.60000002384185791f);
    i_0 = i32(0);
    var t_0 : f32 = _S10;
    var met_0 : vec4<f32> = _S8;
    var glow_0 : vec3<f32> = _S9;
    var middle_0 : f32 = 0.0f;
    loop
    {
        if((i_0 < i32(9)))
        {
        }
        else
        {
            break;
        }
        var _S11 : f32 = max(0.25f, t_0 * 0.41999998688697815f);
        var at_1 : vec3<f32> = (start_0 + dir_0 * vec3<f32>(t_0) - vec3<f32>(-8.0f, -1.0f, -56.0f)) / vec3<f32>(16.0f, 6.0f, 112.0f);
        var _S12 : vec3<f32> = vec3<f32>(0.5f);
        if((all((((abs(at_1 - _S12)) < _S12)))))
        {
            var _S13 : f32 = min(3.0f, log2(_S11 * 4.0f));
            var uv_5 : vec3<f32> = stationVolume_0(at_1, _S13);
            var _S14 : f32 = 1.0f - met_0.w;
            var hit_0 : vec4<f32> = cubeRead_0(uv_5, _S13) * vec4<f32>(_S14);
            var glow_1 : vec3<f32> = glow_0 + cubeRead_0(uv_5 + vec3<f32>(0.5f, 0.0f, 0.0f), _S13).xyz * vec3<f32>(_S14) * vec3<f32>(8.0f);
            var middle_1 : f32 = middle_0 + hit_0.w * t_0;
            var met_1 : vec4<f32> = met_0 + hit_0;
            if(((met_1.w) > 0.95999997854232788f))
            {
                glow_0 = glow_1;
                met_0 = met_1;
                middle_0 = middle_1;
                break;
            }
            met_0 = met_1;
            glow_0 = glow_1;
            middle_0 = middle_1;
        }
        var t_1 : f32 = t_0 + _S11;
        i_0 = i_0 + i32(1);
        t_0 = t_1;
    }
    var _S15 : f32 = met_0.w;
    var light_0 : vec3<f32>;
    if((_S15 > 0.019999999552965164f))
    {
        light_0 = glow_0 + met_0.xyz * bounceLight_0(start_0 + dir_0 * vec3<f32>(max(middle_0 / _S15 - 0.25f, 0.0f)), face_0);
    }
    else
    {
        light_0 = glow_0;
    }
    var _S16 : f32 = trainRange_0.x;
    if((_S16 > 0.05000000074505806f))
    {
        _S4 = ((trainRange_0.y) > _S16);
    }
    else
    {
        _S4 = false;
    }
    if(_S4)
    {
        _S4 = (_S16 < t_0);
    }
    else
    {
        _S4 = false;
    }
    if(_S4)
    {
        light_0 = light_0 + vec3<f32>((0.41999998688697815f * (1.0f - _S15))) * bounceLight_0(start_0 + dir_0 * vec3<f32>((_S16 - 0.05000000074505806f)), face_0);
    }
    else
    {
        light_0 = light_0 + vec3<f32>((1.0f - _S15)) * bounceSky_0(start_0 + dir_0 * vec3<f32>(t_0), dir_0);
    }
    return light_0 * vec3<f32>(boost_0);
}

fn stationRemember_0( away_0 : f32,  age_0 : f32) -> f32
{
    return floor(log2(1.0f + min(away_0, 90.0f) * 8.0f) * 24.0f) * 8.0f + age_0;
}
