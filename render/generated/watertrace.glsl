vec4 stationCrossing_0(vec3 eye_0, vec3 delta_0, vec2 levels_0)
{

    vec3 bed_0 = eye_0 + delta_0;
    float _S1 = bed_0.y;

    float _S2 = levels_0.y;

    bool hall_0;

    if(_S1 < _S2)
    {

        hall_0 = (bed_0.x) > -5.6999998092651367;

    }
    else
    {

        hall_0 = false;

    }

    if(hall_0)
    {

        hall_0 = (bed_0.x) < 3.7999999523162842;

    }
    else
    {

        hall_0 = false;

    }

    if(hall_0)
    {

        hall_0 = (bed_0.z) > -38.5;

    }
    else
    {

        hall_0 = false;

    }

    if(hall_0)
    {

        hall_0 = (bed_0.z) < -16.0;

    }
    else
    {

        hall_0 = false;

    }
    float _S3 = levels_0.x;

    bool track_0;

    if(_S1 < _S3)
    {

        track_0 = !hall_0;

    }
    else
    {

        track_0 = false;

    }

    float level_0;
    if(hall_0)
    {

        level_0 = _S2;

    }
    else
    {

        if(track_0)
        {

            level_0 = _S3;

        }
        else
        {

            level_0 = 0.0080000003799796104;

        }

    }
    float _S4 = (level_0 - eye_0.y) / min(delta_0.y, -9.9999997473787516e-05);

    float _S5;

    if(track_0)
    {

        _S5 = 1.0;

    }
    else
    {

        _S5 = 0.0;

    }

    float _S6;

    if(hall_0)
    {

        _S6 = 1.0;

    }
    else
    {

        _S6 = 0.0;

    }

    return vec4(level_0, _S4, _S5, _S6);
}

float stationWet_0(vec4 crossing_0, vec2 hit_0, float eyeY_0, float bottomY_0, float margin_0)
{

    float _S7 = crossing_0.x;

    bool _S8;

    if(eyeY_0 <= _S7)
    {

        _S8 = true;

    }
    else
    {

        _S8 = bottomY_0 >= _S7;

    }

    if(_S8)
    {

        return 0.0;
    }

    if((crossing_0.w) > 0.0)
    {

        return 1.0;
    }

    vec2 p_0 = abs(hit_0);

    float _S9;
    if((crossing_0.z) > 0.0)
    {

        float _S10 = p_0.x;

        if(_S10 < 8.3500003814697266)
        {

            _S8 = (p_0.y) < 177.0;

        }
        else
        {

            _S8 = false;

        }

        if(_S8)
        {

            if(_S10 > 4.25)
            {

                _S8 = true;

            }
            else
            {

                _S8 = (p_0.y) > 54.0;

            }

        }
        else
        {

            _S8 = false;

        }

        if(_S8)
        {

            _S9 = 1.0;

        }
        else
        {

            _S9 = 0.0;

        }

        return _S9;
    }

    if(bottomY_0 > -0.014000000432133675)
    {

        _S8 = (p_0.x) < 4.25;

    }
    else
    {

        _S8 = false;

    }

    if(_S8)
    {

        _S8 = (p_0.y) < 54.0;

    }
    else
    {

        _S8 = false;

    }

    if(_S8)
    {

        _S9 = smoothstep(-0.017999999225139618, 0.026000000536441803, margin_0);

    }
    else
    {

        _S9 = 0.0;

    }

    return _S9;
}

vec3 stationTrace_0(vec3 origin_0, vec3 direction_0, vec2 projection_0)
{

    bool inFront_0 = true;

    float last_0 = 0.0;

    int i_0 = 1;


    for(;;)
    {

        if(i_0 <= 40)
        {
        }
        else
        {

            break;
        }

        float j_0 = float(i_0);
        float t_0 = 0.017999999225139618 + j_0 * (0.041999999433755875 + j_0 * (0.010999999940395355 + j_0 * 0.00062000000616535544));
        vec3 p_1 = origin_0 + direction_0 * t_0;
        float _S12 = p_1.z;

        float _S13 = - _S12;

        vec2 place_0 = p_1.xy * 0.5 * projection_0 / max(_S13, 0.05000000074505806) + 0.5;

        bool _S14;
        if(_S12 >= -0.05000000074505806)
        {

            _S14 = true;

        }
        else
        {

            _S14 = (any(bvec2((lessThan(place_0,vec2(0.0))))));

        }

        bool _S15;

        if(_S14)
        {

            _S15 = true;

        }
        else
        {

            _S15 = (any(bvec2((greaterThan(place_0,vec2(1.0))))));

        }

        if(_S15)
        {

            break;
        }

        float behind_0 = _S13 - screenDistance_0(place_0);

        bool _S16;
        if(inFront_0)
        {

            _S16 = behind_0 >= 0.0;

        }
        else
        {

            _S16 = false;

        }

        float behind_1;

        if(_S16)
        {

            float low_0 = last_0;

            float high_0 = t_0;

            behind_1 = behind_0;

            vec2 place_1 = place_0;

            int k_0 = 0;


            for(;;)
            {

                if(k_0 < 5)
                {
                }
                else
                {

                    break;
                }

                float middle_0 = (low_0 + high_0) * 0.5;
                vec3 q_0 = origin_0 + direction_0 * middle_0;
                float _S17 = - q_0.z;

                vec2 at_0 = q_0.xy * 0.5 * projection_0 / _S17 + 0.5;
                float gap_0 = _S17 - screenDistance_0(at_0);
                if(gap_0 >= 0.0)
                {

                    high_0 = middle_0;

                    behind_1 = gap_0;

                    place_1 = at_0;

                }
                else
                {

                    low_0 = middle_0;

                }

                k_0 = k_0 + 1;

            }

            float thickness_0 = 0.039999999105930328 - (origin_0.z + direction_0.z * high_0) * 0.012000000104308128;
            if(behind_1 < thickness_0)
            {

                vec2 _S18 = min(place_1, 1.0 - place_1);

                return vec3(place_1, smoothstep(0.0030000000260770321, 0.054000001400709152, min(_S18.x, _S18.y)) * (1.0 - smoothstep(thickness_0 * 0.23999999463558197, thickness_0, behind_1)));
            }

        }
        else
        {

            behind_1 = behind_0;

        }

        bool _S19 = behind_1 < 0.0;

        int _S20 = i_0 + 1;

        inFront_0 = _S19;

        last_0 = t_0;

        i_0 = _S20;

    }

    return vec3(ivec3(0));
}

vec2 stationMirrorUV_0(vec2 uv_1, vec2 size_0, vec2 used_0)
{

    vec2 halfTexel_0 = 0.5 / size_0;
    return clamp(uv_1 * used_0, halfTexel_0, used_0 - halfTexel_0);
}

vec3 stationReflected_0(vec3 around_0, vec3 seen_0, float confidence_0, bool hall_1)
{

    vec3 _S21;
    if(hall_1)
    {

        _S21 = vec3(0.029999999329447746, 0.046000000089406967, 0.043999999761581421);

    }
    else
    {

        _S21 = around_0;

    }

    return mix(_S21, seen_0, vec3(confidence_0));
}
