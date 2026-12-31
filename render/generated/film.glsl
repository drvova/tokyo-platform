float filmSaturate_0(float x_0)
{

    return clamp(x_0, 0.0, 1.0);
}

float stationToned_0(vec3 rgb_0)
{

    float _S1 = max(dot(rgb_0, vec3(0.2125999927520752, 0.71520000696182251, 0.072200000286102295)), 9.9999997473787516e-05);
    return _S1 / (1.0 + _S1);
}

float stationCrisp_0(float middle_0, vec4 around_0)
{

    float _S2 = around_0.x;

    float _S3 = around_0.y;

    float _S4 = around_0.z;

    float _S5 = around_0.w;

    float _S6 = min(middle_0, min(min(_S2, _S3), min(_S4, _S5)));
    float _S7 = max(middle_0, max(max(_S2, _S3), max(_S4, _S5)));

    float sharp_0 = clamp(middle_0 + (middle_0 - dot(around_0, vec4(0.25))) * sqrt(filmSaturate_0(min(_S6, 1.0 - _S7) / max(_S7, 0.0010000000474974513))) * 0.69999998807907104, _S6 * 0.93999999761581421, min(_S7 * 1.0499999523162842, 0.99000000953674316));
    return sharp_0 * (1.0 - middle_0) / max(middle_0 * (1.0 - sharp_0), 9.9999997473787516e-05);
}

vec3 stationFocus_0(vec2 lens_0, vec2 source_1, vec4 effect_0, float walking_1, vec2 size_1)
{

    float edge_0 = dot(lens_0, lens_0);
    vec2 warped_0 = lens_0 * (0.93500000238418579 + edge_0 * 0.032000001519918442);

    vec2 fringe_0 = warped_0 * edge_0 * (0.00036999999429099262 + walking_1 * 0.00014000000373926014) + (warped_0 * 0.5 + 0.5 - source_1) * effect_0.w * 0.0080000003799796104 + lens_0 * effect_0.z * 0.0030000000260770321;
    vec2 uv_1 = effect_0.xy;
    vec3 center_0 = filmRead_0(uv_1);

    vec2 dx_0 = vec2(1.0 / size_1.x, 0.0);

    vec2 dy_0 = vec2(0.0, 1.0 / size_1.y);


    return vec3(filmRead_0(uv_1 + fringe_0).x, center_0.y, filmRead_0(uv_1 - fringe_0).z) * stationCrisp_0(stationToned_0(center_0), vec4(stationToned_0(filmRead_0(uv_1 + dx_0)), stationToned_0(filmRead_0(uv_1 - dx_0)), stationToned_0(filmRead_0(uv_1 + dy_0)), stationToned_0(filmRead_0(uv_1 - dy_0))));
}

vec3 stationShutter_0(vec2 uv_3, vec3 color_0, float depth_0, vec3 before_0, float elapsed_1, vec2 size_2)
{

    float _S8 = before_0.z;

    if(_S8 < 0.0099999997764825821)
    {

        return color_0;
    }

    vec2 smear_0 = (uv_3 - (before_0.xy / _S8 * 0.5 + 0.5)) * min(0.72000002861022949, 0.0060000000521540642 / max(0.0010000000474974513, elapsed_1));
    float extent_0 = length(smear_0 * size_2);
    if(extent_0 < 1.0)
    {

        return color_0;
    }

    vec2 smear_1 = smear_0 * min(1.0, 11.0 / extent_0);
    vec3 _S9 = vec3(ivec3(0));

    int i_0 = -3;

    vec3 sum_0 = _S9;

    float weights_0 = 0.0;

    for(;;)
    {

        if(i_0 <= 3)
        {
        }
        else
        {

            break;
        }

        vec2 along_0 = uv_3 + smear_1 * float(i_0) * 0.16666999459266663;
        float weight_0 = 1.0 - smoothstep(0.0099999997764825821, 0.15000000596046448, abs(filmDepth_0(along_0) / depth_0 - 1.0));
        vec3 sum_1 = sum_0 + filmRead_0(along_0) * weight_0;
        float weights_1 = weights_0 + weight_0;

        i_0 = i_0 + 1;

        sum_0 = sum_1;

        weights_0 = weights_1;

    }

    return mix(color_0, sum_0 / max(weights_0, 1.0), vec3(smoothstep(1.0, 3.5, extent_0) * 0.75999999046325684));
}

vec3 stationGlow_0(vec2 uv_5)
{

    return glowRead_0(uv_5, 0.0) * 0.25 + glowRead_0(uv_5, 1.0) * 0.23000000417232513 + glowRead_0(uv_5, 2.0) * 0.2199999988079071 + glowRead_0(uv_5, 3.0) * 0.30000001192092896 + glowRead_0(uv_5, 4.0) * 0.34999999403953552;
}
