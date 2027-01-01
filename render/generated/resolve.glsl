vec3 stationTowards_0(vec2 uv_1, vec2 offset_1, vec3 p_0, vec2 extent_0, vec2 halfView_0)
{
    return vec3((uv_1 * 2.0 - 1.0 + offset_1 * 2.0 / extent_0) * halfView_0, -1.0) * resolveDepth_0(uv_1, offset_1) - p_0;
}

vec3 stationFacing_0(vec3 left_0, vec3 right_0, vec3 above_0, vec3 below_0)
{

    vec3 across_0;
    if((abs(right_0.z)) < (abs(left_0.z)))
    {

        across_0 = right_0;

    }
    else
    {

        across_0 = left_0;

    }

    vec3 up_0;
    if((abs(above_0.z)) < (abs(below_0.z)))
    {

        up_0 = above_0;

    }
    else
    {

        up_0 = below_0;

    }
    vec3 n_0 = cross(across_0, up_0);
    return n_0 * (inversesqrt((max(dot(n_0, n_0), 9.99999968265522539e-21))));
}

vec3 stationViewNormal_0(vec2 uv_2, vec3 p_1, vec2 extent_1, vec2 halfView_1)
{

    return stationFacing_0(- stationTowards_0(uv_2, vec2(-1.0, 0.0), p_1, extent_1, halfView_1), stationTowards_0(uv_2, vec2(1.0, 0.0), p_1, extent_1, halfView_1), stationTowards_0(uv_2, vec2(0.0, 1.0), p_1, extent_1, halfView_1), - stationTowards_0(uv_2, vec2(0.0, -1.0), p_1, extent_1, halfView_1));
}

vec2 stationRay_0(vec2 direction_0, float tap_0, float height_0, float distance_0)
{
    float _S2 = tap_0 + 0.5;

    return round(direction_0 * (1.5 + min(128.0, 0.37999999523162842 * height_0 / distance_0) / 324.0 * _S2 * _S2));
}

float stationBlock_0(vec3 n_1, vec3 v_0)
{

    float squared_0 = dot(v_0, v_0);

    return max(0.0, dot(n_1, v_0) * (inversesqrt((max(squared_0, 9.99999993922529029e-09)))) - 0.075000002980232239) * max(0.0, 1.0 - squared_0 * 3.0);
}

vec2 stationTurn_0(vec2 d_0)
{

    float _S3 = d_0.x;

    float _S4 = d_0.y;

    return vec2(-0.73737001419067383 * _S3 + 0.67549002170562744 * _S4, -0.67549002170562744 * _S3 - 0.73737001419067383 * _S4);
}

float stationBlocked_0(vec2 uv_3, vec3 p_2, vec3 n_2, float noise_0, vec2 extent_2, vec2 halfView_2)
{

    float _S5 = - p_2.z;

    if(_S5 > 40.0)
    {

        return 0.0;
    }

    float turn_0 = noise_0 * 6.2829999923706055;

    vec2 d_1 = vec2(cos(turn_0), sin(turn_0));

    int i_0 = 0;

    float blocked_0 = 0.0;


    for(;;)
    {

        if(i_0 < 18)
        {
        }
        else
        {

            break;
        }
        float blocked_1 = blocked_0 + stationBlock_0(n_2, stationTowards_0(uv_3, stationRay_0(d_1, float(i_0), extent_2.y, _S5), p_2, extent_2, halfView_2));
        vec2 _S6 = stationTurn_0(d_1);

        int _S7 = i_0 + 1;

        d_1 = _S6;

        i_0 = _S7;

        blocked_0 = blocked_1;

    }

    return blocked_0;
}

float stationOpen_0(float blocked_2, float soften_0)
{

    return mix(clamp(1.0 - blocked_2 * 0.12800000607967377, 0.34000000357627869, 1.0), 1.0, soften_0);
}

vec3 stationOccluded_0(vec3 color_0, float found_0, bool bounced_0)
{

    float _S8;
    if(bounced_0)
    {

        _S8 = 0.75;

    }
    else
    {

        _S8 = 0.0;

    }
    return color_0 * mix(mix(found_0, 1.0, _S8), 1.0, smoothstep(0.34999999403953552, 1.0, dot(color_0, vec3(0.33000001311302185))));
}
