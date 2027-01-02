fn stationSwim_0( position_0 : vec3<f32>,  index_0 : f32,  time_0 : f32) -> vec3<f32>
{
    var _S1 : vec3<f32> = position_0;
    var back_0 : f32 = saturate(0.46000000834465027f - position_0.z);
    _S1[i32(0)] = _S1[i32(0)] + (0.014000000432133675f + back_0 * back_0 * 0.15800000727176666f) * sin(time_0 * (7.4000000953674316f + fract(index_0 * 0.73199999332427979f) * 3.7000000476837158f) + index_0 * 1.7979999780654907f - back_0 * 4.5999999046325684f);
    return _S1;
}

fn stationRustle_0( p_0 : vec3<f32>,  v_0 : f32,  time_1 : f32) -> vec3<f32>
{
    var _S2 : f32 = p_0.x;
    var _S3 : f32 = p_0.z;
    var gust_0 : f32 = sin(_S2 * 0.18999999761581421f + _S3 * 0.12999999523162842f + time_1 * 0.89999997615814209f);
    var _S4 : f32 = v_0 * (sin(_S2 * 2.0999999046325684f + p_0.y * 1.7000000476837158f + time_1 * 3.0999999046325684f) + sin(_S3 * 2.9000000953674316f - time_1 * 4.3000001907348633f));
    return p_0 + vec3<f32>(gust_0 * 0.079999998211860657f + _S4 * 0.029999999329447746f, _S4 * 0.017999999225139618f, gust_0 * 0.05000000074505806f);
}

fn stationStream_0( p_1 : vec3<f32>,  v_1 : f32,  time_2 : f32) -> vec3<f32>
{
    var phase_0 : f32 = p_1.z * 2.0999999046325684f + time_2 * 1.6599999666213989f + p_1.x * 0.70999997854232788f;
    return p_1 + vec3<f32>((v_1 * v_1)) * vec3<f32>(0.032000001519918442f * sin(phase_0), 0.0f, 0.046000000089406967f * cos(phase_0 * 0.75f));
}

fn stationFlutter_0( p_2 : vec3<f32>,  v_2 : f32,  time_3 : f32) -> vec3<f32>
{
    var _S5 : f32 = p_2.x;
    var _S6 : f32 = p_2.z;
    var wave_0 : f32 = sin(_S5 * 2.4800000190734863f + _S6 * 1.7599999904632568f + time_3 * 2.2999999523162842f);
    return p_2 + vec3<f32>(fract(v_2 * 2.0f)) * vec3<f32>(wave_0 * 0.014000000432133675f + sin(_S6 * 4.6100001335144043f - time_3 * 4.0999999046325684f) * 0.0080000003799796104f, wave_0 * 0.0060000000521540642f, 0.012000000104308128f * cos(_S5 + _S6 + time_3 * 2.0f));
}

fn stationPush_0( p_3 : vec3<f32>,  v_3 : f32,  feet_0 : vec3<f32>) -> vec3<f32>
{
    var away_0 : vec3<f32> = p_3 - feet_0;
    var _S7 : vec2<f32> = away_0.xz;
    var apart_0 : f32 = length(_S7);
    var _S8 : bool;
    if((apart_0 > 0.51999998092651367f))
    {
        _S8 = true;
    }
    else
    {
        _S8 = ((away_0.y) < -0.10000000149011612f);
    }
    if(_S8)
    {
        _S8 = true;
    }
    else
    {
        _S8 = ((away_0.y) > 1.1000000238418579f);
    }
    if(_S8)
    {
        return vec3<f32>(vec3<i32>(i32(0)));
    }
    var proximity_0 : f32 = 1.0f - apart_0 / 0.51999998092651367f;
    var _S9 : f32 = away_0.y;
    var push_0 : f32 = fract(v_3 * 2.0f) * proximity_0 * (2.0f - proximity_0) * (1.0f - smoothstep(0.60000002384185791f, 1.1000000238418579f, _S9));
    var aside_0 : vec2<f32> = _S7 / vec2<f32>(max(apart_0, 0.019999999552965164f)) * vec2<f32>(0.25999999046325684f) * vec2<f32>(push_0);
    return vec3<f32>(aside_0.x, - max(_S9, 0.0f) * 0.55000001192092896f * push_0, aside_0.y);
}

fn stationPlant_0( p_4 : vec3<f32>,  v_4 : f32,  time_4 : f32,  kind_0 : f32,  feet_1 : vec3<f32>,  wake_0 : vec3<f32>) -> vec3<f32>
{
    if(kind_0 == 4.0f)
    {
        return stationRustle_0(p_4, v_4, time_4);
    }
    if(kind_0 == 2.0f)
    {
        return stationStream_0(p_4, v_4, time_4);
    }
    var world_0 : vec3<f32> = stationFlutter_0(p_4, v_4, time_4);
    var world_1 : vec3<f32>;
    if(kind_0 == 0.0f)
    {
        var now_0 : vec3<f32> = stationPush_0(p_4, v_4, feet_1);
        var before_0 : vec3<f32> = stationPush_0(p_4, v_4, wake_0) * vec3<f32>(0.69999998807907104f);
        if(((dot(now_0, now_0)) > (dot(before_0, before_0))))
        {
            world_1 = now_0;
        }
        else
        {
            world_1 = before_0;
        }
        world_1 = world_0 + world_1;
    }
    else
    {
        world_1 = world_0;
    }
    return world_1;
}

fn stationPlantCell_0( center_0 : vec3<f32>,  side_0 : f32,  vertex_0 : u32,  right_0 : vec3<f32>,  up_0 : vec3<f32>) -> vec3<f32>
{
    var _S10 : bool;
    if(vertex_0 == u32(1))
    {
        _S10 = true;
    }
    else
    {
        _S10 = (vertex_0 >= u32(4));
    }
    var _S11 : f32;
    if(_S10)
    {
        _S11 = 1.0f;
    }
    else
    {
        _S11 = 0.0f;
    }
    if(vertex_0 == u32(2))
    {
        _S10 = true;
    }
    else
    {
        _S10 = vertex_0 == u32(3);
    }
    if(_S10)
    {
        _S10 = true;
    }
    else
    {
        _S10 = vertex_0 == u32(5);
    }
    var _S12 : f32;
    if(_S10)
    {
        _S12 = 1.0f;
    }
    else
    {
        _S12 = 0.0f;
    }
    var corner_0 : vec2<f32> = vec2<f32>(_S11, _S12) - vec2<f32>(0.5f);
    return center_0 + (right_0 * vec3<f32>(corner_0.x) + up_0 * vec3<f32>(corner_0.y)) * vec3<f32>(side_0);
}
