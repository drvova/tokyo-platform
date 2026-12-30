vec3 stationBright_0(vec2 uv_1, bool first_0)
{

    vec3 c_0 = bloomRead_0(uv_1);

    vec3 _S1;
    if(first_0)
    {

        _S1 = clamp(c_0 - 0.68999999761581421, vec3(0.0), vec3(8.3100004196166992));

    }
    else
    {

        _S1 = max(c_0, vec3(0.0));

    }

    return _S1;
}

vec3 stationBloom_0(vec2 uv_2, vec2 size_0, bool first_1)
{

    vec3 _S2 = stationBright_0(uv_2, first_1) * 4.0;

    int i_0 = 0;

    vec3 total_0 = _S2;
    for(;;)
    {

        if(i_0 < 4)
        {
        }
        else
        {

            break;
        }

        vec2 corner_0 = (vec2(float(i_0 & 1), float(i_0 >> 1)) * 2.0 - 1.0) / size_0;
        vec3 total_1 = total_0 + (stationBright_0(uv_2 + corner_0 * 0.94999998807907104, first_1) * 2.0 + stationBright_0(uv_2 + corner_0 * 2.1600000858306885, first_1));

        i_0 = i_0 + 1;

        total_0 = total_1;

    }



    return total_0 / 16.0;
}
