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
        vec3 p_0 = origin_0 + direction_0 * t_0;
        float _S2 = p_0.z;

        float _S3 = - _S2;

        vec2 place_0 = p_0.xy * 0.5 * projection_0 / max(_S3, 0.05000000074505806) + 0.5;

        bool _S4;
        if(_S2 >= -0.05000000074505806)
        {

            _S4 = true;

        }
        else
        {

            _S4 = (any(bvec2((lessThan(place_0,vec2(0.0))))));

        }

        bool _S5;

        if(_S4)
        {

            _S5 = true;

        }
        else
        {

            _S5 = (any(bvec2((greaterThan(place_0,vec2(1.0))))));

        }

        if(_S5)
        {

            break;
        }

        float behind_0 = _S3 - screenDistance_0(place_0);

        bool _S6;
        if(inFront_0)
        {

            _S6 = behind_0 >= 0.0;

        }
        else
        {

            _S6 = false;

        }

        float behind_1;

        if(_S6)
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
                float _S7 = - q_0.z;

                vec2 at_0 = q_0.xy * 0.5 * projection_0 / _S7 + 0.5;
                float gap_0 = _S7 - screenDistance_0(at_0);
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

                vec2 _S8 = min(place_1, 1.0 - place_1);

                return vec3(place_1, smoothstep(0.0030000000260770321, 0.054000001400709152, min(_S8.x, _S8.y)) * (1.0 - smoothstep(thickness_0 * 0.23999999463558197, thickness_0, behind_1)));
            }

        }
        else
        {

            behind_1 = behind_0;

        }

        bool _S9 = behind_1 < 0.0;

        int _S10 = i_0 + 1;

        inFront_0 = _S9;

        last_0 = t_0;

        i_0 = _S10;

    }

    return vec3(ivec3(0));
}
