vec3 radianceSaturate_0(vec3 x_0)
{

    return clamp(x_0, vec3(0.0), vec3(1.0));
}

float radianceSaturate_1(float x_1)
{

    return clamp(x_1, 0.0, 1.0);
}

vec2 stationBall_0(vec3 view_0, vec3 normal_0)
{

    vec3 across_0 = normalize(vec3(view_0.z, 0.0, - view_0.x));
    return vec2(dot(across_0, normal_0), - dot(cross(view_0, across_0), normal_0)) * 0.49500000476837158 + 0.5;
}

vec2 stationScroll_0(vec2 uv_0, vec2 scroll_0, float turn_0, float share_0)
{

    float a_0 = turn_0 * share_0;
    vec2 p_0 = uv_0 - 0.5;
    float _S1 = p_0.x;

    float _S2 = cos(a_0);

    float _S3 = p_0.y;

    float _S4 = sin(a_0);

    return vec2(_S1 * _S2 + _S3 * _S4, _S3 * _S2 - _S1 * _S4) + 0.5 + scroll_0 * share_0;
}

float stationSoften_0(vec3 p_1, vec3 eyes_0, vec3 neck_0, float aroundEyes_0, float atThroat_0)
{

    return max((1.0 - smoothstep(0.054999999701976776, 0.14499999582767487, distance(p_1, eyes_0))) * aroundEyes_0, (1.0 - smoothstep(0.052000001072883606, 0.089000001549720764, distance(p_1, neck_0))) * atThroat_0);
}

vec3 stationToon_0(vec3 base_0, vec3 shade_0, vec3 n_0, vec3 toEye_0, vec3 sun_0, vec3 keyLight_0, float fillLight_0, float inside_0, vec3 lamps_0, float edge_0, float toony_0, vec3 sphere_0, vec3 rim_0, float lift_0, float power_0, float rimLit_0, vec3 rimMap_0, vec3 glow_0)
{

    float _S5 = max(9.9999997473787516e-06, 1.0 - toony_0);

    vec3 key_0 = keyLight_0 / 3.1415927410125732;



    return key_0 * mix(shade_0, base_0, vec3(radianceSaturate_1((dot(n_0, sun_0) + edge_0 + _S5) / (2.0 * _S5)))) + (mix(vec3(0.79129999876022339, 0.59719997644424438, 0.46208000183105469), vec3(0.70837998390197754, 0.81484997272491455, 1.0), vec3(n_0.y * 0.5 + 0.5)) * fillLight_0 / 3.1415927410125732 * (1.0 - 0.60000002384185791 * inside_0) + lamps_0 * 0.60000002384185791) * base_0 + (pow(radianceSaturate_1(1.0 - dot(n_0, toEye_0) + lift_0), power_0) * rim_0 + sphere_0) * rimMap_0 * mix(vec3(ivec3(1)), key_0, vec3(rimLit_0)) + glow_0;
}

float stationRough_0(float rough_0, vec3 curvature_0, vec3 dx_0, vec3 dy_0)
{

    return sqrt(sqrt(min(pow(min(max(rough_0, 0.045000001788139343) + max(curvature_0.x, max(curvature_0.y, curvature_0.z)), 1.0), 4.0) + min(0.5 * (dot(dx_0, dx_0) + dot(dy_0, dy_0)), 0.18000000715255737), 1.0)));
}

vec4 stationBounceRay_0(vec3 normal_1, vec2 seed_0, float number_0)
{

    vec3 _S6;
    if((abs(normal_1.y)) > 0.69999998807907104)
    {

        _S6 = vec3(1.0, 0.0, 0.0);

    }
    else
    {

        _S6 = vec3(0.0, 1.0, 0.0);

    }

    vec3 across_1 = normalize(cross(normal_1, _S6));
    vec2 sampleUV_0 = fract(seed_0 + number_0 * vec2(0.75487768650054932, 0.56984031200408936));
    float _S7 = sampleUV_0.y;

    float turn_1 = _S7 * 6.2831854820251465;
    float _S8 = sampleUV_0.x;
    return vec4(sqrt(_S8) * (across_1 * cos(turn_1) + cross(normal_1, across_1) * sin(turn_1)) + normal_1 * sqrt(1.0 - _S8), fract(_S8 * 7.130000114440918 + _S7));
}

vec3 stationEntered_0(vec3 direction_0)
{

    vec3 size_0 = abs(direction_0);
    float _S9 = size_0.x;

    float _S10 = size_0.y;

    bool _S11;

    if(_S9 > _S10)
    {

        _S11 = _S9 > (size_0.z);

    }
    else
    {

        _S11 = false;

    }

    if(_S11)
    {

        return vec3(float(- (int(sign((direction_0.x))))), 0.0, 0.0);
    }

    vec3 _S12;
    if(_S10 > (size_0.z))
    {

        _S12 = vec3(0.0, float(- (int(sign((direction_0.y))))), 0.0);

    }
    else
    {

        _S12 = vec3(0.0, 0.0, float(- (int(sign((direction_0.z))))));

    }

    return _S12;
}

vec4 stationGGX_0(vec3 n_1, float x_2, float phi_0, float a2_0)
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
    float _S13 = 1.0 - x_2;

    float _S14 = a2_0 * x_2;

    float q_0 = 1.0 / (_S13 + _S14);
    float nl_0 = (_S13 - _S14) * q_0;

    return vec4(n_1 * nl_0 + (tangent_0 * cos(phi_0) + cross(n_1, tangent_0) * sin(phi_0)) * (2.0 * sqrt(_S14 * _S13) * q_0), max(0.0, nl_0));
}

float stationFilterLevel_0(float x_3, float a2_1, float size_1, float samples_0)
{
    return max(log2(a2_1 / (1.0 - x_3 + a2_1 * x_3)) + (log2(size_1) + 0.5 * log2(6.0 / (samples_0 * a2_1)) + 0.5), 0.0);
}

float stationBlurWeight_0(float gap_0, vec2 offset_0)
{

    return exp(- gap_0 * gap_0 - dot(offset_0, offset_0) * 0.2199999988079071);
}

float stationWeight_0(float nl_1, float nearness_0, float a2_2)
{

    float d_0 = a2_2 + 1.0 + (a2_2 - 1.0) * nl_1;
    return nl_1 * nearness_0 * nearness_0 * nearness_0 / (d_0 * d_0);
}

float stationSpecularOpen_0(vec3 localLight_0, vec3 capturedLight_0, float rough_1)
{

    const vec3 luma_0 = vec3(0.2125999927520752, 0.71520000696182251, 0.072200000286102295);


    return mix(1.0, clamp(dot(localLight_0, luma_0) / max(dot(capturedLight_0, luma_0), 0.0010000000474974513), 0.15000000596046448, 1.0), smoothstep(0.11999999731779099, 0.55000001192092896, rough_1));
}

vec3 stationMultiple_0(vec3 f0_0, vec2 dfg_0)
{

    float _S15 = dfg_0.x;

    float _S16 = dfg_0.y;

    float escaped_0 = 1.0 - (_S15 + _S16);

    vec3 average_0 = f0_0 + (1.0 - f0_0) * 0.04761900007724762;
    return (f0_0 * _S15 + _S16) * average_0 / (1.0 - escaped_0 * average_0) * escaped_0;
}

vec3 stationIndirect_0(vec3 color_0, float metal_0, vec2 dfg_1, vec3 irradiance_0, vec3 reflection_0, float above_0, float inside_1, float visibility_0)
{
    const vec3 dielectric_0 = vec3(0.039999999105930328);
    vec3 multiple_0 = stationMultiple_0(dielectric_0, dfg_1);
    vec3 _S17 = vec3(metal_0);
    float _S18 = dfg_1.x;

    float _S19 = dfg_1.y;

    float open_0 = radianceSaturate_1(1.0 + 1.2999999523162842 * above_0);
    return irradiance_0 * (color_0 * (1.0 - metal_0) * (1.0 - (dielectric_0 * _S18 + _S19) - multiple_0) + mix(multiple_0, stationMultiple_0(color_0, dfg_1), _S17)) + reflection_0 * (mix(dielectric_0, color_0, _S17) * _S18 + _S19) * open_0 * open_0 * (1.0 - 0.80000001192092896 * inside_1) * visibility_0;
}

float stationPixelNoise_0(vec2 pixel_0)
{

    return fract(52.982917785644531 * fract(dot(pixel_0, vec2(0.067110560834407806, 0.0058371499180793762))));
}

float stationPackDiffuse_0(vec3 color_1, vec2 pixel_1, float seconds_0)
{

    const vec3 steps_0 = vec3(15.0, 15.0, 7.0);


    return dot(min(floor(sqrt(radianceSaturate_0(color_1)) * steps_0 + stationPixelNoise_0(pixel_1 + 5.5882377624511719 * floor(fract(seconds_0) * 60.0))), steps_0), vec3(128.0, 8.0, 1.0));
}

vec3 stationUnpackDiffuse_0(float code_0)
{

    if(code_0 <= 1.0)
    {

        return vec3(ivec3(0));
    }

    uint bits_0 = uint(code_0 + 0.5);
    vec3 c_0 = vec3(float(bits_0 >> 7), float((bits_0 >> 3) & 15U), float(bits_0 & 7U)) / vec3(15.0, 15.0, 7.0);
    return c_0 * c_0;
}

vec3 stationRelight_0(vec3 here_0, vec3 albedo_0, vec3 bounce_0, vec3 clear_0, float night_0)
{

    return max(here_0 + albedo_0 * bounce_0 * clear_0 * (1.0 - 0.89999997615814209 * night_0), here_0 * 0.20000000298023224);
}
