float temporalSaturate_0(float x_0)
{

    return clamp(x_0, 0.0, 1.0);
}

vec3 stationCompress_0(vec3 color_0)
{

    vec3 c_0 = color_0 / (1.0 + max(dot(color_0, vec3(0.2125999927520752, 0.71520000696182251, 0.072200000286102295)), 0.0));
    float _S3 = c_0.z;

    float orange_0 = c_0.x - _S3;
    float middle_0 = _S3 + orange_0 * 0.5;
    float green_0 = c_0.y - middle_0;
    return vec3(middle_0 + green_0 * 0.5, orange_0, green_0);
}

vec2 stationMotion_0(vec2 followed_0, vec2 jitter_1, vec3 before_0)
{

    return followed_0 - jitter_1 * 0.5 - (before_0.xy / max(before_0.z, 9.9999997473787516e-05) * 0.5 + 0.5);
}

vec4 stationCubic_0(float f_0)
{

    float _S4 = f_0 * f_0;

    float _S5 = _S4 * f_0;

    float _S6 = _S5 * 0.5;

    float a_0 = _S4 - _S6 - f_0 * 0.5;
    float b_0 = _S5 * 1.5 - _S4 * 2.5 + 1.0;
    float d_0 = _S6 - _S4 * 0.5;
    return vec4(a_0, b_0, 1.0 - a_0 - b_0 - d_0, d_0);
}

vec3 stationHistory_0(vec2 uv_1, vec2 extent_0)
{

    vec2 pos_0 = uv_1 * extent_0;
    vec2 center_0 = floor(pos_0 - 0.5) + 0.5;
    vec2 f_1 = pos_0 - center_0;
    vec4 x_1 = stationCubic_0(f_1.x);

    vec4 y_0 = stationCubic_0(f_1.y);
    float _S7 = x_1.z;

    float _S8 = x_1.y + _S7;

    float _S9 = y_0.z;

    float _S10 = y_0.y + _S9;
    vec2 mid_0 = (center_0 + vec2(_S7, _S9) / vec2(_S8, _S10)) / extent_0;
    vec2 low_0 = (center_0 - 1.0) / extent_0;

    vec2 high_0 = (center_0 + 2.0) / extent_0;
    float _S11 = _S8 * y_0.x;

    float _S12 = x_1.x * _S10;

    float _S13 = x_1.w * _S10;

    float _S14 = _S8 * y_0.w;
    float central_0 = _S8 * _S10;
    float _S15 = mid_0.x;
    float _S16 = mid_0.y;



    return max((historyRead_0(vec2(_S15, low_0.y)) * _S11 + historyRead_0(vec2(low_0.x, _S16)) * _S12 + historyRead_0(mid_0) * central_0 + historyRead_0(vec2(high_0.x, _S16)) * _S13 + historyRead_0(vec2(_S15, high_0.y)) * _S14) / (_S11 + _S12 + central_0 + _S13 + _S14), vec3(0.0));
}

vec3 stationExpand_0(vec3 c_1)
{

    float _S17 = c_1.z;

    float middle_1 = c_1.x - _S17 * 0.5;
    float _S18 = c_1.y;

    float blue_0 = middle_1 - _S18 * 0.5;
    vec3 _S19 = max(vec3(blue_0 + _S18, _S17 + middle_1, blue_0), vec3(0.0));
    return _S19 / max(1.0 - dot(_S19, vec3(0.2125999927520752, 0.71520000696182251, 0.072200000286102295)), 0.0010000000474974513);
}

vec3 stationTemporal_0(vec3 color_1, vec3 history_0, vec3 mean_0, vec3 squares_0, vec2 motionPixels_0)
{

    vec3 spread_0 = sqrt(max(squares_0 - mean_0 * mean_0, vec3(0.0))) * 1.25;


    return stationExpand_0(mix(clamp(stationCompress_0(history_0), mean_0 - spread_0, mean_0 + spread_0), stationCompress_0(color_1), vec3(mix(0.079999998211860657, 0.2199999988079071, temporalSaturate_0(length(motionPixels_0) * 0.25)))));
}

vec3 stationResolve_0(vec2 pixel_0, vec2 extent_1, vec2 halfView_0, vec2 shift_0, bool reset_0)
{

    ivec2 _S20 = ivec2(floor(pixel_0));
    vec3 color_2 = currentRead_0(_S20);
    if(reset_0)
    {

        return color_2;
    }

    vec3 _S21 = vec3(ivec3(0));

    vec2 _S22 = vec2(ivec2(0));

    float nearest_0 = 1.0e+09;

    vec2 aside_0 = _S22;

    int y_1 = -1;

    vec3 mean_1 = _S21;

    vec3 squares_1 = _S21;

    for(;;)
    {

        if(y_1 <= 1)
        {
        }
        else
        {

            break;
        }

        float nearest_1 = nearest_0;

        vec2 aside_1 = aside_0;

        int x_2 = -1;

        for(;;)
        {

            if(x_2 <= 1)
            {
            }
            else
            {

                break;
            }

            ivec2 neighbor_0 = clamp(_S20 + ivec2(x_2, y_1), ivec2(0), ivec2(extent_1) - 1);
            float d_1 = temporalDepth_0(neighbor_0);
            if(d_1 < nearest_1)
            {

                vec2 _S23 = vec2(float(x_2), float(- y_1));

                nearest_1 = d_1;

                aside_1 = _S23;

            }
            vec3 c_2 = stationCompress_0(currentRead_0(neighbor_0));
            vec3 mean_2 = mean_1 + c_2 / 9.0;
            vec3 squares_2 = squares_1 + c_2 * c_2 / 9.0;

            x_2 = x_2 + 1;

            mean_1 = mean_2;

            squares_1 = squares_2;

        }

        int _S24 = y_1 + 1;

        nearest_0 = nearest_1;

        aside_0 = aside_1;

        y_1 = _S24;

    }

    vec2 _S25 = pixel_0 / extent_1;

    vec2 place_0 = _S25;
    place_0[1] = 1.0 - _S25.y;
    vec2 followed_1 = place_0 + aside_0 / extent_1;
    vec3 before_1 = beforeClip_0(vec3((followed_1 * 2.0 - 1.0 - shift_0) * halfView_0, -1.0) * nearest_0);
    vec2 motion_0 = stationMotion_0(followed_1, shift_0, before_1);
    vec2 source_0 = place_0 - motion_0;

    bool _S26;
    if((any(bvec2((lessThanEqual(source_0,vec2(0.0)))))))
    {

        _S26 = true;

    }
    else
    {

        _S26 = (any(bvec2((greaterThanEqual(source_0,vec2(1.0))))));

    }

    if(_S26)
    {

        _S26 = true;

    }
    else
    {

        _S26 = (before_1.z) <= 0.0099999997764825821;

    }

    if(_S26)
    {

        return color_2;
    }
    return stationTemporal_0(color_2, stationHistory_0(vec2(source_0.x, 1.0 - source_0.y), extent_1), mean_1, squares_1, motion_0 * extent_1);
}
