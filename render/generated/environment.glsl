vec3 environmentSaturate_0(vec3 x_0)
{

    return clamp(x_0, vec3(0.0), vec3(1.0));
}

float environmentSaturate_1(float x_1)
{

    return clamp(x_1, 0.0, 1.0);
}

vec4 stationAir_0(vec3 path_0, float height_0, vec3 sun_0, float density_0, float fall_0)
{

    float away_0 = length(path_0);
    float rise_0 = path_0.y * fall_0;

    float _S1;
    if((abs(rise_0)) > 0.0010000000474974513)
    {

        _S1 = (1.0 - exp(- rise_0)) / rise_0;

    }
    else
    {

        _S1 = 1.0;

    }
    float depth_0 = density_0 * away_0;


    return vec4(exp(- depth_0 * depth_0 * (_S1 * exp(- max(height_0, -2.0) * fall_0)) * vec3(0.8399999737739563, 1.0, 1.2200000286102295)), pow(0.14440000057220459 / (1.3844000101089478 - 1.2400000095367432 * (dot(path_0, sun_0) / max(away_0, 0.0010000000474974513))), 1.5));
}

float stationLobe_0(float roughness_0, float nl_0, float nv_0, float nh_0)
{

    float alpha_0 = roughness_0 * roughness_0;
    float a2_0 = alpha_0 * alpha_0;
    float _S2 = 1.0 - a2_0;
    float d_0 = 1.0 - nh_0 * nh_0 * _S2;
    return 0.5 / max(nl_0 * sqrt(a2_0 + _S2 * nv_0 * nv_0) + nv_0 * sqrt(a2_0 + _S2 * nl_0 * nl_0), 9.99999997475242708e-07) * a2_0 / (d_0 * d_0 * 3.1415927410125732);
}

vec3 stationDirect_0(vec3 n_0, vec3 eyeDir_0, vec3 sun_1, vec3 arriving_0, vec3 diffuse_0, vec3 f0_0, float roughness_1, vec2 dfg_0)
{

    float nl_1 = environmentSaturate_1(dot(n_0, sun_1));
    vec3 h_0 = normalize(sun_1 + eyeDir_0);
    float vh_0 = environmentSaturate_1(dot(eyeDir_0, h_0));
    float grazing_0 = (exp2(((-5.5547299385070801 * vh_0 - 6.9831600189208984) * vh_0)));



    return nl_1 * arriving_0 * (diffuse_0 / 3.1415927410125732 * (1.0 - mix(0.039999999105930328, 1.0, grazing_0)) + mix(f0_0, vec3(ivec3(1)), vec3(grazing_0)) * stationLobe_0(roughness_1, nl_1, environmentSaturate_1(dot(n_0, eyeDir_0)), environmentSaturate_1(dot(n_0, h_0))) * (1.0 + f0_0 * (1.0 / (dfg_0.x + dfg_0.y) - 1.0)));
}

float stationInside_0(vec3 p_0)
{

    float _S3 = p_0.x;

    bool _S4;

    if(_S3 >= 3.7999999523162842)
    {

        _S4 = true;

    }
    else
    {

        _S4 = _S3 <= -5.6999998092651367;

    }

    if(_S4)
    {

        _S4 = true;

    }
    else
    {

        _S4 = (p_0.z) >= -12.0;

    }

    if(_S4)
    {

        _S4 = true;

    }
    else
    {

        _S4 = (p_0.z) <= -38.5;

    }

    if(_S4)
    {

        _S4 = true;

    }
    else
    {

        _S4 = (p_0.y) >= -0.69999998807907104;

    }

    if(_S4)
    {

        return 0.0;
    }

    float _S5 = p_0.y;
    return max(smoothstep(1.2000000476837158, 3.0, - _S5), max(1.0 - smoothstep(-21.0, -19.399999618530273, p_0.z), step(1.1000000238418579, abs(_S3))) * step(_S5, -1.7000000476837158));
}

float stationFalloff_0(float reach_0, vec3 offset_0)
{

    float d2_0 = dot(offset_0, offset_0);
    float share_0 = d2_0 / (reach_0 * reach_0);
    float window_0 = environmentSaturate_1(1.0 - share_0 * share_0);
    return window_0 * window_0 / max(d2_0, 0.019999999552965164);
}

vec2 stationPanorama_0(vec3 ray_0, vec3 sun_2, bool summer_0)
{

    float elevation_0 = asin(clamp(ray_0.y, -1.0, 1.0));
    float azimuth_0 = (atan((ray_0.z),(ray_0.x))) - (atan((sun_2.z),(sun_2.x)));
    float height_1 = asin(sun_2.y);

    float lift_0;
    if(summer_0)
    {

        lift_0 = 0.0;

    }
    else
    {

        lift_0 = (height_1 - 0.039900001138448715) * (1.0 - smoothstep(height_1, 1.5499999523162842, elevation_0));

    }

    float _S6;
    if(summer_0)
    {

        _S6 = 0.59500002861022949;

    }
    else
    {

        _S6 = 0.60034000873565674;

    }

    return vec2(_S6 + azimuth_0 / 6.2831854820251465, 0.5 + (elevation_0 - lift_0) / 3.1415927410125732);
}

vec3 stationSky_0(vec3 ray_1, vec3 sun_3, vec3 radiance_0, bool summer_1)
{

    float d_1 = distance(ray_1, sun_3);
    if(summer_1)
    {

        float _S7 = radiance_0.z;



        return min(mix(mix(vec3(0.097000002861022949, 0.40999999642372131, 1.0399999618530273), vec3(0.012000000104308128, 0.14599999785423279, 0.68999999761581421), vec3(smoothstep(0.019999999552965164, 0.75, ray_1.y))) * (0.67000001668930054 + min(2.0, _S7) * 1.3400000333786011), radiance_0 * vec3(1.8300000429153442, 2.0199999809265137, 2.2599999904632568), vec3(smoothstep(0.46000000834465027, 0.93000000715255737, radiance_0.x / max(0.0010000000474974513, _S7)))) + vec3(1.0, 0.93999999761581421, 0.81999999284744263) * (0.0060000000521540642 / (d_1 * d_1 + 0.0020000000949949026) + (1.0 - smoothstep(0.004999999888241291, 0.0080000003799796104, d_1)) * 35.0), vec3(42.0));
    }

    float _S8 = ray_1.y;


    return mix(mix(vec3(0.88999998569488525, 0.48500001430511475, 0.23199999332427979), vec3(0.27000001072883606, 0.50999999046325684, 0.85000002384185791), vec3(smoothstep(0.014999999664723873, 0.51999998092651367, _S8))), mix(vec3(0.18999999761581421, 0.40000000596046448, 0.77999997138977051), radiance_0 * vec3(0.37999999523162842, 0.46000000834465027, 0.64999997615814209), vec3(0.70999997854232788)), vec3(smoothstep(0.23000000417232513, 0.56999999284744263, _S8))) + vec3(1.0, 0.46500000357627869, 0.090999998152256012) * (0.046999998390674591 / (d_1 * d_1 + 0.014000000432133675) + (1.0 - smoothstep(0.0070000002160668373, 0.008999999612569809, d_1)) * 38.0) + vec3(1.0, 0.52999997138977051, 0.18999999761581421) * min(vec3(0.52999997138977051), radiance_0 * 0.048999998718500137) * exp(d_1 * -2.9000000953674316);
}

vec3 stationAgx_0(vec3 light_0)
{

    vec3 x_2 = environmentSaturate_0((log2(max(light_0.x * vec3(0.84247905015945435, 0.042328242212533951, 0.042375653982162476) + light_0.y * vec3(0.078433603048324585, 0.87846863269805908, 0.078433603048324585) + light_0.z * vec3(0.079223744571208954, 0.079166129231452942, 0.87914299964904785), vec3(1.00000001335143196e-10))) + 12.473930358886719) / 16.5);
    vec3 x2_0 = x_2 * x_2;

    vec3 x4_0 = x2_0 * x2_0;

    vec3 ink_0 = pow(environmentSaturate_0(15.5 * x4_0 * x2_0 - 40.139999389648438 * x4_0 * x_2 + 31.959999084472656 * x4_0 - 6.8680000305175781 * x2_0 * x_2 + 0.42980000376701355 * x2_0 + 0.11909999698400497 * x_2 - 0.0023199999704957008), vec3(1.3600000143051147));

    vec3 _S9 = max(mix(vec3(dot(ink_0, vec3(0.2125999927520752, 0.71520000696182251, 0.072200000286102295))), ink_0, vec3(1.2999999523162842)), vec3(0.0));


    return pow(environmentSaturate_0(_S9.x * vec3(1.1968790292739868, -0.052896853536367416, -0.052971635013818741) + _S9.y * vec3(-0.098020881414413452, 1.1519031524658203, -0.098043449223041534) + _S9.z * vec3(-0.099029742181301117, -0.098961174488067627, 1.151073694229126)), vec3(2.2000000476837158));
}

vec4 stationGrade_0(vec3 color_0, float edge_0, bool summer_2)
{

    float exposure_0;
    if(summer_2)
    {

        exposure_0 = 1.9500000476837158;

    }
    else
    {

        exposure_0 = 1.8200000524520874;

    }
    vec3 _S10 = color_0 * exposure_0;

    if(summer_2)
    {

        exposure_0 = 0.10899999737739563;

    }
    else
    {

        exposure_0 = 0.20399999618530273;

    }

    vec3 tone_0 = stationAgx_0(_S10 * (1.0 - exposure_0 * edge_0));
    float luma_0 = dot(tone_0, vec3(0.23000000417232513, 0.68999999761581421, 0.079999998211860657));
    vec3 _S11 = vec3(luma_0);

    if(summer_2)
    {

        exposure_0 = 1.0859999656677246;

    }
    else
    {

        exposure_0 = 0.86799997091293335;

    }

    vec3 tone_1 = mix(_S11, tone_0, vec3(exposure_0));

    vec3 tone_2;
    if(summer_2)
    {

        tone_2 = tone_1 * mix(vec3(0.77999997138977051, 0.99599999189376831, 1.1699999570846558), vec3(1.0140000581741333, 1.0049999952316284, 0.9779999852180481), vec3(smoothstep(0.029999999329447746, 0.55000001192092896, luma_0)));

    }
    else
    {

        tone_2 = tone_1;

    }

    vec3 _S12;
    if(summer_2)
    {

        _S12 = vec3(0.0074999998323619366, 0.017999999225139618, 0.02500000037252903);

    }
    else
    {

        _S12 = vec3(0.001500000013038516, 0.0060000000521540642, 0.012000000104308128);

    }
    return vec4(max(tone_2 + _S12 * (1.0 - smoothstep(0.0, 0.31999999284744263, luma_0)), vec3(0.0)), luma_0);
}
