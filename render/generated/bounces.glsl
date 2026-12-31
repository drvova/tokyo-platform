float bouncesSaturate_0(float x_0)
{

    return clamp(x_0, 0.0, 1.0);
}

vec2 stationRecall_0(float code_0)
{

    float bin_0 = floor(code_0 / 8.0);
    return vec2(((exp2(((bin_0 + 0.5) / 24.0))) - 1.0) / 8.0, code_0 - bin_0 * 8.0);
}

vec3 stationVolume_0(vec3 at_0, float level_0)
{

    float edge_0 = (exp2((ceil(level_0)))) / 128.0;
    return vec3(clamp(at_0.x, edge_0, 1.0 - edge_0) * 0.5, at_0.yz);
}

vec3 stationFollow_0(vec3 p_2, vec3 toward_0, vec3 start_0, vec3 dir_0, vec3 face_0, float offset_0, vec2 scale_0, vec2 trainRange_0, float boost_0)
{

    bool _S3;

    int i_0 = 0;
    for(;;)
    {

        if(i_0 < 9)
        {
        }
        else
        {

            break;
        }

        float share_0 = (float(i_0) + offset_0) / 9.0;
        vec3 q_0 = p_2 + toward_0 * (0.89999997615814209 * share_0 * share_0 + 0.012000000104308128);
        float _S4 = q_0.z;

        if(_S4 > -0.059999998658895493)
        {

            break;
        }

        float _S5 = - _S4;

        vec2 uv_4 = 0.5 + 0.5 * q_0.xy * scale_0 / _S5;
        if((any(bvec2((greaterThanEqual(abs(uv_4 - 0.5),vec2(0.5)))))))
        {

            break;
        }

        float behind_0 = _S5 - bounceDepth_0(uv_4);
        if(behind_0 > 0.0060000000521540642)
        {

            _S3 = behind_0 < (0.05000000074505806 + 0.30000001192092896 * share_0);

        }
        else
        {

            _S3 = false;

        }

        if(_S3)
        {

            return min(vec3(ivec3(3)), bounceRead_0(uv_4));
        }

        i_0 = i_0 + 1;

    }

    vec4 _S6 = vec4(ivec4(0));
    vec3 _S7 = vec3(ivec3(0));
    float _S8 = 0.25 * (0.69999998807907104 + offset_0 * 0.60000002384185791);

    i_0 = 0;

    float t_0 = _S8;

    vec4 met_0 = _S6;

    vec3 glow_0 = _S7;

    float middle_0 = 0.0;
    for(;;)
    {

        if(i_0 < 9)
        {
        }
        else
        {

            break;
        }

        float _S9 = max(0.25, t_0 * 0.41999998688697815);
        vec3 at_1 = (start_0 + dir_0 * t_0 - vec3(-8.0, -1.0, -56.0)) / vec3(16.0, 6.0, 112.0);
        if((all(bvec3((lessThan(abs(at_1 - 0.5),vec3(0.5)))))))
        {

            float _S10 = min(3.0, log2(_S9 * 4.0));
            vec3 uv_5 = stationVolume_0(at_1, _S10);
            float _S11 = 1.0 - met_0.w;

            vec4 hit_0 = cubeRead_0(uv_5, _S10) * _S11;
            vec3 glow_1 = glow_0 + cubeRead_0(uv_5 + vec3(0.5, 0.0, 0.0), _S10).xyz * _S11 * 8.0;
            float middle_1 = middle_0 + hit_0.w * t_0;
            vec4 met_1 = met_0 + hit_0;
            if((met_1.w) > 0.95999997854232788)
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

        float t_1 = t_0 + _S9;

        i_0 = i_0 + 1;

        t_0 = t_1;

    }

    float _S12 = met_0.w;

    vec3 light_0;

    if(_S12 > 0.019999999552965164)
    {

        light_0 = glow_0 + met_0.xyz * bounceLight_0(start_0 + dir_0 * max(middle_0 / _S12 - 0.25, 0.0), face_0);

    }
    else
    {

        light_0 = glow_0;

    }
    float _S13 = trainRange_0.x;

    if(_S13 > 0.05000000074505806)
    {

        _S3 = (trainRange_0.y) > _S13;

    }
    else
    {

        _S3 = false;

    }

    if(_S3)
    {

        _S3 = _S13 < t_0;

    }
    else
    {

        _S3 = false;

    }

    if(_S3)
    {

        light_0 = light_0 + 0.41999998688697815 * (1.0 - _S12) * bounceLight_0(start_0 + dir_0 * (_S13 - 0.05000000074505806), face_0);

    }
    else
    {

        light_0 = light_0 + (1.0 - _S12) * bounceSky_0(start_0 + dir_0 * t_0, dir_0);

    }


    return light_0 * boost_0;
}

float stationRemember_0(float away_0, float age_0)
{

    return floor(log2(1.0 + min(away_0, 90.0) * 8.0) * 24.0) * 8.0 + age_0;
}
