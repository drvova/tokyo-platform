vec3 stationMarch_0(vec2 uv_1, vec2 dx_1, vec2 dy_1, vec2 view_0, vec2 rise_0, float nearView_1, int steps_0, int lightSteps_0, vec3 selector_2, vec4 shifts_2)
{

    float hit_0;

    float above_0 = 1.0 - reliefRead_0(uv_1, dx_1, dy_1, selector_2, shifts_2);

    int i_0 = 1;


    for(;;)
    {

        if(i_0 <= steps_0)
        {
        }
        else
        {

            hit_0 = 1.0;

            break;
        }

        float _S3 = float(steps_0);

        float t_0 = float(i_0) / _S3;
        float below_0 = 1.0 - reliefRead_0(uv_1 + view_0 * t_0, dx_1, dy_1, selector_2, shifts_2) - t_0;
        if(below_0 <= 0.0)
        {

            hit_0 = t_0 - below_0 / min(below_0 - above_0, -9.9999997473787516e-05) / _S3;

            break;
        }

        int _S4 = i_0 + 1;

        above_0 = below_0;

        i_0 = _S4;

    }

    vec2 _S5 = uv_1 + view_0 * hit_0;

    float most_0 = 0.0;

    int j_0 = 0;

    for(;;)
    {

        if(j_0 < lightSteps_0)
        {
        }
        else
        {

            break;
        }

        float climb_0 = hit_0 * (float(j_0) + 0.5) / float(lightSteps_0);
        float _S6 = max(most_0, reliefRead_0(_S5 + rise_0 * climb_0, dx_1, dy_1, selector_2, shifts_2) - (1.0 - hit_0) - climb_0);

        int _S7 = j_0 + 1;

        most_0 = _S6;

        j_0 = _S7;

    }



    return vec3(_S5, 1.0 - nearView_1 * smoothstep(0.019999999552965164, 0.11999999731779099, most_0));
}

vec3 stationTileDepth_0(vec2 ground_0, vec2 tile_1, vec2 dx_2, vec2 dy_2, vec3 toEye_1, vec3 sun_1, bool reflected_1)
{

    float _S8 = min(length(dx_2 * tile_1), length(dy_2 * tile_1));

    float nearView_2;
    if(reflected_1)
    {

        nearView_2 = 0.0;

    }
    else
    {

        nearView_2 = 1.0 - smoothstep(0.0020000000949949026, 0.008999999612569809, _S8);

    }
    if(nearView_2 <= 0.0)
    {

        return vec3(ground_0, 1.0);
    }

    vec3 hit_1 = stationMarch_0(ground_0 / tile_1, dx_2, dy_2, - toEye_1.xz / max(toEye_1.y, 0.25) * 0.012000000104308128 * nearView_2 / tile_1, sun_1.xz / max(sun_1.y, 0.10000000149011612) * 0.012000000104308128 / tile_1, nearView_2, 12, 8, vec3(-1.0, 0.0, 0.0), vec4(ivec4(0)));
    return vec3(hit_1.xy * tile_1, hit_1.z);
}

vec3 stationScanDepth_0(vec2 uv_2, vec2 dx_3, vec2 dy_3, vec3 toEye_2, vec3 sun_2, float depth_1, float nearView_3, bool sculpted_1, vec3 selector_3, vec4 shifts_3)
{
    if(depth_1 <= 0.00039999998989515007)
    {

        return vec3(uv_2, 1.0);
    }

    vec2 view_1 = - toEye_2.xy * depth_1 / (1.3999999761581421 * max(toEye_2.z, 0.30000001192092896));
    vec2 rise_1 = sun_2.xy * depth_1 / (1.3999999761581421 * max(sun_2.z, 0.10000000149011612));

    int _S9;
    if(sculpted_1)
    {

        _S9 = 6;

    }
    else
    {

        _S9 = 0;

    }

    return stationMarch_0(uv_2, dx_3, dy_3, view_1, rise_1, nearView_3, 10, _S9, selector_3, shifts_3);
}
