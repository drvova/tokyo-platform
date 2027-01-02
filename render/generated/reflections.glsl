float stationWeight_0(float nl_0, float nearness_0, float a2_0)
{

    float d_0 = a2_0 + 1.0 + (a2_0 - 1.0) * nl_0;
    return nl_0 * nearness_0 * nearness_0 * nearness_0 / (d_0 * d_0);
}

vec3 stationIntegrateLobe_0(vec3 n_0, float a2_1, float size_1)
{

    vec3 _S1 = vec3(ivec3(0));

    float _S2 = log2(size_1 / 16.0);

    int face_0 = 0;

    vec3 sum_0 = _S1;

    float total_0 = 0.0;
    for(;;)
    {

        if(face_0 < 3)
        {
        }
        else
        {

            break;
        }

        int y_0 = 0;

        for(;;)
        {

            if(y_0 < 16)
            {
            }
            else
            {

                break;
            }

            int x_0 = 0;

            vec3 sum_1 = sum_0;

            float total_1 = total_0;

            for(;;)
            {

                if(x_0 < 16)
                {
                }
                else
                {

                    break;
                }

                vec2 at_0 = (vec2(float(x_0), float(y_0)) + 0.5) / 8.0 - 1.0;

                vec3 dir_1;
                if(face_0 == 0)
                {

                    dir_1 = vec3(1.0, at_0);

                }
                else
                {

                    if(face_0 == 1)
                    {

                        dir_1 = vec3(at_0.x, 1.0, at_0.y);

                    }
                    else
                    {

                        dir_1 = vec3(at_0, 1.0);

                    }

                }
                float nearScale_0 = (inversesqrt((dot(at_0, at_0) + 1.0)));
                float facing_0 = dot(n_0, dir_1);
                float weight_0 = stationWeight_0(abs(facing_0) * nearScale_0, nearScale_0, a2_1);

                vec3 _S3;
                if(facing_0 < 0.0)
                {

                    _S3 = - dir_1;

                }
                else
                {

                    _S3 = dir_1;

                }

                vec3 sum_2 = sum_1 + cubeLight_0(_S3, _S2) * weight_0;
                float total_2 = total_1 + weight_0;

                x_0 = x_0 + 1;

                sum_1 = sum_2;

                total_1 = total_2;

            }

            y_0 = y_0 + 1;

            sum_0 = sum_1;

            total_0 = total_1;

        }

        face_0 = face_0 + 1;

    }

    return sum_0 / total_0;
}

vec4 stationGGX_0(vec3 n_1, float x_1, float phi_0, float a2_2)
{

    vec3 up_0;
    if((abs(n_1.z)) < 0.99900001287460327)
    {

        up_0 = vec3(0.0, 0.0, 1.0);

    }
    else
    {

        up_0 = vec3(1.0, 0.0, 0.0);

    }
    vec3 tangent_0 = normalize(cross(up_0, n_1));
    float _S4 = 1.0 - x_1;

    float _S5 = a2_2 * x_1;

    float q_0 = 1.0 / (_S4 + _S5);
    float nl_1 = (_S4 - _S5) * q_0;

    return vec4(n_1 * nl_1 + (tangent_0 * cos(phi_0) + cross(n_1, tangent_0) * sin(phi_0)) * (2.0 * sqrt(_S5 * _S4) * q_0), max(0.0, nl_1));
}

float stationFilterLevel_0(float x_2, float a2_3, float size_2, float samples_0)
{
    return max(log2(a2_3 / (1.0 - x_2 + a2_3 * x_2)) + (log2(size_2) + 0.5 * log2(6.0 / (samples_0 * a2_3)) + 0.5), 0.0);
}

vec3 stationSampleLobe_0(vec3 n_2, float a2_4, float size_3)
{

    vec3 _S6 = vec3(ivec3(0));

    int i_0 = 0;

    vec3 sum_3 = _S6;

    float total_3 = 0.0;

    for(;;)
    {

        if(i_0 < 256)
        {
        }
        else
        {

            break;
        }

        float x_3 = float(i_0) / 256.0;

        int bits_0 = ((i_0 & 85) << 1) | ((i_0 & 170) >> 1);
        int bits_1 = ((bits_0 & 51) << 2) | ((bits_0 & 204) >> 2);

        vec4 ray_0 = stationGGX_0(n_2, x_3, float(((bits_1 & 15) << 4) | (bits_1 >> 4)) * 6.2831854820251465 / 256.0, a2_4);
        float _S7 = ray_0.w;

        if(_S7 > 0.0)
        {
            float total_4 = total_3 + _S7;

            sum_3 = sum_3 + cubeLight_0(ray_0.xyz, stationFilterLevel_0(x_3, a2_4, size_3, 256.0)) * _S7;

            total_3 = total_4;

        }

        i_0 = i_0 + 1;

    }

    return sum_3 / total_3;
}

vec3 stationPrefilter_0(vec3 direction_0, float fraction_1, float size_4, bool integrate_1)
{

    vec3 n_3 = normalize(direction_0);
    if(fraction_1 == 0.0)
    {

        return cubeLight_0(n_3, 0.0);
    }

    float roughness_0 = 1.0 - sqrt(1.0 - fraction_1);
    float alpha_0 = roughness_0 * roughness_0;
    if(integrate_1)
    {

        return stationIntegrateLobe_0(n_3, alpha_0 * alpha_0, size_4);
    }

    return stationSampleLobe_0(n_3, alpha_0 * alpha_0, size_4);
}
