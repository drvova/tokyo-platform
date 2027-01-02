float foliageSaturate_0(float x_0)
{

    return clamp(x_0, 0.0, 1.0);
}

vec3 stationSwim_0(vec3 position_0, float index_0, float time_0)
{

    vec3 _S1 = position_0;
    float back_0 = foliageSaturate_0(0.46000000834465027 - position_0.z);

    _S1[0] = _S1[0] + (0.014000000432133675 + back_0 * back_0 * 0.15800000727176666) * sin(time_0 * (7.4000000953674316 + fract(index_0 * 0.73199999332427979) * 3.7000000476837158) + index_0 * 1.7979999780654907 - back_0 * 4.5999999046325684);
    return _S1;
}

vec3 stationRustle_0(vec3 p_0, float v_0, float time_1)
{

    float _S2 = p_0.x;

    float _S3 = p_0.z;

    float gust_0 = sin(_S2 * 0.18999999761581421 + _S3 * 0.12999999523162842 + time_1 * 0.89999997615814209);

    float _S4 = v_0 * (sin(_S2 * 2.0999999046325684 + p_0.y * 1.7000000476837158 + time_1 * 3.0999999046325684) + sin(_S3 * 2.9000000953674316 - time_1 * 4.3000001907348633));

    return p_0 + vec3(gust_0 * 0.079999998211860657 + _S4 * 0.029999999329447746, _S4 * 0.017999999225139618, gust_0 * 0.05000000074505806);
}

vec3 stationStream_0(vec3 p_1, float v_1, float time_2)
{

    float phase_0 = p_1.z * 2.0999999046325684 + time_2 * 1.6599999666213989 + p_1.x * 0.70999997854232788;
    return p_1 + v_1 * v_1 * vec3(0.032000001519918442 * sin(phase_0), 0.0, 0.046000000089406967 * cos(phase_0 * 0.75));
}

vec3 stationFlutter_0(vec3 p_2, float v_2, float time_3)
{

    float _S5 = p_2.x;

    float _S6 = p_2.z;

    float wave_0 = sin(_S5 * 2.4800000190734863 + _S6 * 1.7599999904632568 + time_3 * 2.2999999523162842);

    return p_2 + fract(v_2 * 2.0) * vec3(wave_0 * 0.014000000432133675 + sin(_S6 * 4.6100001335144043 - time_3 * 4.0999999046325684) * 0.0080000003799796104, wave_0 * 0.0060000000521540642, 0.012000000104308128 * cos(_S5 + _S6 + time_3 * 2.0));
}

vec3 stationPush_0(vec3 p_3, float v_3, vec3 feet_0)
{

    vec3 away_0 = p_3 - feet_0;
    vec2 _S7 = away_0.xz;

    float apart_0 = length(_S7);

    bool _S8;
    if(apart_0 > 0.51999998092651367)
    {

        _S8 = true;

    }
    else
    {

        _S8 = (away_0.y) < -0.10000000149011612;

    }

    if(_S8)
    {

        _S8 = true;

    }
    else
    {

        _S8 = (away_0.y) > 1.1000000238418579;

    }

    if(_S8)
    {

        return vec3(ivec3(0));
    }

    float proximity_0 = 1.0 - apart_0 / 0.51999998092651367;
    float _S9 = away_0.y;

    float push_0 = fract(v_3 * 2.0) * proximity_0 * (2.0 - proximity_0) * (1.0 - smoothstep(0.60000002384185791, 1.1000000238418579, _S9));
    vec2 aside_0 = _S7 / max(apart_0, 0.019999999552965164) * 0.25999999046325684 * push_0;
    return vec3(aside_0.x, - max(_S9, 0.0) * 0.55000001192092896 * push_0, aside_0.y);
}

vec3 stationPlant_0(vec3 p_4, float v_4, float time_4, float kind_0, vec3 feet_1, vec3 wake_0)
{

    if(kind_0 == 4.0)
    {

        return stationRustle_0(p_4, v_4, time_4);
    }

    if(kind_0 == 2.0)
    {

        return stationStream_0(p_4, v_4, time_4);
    }

    vec3 world_0 = stationFlutter_0(p_4, v_4, time_4);

    vec3 world_1;
    if(kind_0 == 0.0)
    {

        vec3 now_0 = stationPush_0(p_4, v_4, feet_1);
        vec3 before_0 = stationPush_0(p_4, v_4, wake_0) * 0.69999998807907104;
        if((dot(now_0, now_0)) > (dot(before_0, before_0)))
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

vec3 stationPlantCell_0(vec3 center_0, float side_0, uint vertex_0, vec3 right_0, vec3 up_0)
{

    bool _S10;
    if(vertex_0 == 1U)
    {

        _S10 = true;

    }
    else
    {

        _S10 = vertex_0 >= 4U;

    }

    float _S11;

    if(_S10)
    {

        _S11 = 1.0;

    }
    else
    {

        _S11 = 0.0;

    }

    if(vertex_0 == 2U)
    {

        _S10 = true;

    }
    else
    {

        _S10 = vertex_0 == 3U;

    }

    if(_S10)
    {

        _S10 = true;

    }
    else
    {

        _S10 = vertex_0 == 5U;

    }

    float _S12;

    if(_S10)
    {

        _S12 = 1.0;

    }
    else
    {

        _S12 = 0.0;

    }

    vec2 corner_0 = vec2(_S11, _S12) - 0.5;
    return center_0 + (right_0 * corner_0.x + up_0 * corner_0.y) * side_0;
}
