float resolveSaturate_0(float x_0)
{

    return clamp(x_0, 0.0, 1.0);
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

vec2 stationRay_0(vec2 direction_0, float tap_0, float height_0, float distance_0)
{
    float _S1 = tap_0 + 0.5;

    return round(direction_0 * (1.5 + min(128.0, 0.37999999523162842 * height_0 / distance_0) / 324.0 * _S1 * _S1));
}

float stationBlock_0(vec3 n_1, vec3 v_0)
{

    float squared_0 = dot(v_0, v_0);

    return max(0.0, dot(n_1, v_0) * (inversesqrt((max(squared_0, 9.99999993922529029e-09)))) - 0.075000002980232239) * max(0.0, 1.0 - squared_0 * 3.0);
}

vec2 stationTurn_0(vec2 d_0)
{

    float _S2 = d_0.x;

    float _S3 = d_0.y;

    return vec2(-0.73737001419067383 * _S2 + 0.67549002170562744 * _S3, -0.67549002170562744 * _S2 - 0.73737001419067383 * _S3);
}

vec3 stationCompress_0(vec3 color_0)
{

    vec3 c_0 = color_0 / (1.0 + max(dot(color_0, vec3(0.2125999927520752, 0.71520000696182251, 0.072200000286102295)), 0.0));
    float _S4 = c_0.z;

    float orange_0 = c_0.x - _S4;
    float middle_0 = _S4 + orange_0 * 0.5;
    float green_0 = c_0.y - middle_0;
    return vec3(middle_0 + green_0 * 0.5, orange_0, green_0);
}

vec2 stationMotion_0(vec2 followed_0, vec2 jitter_1, vec3 before_0)
{

    return followed_0 - jitter_1 * 0.5 - (before_0.xy / max(before_0.z, 9.9999997473787516e-05) * 0.5 + 0.5);
}

vec4 stationCubic_0(float f_0)
{

    float _S5 = f_0 * f_0;

    float _S6 = _S5 * f_0;

    float _S7 = _S6 * 0.5;

    float a_0 = _S5 - _S7 - f_0 * 0.5;
    float b_0 = _S6 * 1.5 - _S5 * 2.5 + 1.0;
    float d_1 = _S7 - _S5 * 0.5;
    return vec4(a_0, b_0, 1.0 - a_0 - b_0 - d_1, d_1);
}

vec3 stationExpand_0(vec3 c_1)
{

    float _S8 = c_1.z;

    float middle_1 = c_1.x - _S8 * 0.5;
    float _S9 = c_1.y;

    float blue_0 = middle_1 - _S9 * 0.5;
    vec3 _S10 = max(vec3(blue_0 + _S9, _S8 + middle_1, blue_0), vec3(0.0));
    return _S10 / max(1.0 - dot(_S10, vec3(0.2125999927520752, 0.71520000696182251, 0.072200000286102295)), 0.0010000000474974513);
}

vec3 stationTemporal_0(vec3 color_1, vec3 history_0, vec3 mean_0, vec3 squares_0, vec2 motionPixels_0)
{

    vec3 spread_0 = sqrt(max(squares_0 - mean_0 * mean_0, vec3(0.0))) * 1.25;


    return stationExpand_0(mix(clamp(stationCompress_0(history_0), mean_0 - spread_0, mean_0 + spread_0), stationCompress_0(color_1), vec3(mix(0.079999998211860657, 0.2199999988079071, resolveSaturate_0(length(motionPixels_0) * 0.25)))));
}

float stationCrisp_0(float middle_2, vec4 around_0)
{

    float _S11 = around_0.x;

    float _S12 = around_0.y;

    float _S13 = around_0.z;

    float _S14 = around_0.w;

    float _S15 = min(middle_2, min(min(_S11, _S12), min(_S13, _S14)));
    float _S16 = max(middle_2, max(max(_S11, _S12), max(_S13, _S14)));

    float sharp_0 = clamp(middle_2 + (middle_2 - dot(around_0, vec4(0.25))) * sqrt(resolveSaturate_0(min(_S15, 1.0 - _S16) / max(_S16, 0.0010000000474974513))) * 0.69999998807907104, _S15 * 0.93999999761581421, min(_S16 * 1.0499999523162842, 0.99000000953674316));
    return sharp_0 * (1.0 - middle_2) / max(middle_2 * (1.0 - sharp_0), 9.9999997473787516e-05);
}

float stationOpen_0(float blocked_0, float soften_0)
{

    return mix(clamp(1.0 - blocked_0 * 0.12800000607967377, 0.34000000357627869, 1.0), 1.0, soften_0);
}

vec3 stationOccluded_0(vec3 color_2, float found_0, bool bounced_0)
{

    float _S17;
    if(bounced_0)
    {

        _S17 = 0.75;

    }
    else
    {

        _S17 = 0.0;

    }
    return color_2 * mix(mix(found_0, 1.0, _S17), 1.0, smoothstep(0.34999999403953552, 1.0, dot(color_2, vec3(0.33000001311302185))));
}
