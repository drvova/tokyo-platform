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

vec2 stationTrainRange_0(vec3 p_0, vec3 sun_1, float nose_0)
{

    vec3 a_0 = (vec3(-7.4200000762939453, -0.37000000476837158, nose_0 - 240.0) - p_0) / sun_1;
    vec3 b_0 = (vec3(-4.559999942779541, 2.7200000286102295, nose_0) - p_0) / sun_1;
    vec3 _S2 = min(a_0, b_0);

    vec3 _S3 = max(a_0, b_0);
    return vec2(max(_S2.x, max(_S2.y, _S2.z)), min(_S3.x, min(_S3.y, _S3.z)));
}

float stationTrainShadow_0(vec3 p_1, vec3 sun_2, float nose_1)
{

    vec2 interval_0 = stationTrainRange_0(p_1, sun_2, nose_1);

    return 1.0 - smoothstep(0.0, 0.1379999965429306, interval_0.y - max(0.0, interval_0.x));
}

float stationLobe_0(float roughness_0, float nl_0, float nv_0, float nh_0)
{

    float alpha_0 = roughness_0 * roughness_0;
    float a2_0 = alpha_0 * alpha_0;
    float _S4 = 1.0 - a2_0;
    float d_0 = 1.0 - nh_0 * nh_0 * _S4;
    return 0.5 / max(nl_0 * sqrt(a2_0 + _S4 * nv_0 * nv_0) + nv_0 * sqrt(a2_0 + _S4 * nl_0 * nl_0), 9.99999997475242708e-07) * a2_0 / (d_0 * d_0 * 3.1415927410125732);
}

vec3 stationDirect_0(vec3 n_0, vec3 eyeDir_0, vec3 sun_3, vec3 arriving_0, vec3 diffuse_0, vec3 f0_0, float roughness_1, vec2 dfg_0)
{

    float nl_1 = environmentSaturate_1(dot(n_0, sun_3));
    vec3 h_0 = normalize(sun_3 + eyeDir_0);
    float vh_0 = environmentSaturate_1(dot(eyeDir_0, h_0));
    float grazing_0 = (exp2(((-5.5547299385070801 * vh_0 - 6.9831600189208984) * vh_0)));



    return nl_1 * arriving_0 * (diffuse_0 / 3.1415927410125732 * (1.0 - mix(0.039999999105930328, 1.0, grazing_0)) + mix(f0_0, vec3(ivec3(1)), vec3(grazing_0)) * stationLobe_0(roughness_1, nl_1, environmentSaturate_1(dot(n_0, eyeDir_0)), environmentSaturate_1(dot(n_0, h_0))) * (1.0 + f0_0 * (1.0 / (dfg_0.x + dfg_0.y) - 1.0)));
}

vec3 stationProbeCell_0(vec3 p_2, vec3 n_1)
{

    const vec3 count_0 = vec3(32.0, 12.0, 224.0);

    return (clamp((p_2 + n_1 * 0.18500000238418579 - vec3(-7.75, -0.75, -55.75)) / 0.5, vec3(0.0), count_0 - 1.0) + 0.5) / count_0;
}

vec3 stationProbeFace_0(vec3 n_2)
{

    return vec3(1.0, 3.0, 5.0) - step(vec3(ivec3(0)), n_2);
}

float stationRoom_0(vec3 p_3)
{

    float _S5 = p_3.x;

    bool _S6;

    if((abs(_S5)) > 1.1000000238418579)
    {

        _S6 = (p_3.z) > -21.120000839233398;

    }
    else
    {

        _S6 = false;

    }

    float _S7;

    if(_S6)
    {

        _S7 = float((int(sign((_S5)))));

    }
    else
    {

        _S7 = 0.0;

    }

    return _S7;
}

float stationInside_0(vec3 p_4)
{

    float _S8 = p_4.x;

    bool _S9;

    if(_S8 >= 3.7999999523162842)
    {

        _S9 = true;

    }
    else
    {

        _S9 = _S8 <= -5.6999998092651367;

    }

    if(_S9)
    {

        _S9 = true;

    }
    else
    {

        _S9 = (p_4.z) >= -12.0;

    }

    if(_S9)
    {

        _S9 = true;

    }
    else
    {

        _S9 = (p_4.z) <= -38.5;

    }

    if(_S9)
    {

        _S9 = true;

    }
    else
    {

        _S9 = (p_4.y) >= -0.69999998807907104;

    }

    if(_S9)
    {

        return 0.0;
    }

    float _S10 = p_4.y;
    return max(smoothstep(1.2000000476837158, 3.0, - _S10), max(1.0 - smoothstep(-21.0, -19.399999618530273, p_4.z), step(1.1000000238418579, abs(_S8))) * step(_S10, -1.7000000476837158));
}

vec4 stationAmbient_0(vec3 p_5, vec3 n_3, bool summer_0)
{

    float _S11 = p_5.z;
    float _S12 = p_5.y;

    float outside_0 = smoothstep(6.4000000953674316, 8.0, abs(p_5.x)) + smoothstep(51.0, 56.0, abs(_S11)) + smoothstep(3.9000000953674316, 5.0, _S12) + smoothstep(0.30000001192092896, 1.7999999523162842, - _S12);

    vec3 _S13 = vec3(n_3.y * 0.5 + 0.5);

    vec3 sky_0 = mix(vec3(0.125, 0.097999997437000275, 0.082000002264976501), vec3(0.47999998927116394, 0.56999999284744263, 0.73000001907348633), _S13);
    vec3 _S14 = mix(vec3(0.20000000298023224, 0.18999999761581421, 0.17000000178813934), vec3(0.17000000178813934, 0.17000000178813934, 0.15999999642372131), _S13);

    vec3 bounced_0;
    if(summer_0)
    {

        float foot_0;
        if((stationRoom_0(p_5)) != 0.0)
        {

            foot_0 = 3.0 + _S11 + 21.120000839233398;

        }
        else
        {

            foot_0 = max(-19.5 - _S11, 0.0);

        }

        bounced_0 = vec3(0.05000000074505806, 0.068000003695487976, 0.065999999642372131) + vec3(0.10999999940395355, 0.15000000596046448, 0.14000000059604645) * exp(- min(foot_0, abs(_S11 + 35.799999237060547)) * 0.30000001192092896);

    }
    else
    {

        bounced_0 = _S14;

    }

    return vec4(mix(sky_0, bounced_0, vec3(stationInside_0(p_5))), environmentSaturate_1(outside_0));
}

vec3 stationProbe_0(vec4 sky_1, vec3 n_4, vec3 x_2, vec3 y_0, vec3 z_0)
{

    vec3 w_0 = n_4 * n_4;
    return mix(x_2 * w_0.x + y_0 * w_0.y + z_0 * w_0.z, sky_1.xyz, vec3(sky_1.w));
}

vec3 stationLampColor_0(vec3 color_0, bool summer_1, float day_0)
{

    vec3 _S15;
    if(summer_1)
    {

        _S15 = color_0 * vec3(0.75, 1.25, 1.5499999523162842) * day_0;

    }
    else
    {

        _S15 = color_0;

    }

    return _S15;
}

float stationFalloff_0(float reach_0, vec3 offset_0)
{

    float d2_0 = dot(offset_0, offset_0);
    float share_0 = d2_0 / (reach_0 * reach_0);
    float window_0 = environmentSaturate_1(1.0 - share_0 * share_0);
    return window_0 * window_0 / max(d2_0, 0.019999999552965164);
}

float stationPassage_0(vec3 start_0, vec3 p_6)
{

    float a_1 = stationRoom_0(start_0);

    float b_1 = stationRoom_0(p_6);
    if(a_1 == b_1)
    {

        return 1.0;
    }

    bool nextDoor_0;
    if((a_1 * b_1) == 0.0)
    {

        nextDoor_0 = (abs(p_6.x)) > 1.1000000238418579;

    }
    else
    {

        nextDoor_0 = false;

    }

    if(nextDoor_0)
    {

        if(b_1 != 0.0)
        {

            nextDoor_0 = true;

        }
        else
        {

            nextDoor_0 = (a_1 * p_6.x) > 0.0;

        }

    }
    else
    {

        nextDoor_0 = false;

    }

    float _S16;
    if(nextDoor_0)
    {

        _S16 = 0.69999998807907104 * (1.0 - smoothstep(0.0, 1.6000000238418579, abs(p_6.z + 21.120000839233398)));

    }
    else
    {

        _S16 = 0.0;

    }

    return _S16;
}

vec3 stationLamp_0(vec3 p_7, vec3 n_5, float wrap_0, vec4 start_1, vec4 end_0, vec3 color_1, bool summer_2)
{

    vec3 _S17 = start_1.xyz;

    vec3 line_0 = end_0.xyz - _S17;
    vec3 offset_1 = _S17 + line_0 * environmentSaturate_1(dot(p_7 - _S17, line_0) / max(dot(line_0, line_0), 9.9999997473787516e-06)) - p_7;

    return stationLampColor_0(color_1, summer_2, end_0.w) * environmentSaturate_1(mix(dot(normalize(offset_1), n_5), 1.0, wrap_0)) * stationFalloff_0(start_1.w, offset_1) * stationPassage_0(_S17, p_7);
}

vec3 stationLampShine_0(vec3 p_8, vec3 n_6, vec3 v_0, vec3 f0_1, float rough_0, vec4 start_2, vec4 end_1, vec3 color_2, bool summer_3)
{

    vec3 mirrored_0 = reflect(- v_0, n_6);
    vec3 _S18 = start_2.xyz;

    vec3 a_2 = _S18 - p_8;

    vec3 line_1 = end_1.xyz - _S18;
    float ahead_0 = dot(mirrored_0, line_1);

    vec3 offset_2 = a_2 + line_1 * environmentSaturate_1((dot(mirrored_0, a_2) * ahead_0 - dot(a_2, line_1)) / max(dot(line_1, line_1) - ahead_0 * ahead_0, 9.9999997473787516e-05));
    vec3 toward_0 = normalize(offset_2);
    float nl_2 = dot(n_6, toward_0);
    if(nl_2 <= 0.0)
    {

        return vec3(ivec3(0));
    }

    float alpha_1 = rough_0 * rough_0;

    vec3 h_1 = normalize(toward_0 + v_0);


    return stationLampColor_0(color_2, summer_3, end_1.w) * (f0_1 + (1.0 - f0_1) * pow(1.0 - environmentSaturate_1(dot(v_0, h_1)), 5.0)) * (3.1415927410125732 * nl_2 * stationLobe_0(rough_0, nl_2, max(dot(n_6, v_0), 0.0010000000474974513), environmentSaturate_1(dot(n_6, h_1))) * (alpha_1 / environmentSaturate_1(alpha_1 + length(line_1) / (3.0 * max(length(offset_2), 9.9999997473787516e-05)))) * stationFalloff_0(start_2.w, offset_2) * stationPassage_0(_S18, p_8));
}

float stationLocalShine_0(vec3 p_9, float rough_1)
{

    bool _S19;
    if((abs(p_9.x)) > 7.5999999046325684)
    {

        _S19 = true;

    }
    else
    {

        _S19 = (abs(p_9.z)) > 55.5;

    }

    if(_S19)
    {

        _S19 = true;

    }
    else
    {

        _S19 = (p_9.y) > 4.4000000953674316;

    }

    if(_S19)
    {

        _S19 = true;

    }
    else
    {

        _S19 = (p_9.y) < -0.89999997615814209;

    }

    if(_S19)
    {

        _S19 = true;

    }
    else
    {

        _S19 = rough_1 <= 0.11999999731779099;

    }

    float _S20;

    if(_S19)
    {

        _S20 = 0.0;

    }
    else
    {

        _S20 = 1.0;

    }

    return _S20;
}

vec3 stationEclipse_0(vec3 p_10, vec3 n_7, vec3 color_3, vec3 key_0, vec3 bounce_0, vec3 eclipse_1)
{

    float t_0 = eclipse_1.x;
    vec3 full_0 = bounce_0 + key_0;
    if(t_0 < 0.0)
    {

        return full_0;
    }
    float _S21 = p_10.z;

    float delay_0 = clamp((_S21 - eclipse_1.z) * 0.020999999716877937, -0.52999997138977051, 0.61000001430511475);

    float corona_0 = eclipse_1.y;

    vec3 straight_0 = vec3(float((int(sign((p_10.x))))) * 2.9700000286102295, 3.2000000476837158, floor((_S21 - 4.0) / 12.0) * 12.0 + 10.0) - p_10;
    float _S22 = straight_0.z;

    vec3 offset_3 = vec3(straight_0.xy, float((int(sign((_S22))))) * max(0.0, abs(_S22) - 1.2799999713897705));



    return mix(full_0, bounce_0 * vec3(0.035999998450279236, 0.11900000274181366, 0.210999995470047) * (0.52999997138977051 + corona_0 * 0.62000000476837158) + key_0 * (vec3(0.25999999046325684, 0.087999999523162842, 0.028000000864267349) * corona_0 * (1.0 + sin(t_0 * 3.0399999618530273 + _S21 * 0.23000000417232513) * 0.071000002324581146) + vec3(0.012000000104308128, 0.035000000149011612, 0.057999998331069946)) + vec3(0.057000000029802322, 0.23800000548362732, 0.38499999046325684) * max(0.0, dot(normalize(offset_3 + 9.9999997473787516e-05), n_7)) * color_3 * corona_0 / (1.0 + dot(offset_3, offset_3) * 0.15000000596046448), vec3(smoothstep(0.46000000834465027, 1.0, t_0 - delay_0) * (1.0 - smoothstep(12.25, 12.710000038146973, t_0 + delay_0 * 0.46000000834465027)))) + (exp(abs(t_0 - 2.2599999904632568 - delay_0 * 0.75) * -9.0) + exp(abs(t_0 - 12.25 - delay_0 * 0.38999998569488525) * -7.0) * 0.8399999737739563) * (key_0 * vec3(1.3999999761581421, 0.95999997854232788, 0.72000002861022949) + color_3 * vec3(0.62999999523162842, 0.44999998807907104, 0.25999999046325684));
}

vec3 stationElectricity_0(vec3 position_0, vec3 eclipse_2)
{

    float t_1 = eclipse_2.x;
    if(t_1 < 0.0)
    {

        return vec3(ivec3(1));
    }
    float _S23 = position_0.z;

    float delay_1 = clamp((_S23 - eclipse_2.z) * 0.020999999716877937, -0.52999997138977051, 0.61000001430511475);
    float outage_0 = smoothstep(0.51999998092651367, 0.59600001573562622, t_1 - delay_1) * (1.0 - smoothstep(12.529999732971191, 12.630000114440918, t_1 + delay_1 * 0.77999997138977051));

    float _S24 = position_0.y;

    vec3 _S25 = vec3(ivec3(1));

    return mix(_S25, vec3(0.061000000685453415, 0.11800000071525574, 0.18000000715255737), vec3(outage_0)) * mix(_S25, mix(vec3(0.045000001788139343), vec3(1.1000000238418579, 2.7699999809265137, 3.2100000381469727), vec3(step(1.5, fract(floor(_S23 * 0.25) / 3.0) * 3.0) * eclipse_2.y)), vec3(outage_0 * (step(3.1400001049041748, _S24) * step(_S24, 3.25))));
}

vec3 stationLeaving_0(vec3 p_11, vec3 n_8, vec3 color_4, vec3 key_1, vec3 bounce_1, vec3 emission_1, vec3 eclipse_3, vec4 air_0, vec3 fog_0, vec3 glow_0)
{

    return mix(fog_0 + glow_0 * air_0.w, stationEclipse_0(p_11, n_8, color_4, key_1, bounce_1, eclipse_3) + emission_1 * stationElectricity_0(p_11, eclipse_3), air_0.xyz);
}

vec2 stationPanorama_0(vec3 ray_0, vec3 sun_4, bool summer_4)
{

    float elevation_0 = asin(clamp(ray_0.y, -1.0, 1.0));
    float azimuth_0 = (atan((ray_0.z),(ray_0.x))) - (atan((sun_4.z),(sun_4.x)));
    float height_1 = asin(sun_4.y);

    float lift_0;
    if(summer_4)
    {

        lift_0 = 0.0;

    }
    else
    {

        lift_0 = (height_1 - 0.039900001138448715) * (1.0 - smoothstep(height_1, 1.5499999523162842, elevation_0));

    }

    float _S26;
    if(summer_4)
    {

        _S26 = 0.59500002861022949;

    }
    else
    {

        _S26 = 0.60034000873565674;

    }

    return vec2(_S26 + azimuth_0 / 6.2831854820251465, 0.5 + (elevation_0 - lift_0) / 3.1415927410125732);
}

vec3 stationSky_0(vec3 ray_1, vec3 sun_5, vec3 radiance_0, bool summer_5)
{

    float d_1 = distance(ray_1, sun_5);
    if(summer_5)
    {

        float _S27 = radiance_0.z;



        return min(mix(mix(vec3(0.097000002861022949, 0.40999999642372131, 1.0399999618530273), vec3(0.012000000104308128, 0.14599999785423279, 0.68999999761581421), vec3(smoothstep(0.019999999552965164, 0.75, ray_1.y))) * (0.67000001668930054 + min(2.0, _S27) * 1.3400000333786011), radiance_0 * vec3(1.8300000429153442, 2.0199999809265137, 2.2599999904632568), vec3(smoothstep(0.46000000834465027, 0.93000000715255737, radiance_0.x / max(0.0010000000474974513, _S27)))) + vec3(1.0, 0.93999999761581421, 0.81999999284744263) * (0.0060000000521540642 / (d_1 * d_1 + 0.0020000000949949026) + (1.0 - smoothstep(0.004999999888241291, 0.0080000003799796104, d_1)) * 35.0), vec3(42.0));
    }

    float _S28 = ray_1.y;


    return mix(mix(vec3(0.88999998569488525, 0.48500001430511475, 0.23199999332427979), vec3(0.27000001072883606, 0.50999999046325684, 0.85000002384185791), vec3(smoothstep(0.014999999664723873, 0.51999998092651367, _S28))), mix(vec3(0.18999999761581421, 0.40000000596046448, 0.77999997138977051), radiance_0 * vec3(0.37999999523162842, 0.46000000834465027, 0.64999997615814209), vec3(0.70999997854232788)), vec3(smoothstep(0.23000000417232513, 0.56999999284744263, _S28))) + vec3(1.0, 0.46500000357627869, 0.090999998152256012) * (0.046999998390674591 / (d_1 * d_1 + 0.014000000432133675) + (1.0 - smoothstep(0.0070000002160668373, 0.008999999612569809, d_1)) * 38.0) + vec3(1.0, 0.52999997138977051, 0.18999999761581421) * min(vec3(0.52999997138977051), radiance_0 * 0.048999998718500137) * exp(d_1 * -2.9000000953674316);
}

vec4 stationLens_0(vec2 lens_0, vec2 sunPlace_1, float aspect_1, float seconds_0, float disk_0)
{

    vec2 place_0 = lens_0 * (0.93500000238418579 + dot(lens_0, lens_0) * 0.032000001519918442) * 0.5 + 0.5;
    if(seconds_0 <= 0.0)
    {

        return vec4(place_0, 0.0, 0.0);
    }

    float since_0 = seconds_0 - 2.0499999523162842;

    float age_0;
    if(since_0 > 6.0)
    {

        age_0 = seconds_0 - 12.25;

    }
    else
    {

        age_0 = since_0;

    }
    vec2 radial_0 = place_0 - sunPlace_1;

    float flash_0 = smoothstep(-0.15999999642372131, 0.012000000104308128, age_0) * exp(max(0.0, age_0) * -6.8000001907348633);
    float shell_0 = exp(- abs((length(radial_0 * vec2(aspect_1, 1.0)) - age_0 * 2.7599999904632568) * 11.0)) * smoothstep(-0.039999999105930328, 0.059999998658895493, age_0) * (1.0 - smoothstep(0.27000001072883606, 0.81999999284744263, age_0));

    return vec4(place_0 + (radial_0 * shell_0 * 0.024000000208616257 + lens_0 * flash_0 * 0.010999999940395355 - lens_0 * disk_0 * 0.0080000003799796104), flash_0, shell_0);
}

float stationDepthWeight_0(float stored_0, float away_1, vec2 share_1, float nearest_0, float softness_0, float sharpness_0)
{

    float gap_0 = abs(stored_0 - away_1) / max(away_1, nearest_0);
    return share_1.x * share_1.y / (softness_0 + gap_0 * gap_0 * sharpness_0);
}

vec3 stationFilmLight_0(vec3 glow_1, vec3 air_1, vec3 glare_1, bool summer_6, float night_0, float disk_1, float flash_1, vec3 ray_2, vec3 sun_6)
{
    float hole_0 = night_0 * (1.0 - smoothstep(0.098999999463558197, 0.14300000667572021, length(ray_2 - normalize(sun_6 + vec3(0.041000001132488251, 0.061000000685453415, 0.029999999329447746) * disk_1)) / max(0.0010000000474974513, disk_1)));

    float _S29;
    if(summer_6)
    {

        _S29 = 0.81999999284744263;

    }
    else
    {

        _S29 = 1.0;

    }

    vec3 shafts_1 = mix(vec3(_S29), vec3(0.41999998688697815, 0.17000000178813934, 0.074000000953674316) * disk_1, vec3(night_0));
    if(summer_6)
    {

        _S29 = 0.063000001013278961;

    }
    else
    {

        _S29 = 0.10499999672174454;

    }

    vec3 scattered_0 = glow_1 * (_S29 + night_0 * 0.046000000089406967) + air_1 * shafts_1;

    vec3 _S30;
    if(summer_6)
    {

        _S30 = vec3(0.70999997854232788, 1.2599999904632568, 2.0999999046325684);

    }
    else
    {

        _S30 = vec3(ivec3(1));

    }
    return (1.0 - hole_0 * 0.93999999761581421) * scattered_0 + glare_1 * _S30 * (1.0 - night_0) + vec3(0.18999999761581421, 0.15399999916553497, 0.10199999809265137) * flash_1;
}

vec3 stationAgx_0(vec3 light_0)
{

    vec3 x_3 = environmentSaturate_0((log2(max(light_0.x * vec3(0.84247905015945435, 0.042328242212533951, 0.042375653982162476) + light_0.y * vec3(0.078433603048324585, 0.87846863269805908, 0.078433603048324585) + light_0.z * vec3(0.079223744571208954, 0.079166129231452942, 0.87914299964904785), vec3(1.00000001335143196e-10))) + 12.473930358886719) / 16.5);
    vec3 x2_0 = x_3 * x_3;

    vec3 x4_0 = x2_0 * x2_0;

    vec3 ink_0 = pow(environmentSaturate_0(15.5 * x4_0 * x2_0 - 40.139999389648438 * x4_0 * x_3 + 31.959999084472656 * x4_0 - 6.8680000305175781 * x2_0 * x_3 + 0.42980000376701355 * x2_0 + 0.11909999698400497 * x_3 - 0.0023199999704957008), vec3(1.3600000143051147));

    vec3 _S31 = max(mix(vec3(dot(ink_0, vec3(0.2125999927520752, 0.71520000696182251, 0.072200000286102295))), ink_0, vec3(1.2999999523162842)), vec3(0.0));


    return pow(environmentSaturate_0(_S31.x * vec3(1.1968790292739868, -0.052896853536367416, -0.052971635013818741) + _S31.y * vec3(-0.098020881414413452, 1.1519031524658203, -0.098043449223041534) + _S31.z * vec3(-0.099029742181301117, -0.098961174488067627, 1.151073694229126)), vec3(2.2000000476837158));
}

vec4 stationGrade_0(vec3 color_5, float edge_0, bool summer_7)
{

    float exposure_0;
    if(summer_7)
    {

        exposure_0 = 1.9500000476837158;

    }
    else
    {

        exposure_0 = 1.8200000524520874;

    }
    vec3 _S32 = color_5 * exposure_0;

    if(summer_7)
    {

        exposure_0 = 0.10899999737739563;

    }
    else
    {

        exposure_0 = 0.20399999618530273;

    }

    vec3 tone_0 = stationAgx_0(_S32 * (1.0 - exposure_0 * edge_0));
    float luma_0 = dot(tone_0, vec3(0.23000000417232513, 0.68999999761581421, 0.079999998211860657));
    vec3 _S33 = vec3(luma_0);

    if(summer_7)
    {

        exposure_0 = 1.0859999656677246;

    }
    else
    {

        exposure_0 = 0.86799997091293335;

    }

    vec3 tone_1 = mix(_S33, tone_0, vec3(exposure_0));

    vec3 tone_2;
    if(summer_7)
    {

        tone_2 = tone_1 * mix(vec3(0.77999997138977051, 0.99599999189376831, 1.1699999570846558), vec3(1.0140000581741333, 1.0049999952316284, 0.9779999852180481), vec3(smoothstep(0.029999999329447746, 0.55000001192092896, luma_0)));

    }
    else
    {

        tone_2 = tone_1;

    }

    vec3 _S34;
    if(summer_7)
    {

        _S34 = vec3(0.0074999998323619366, 0.017999999225139618, 0.02500000037252903);

    }
    else
    {

        _S34 = vec3(0.001500000013038516, 0.0060000000521540642, 0.012000000104308128);

    }
    return vec4(max(tone_2 + _S34 * (1.0 - smoothstep(0.0, 0.31999999284744263, luma_0)), vec3(0.0)), luma_0);
}

vec4 stationDevelop_0(vec3 color_6, vec3 glow_2, vec3 air_2, vec3 glare_2, bool summer_8, float night_1, float disk_2, float flash_2, vec3 ray_3, vec3 sun_7, float metered_0, float edge_1)
{

    return stationGrade_0((color_6 + stationFilmLight_0(glow_2, air_2, glare_2, summer_8, night_1, disk_2, flash_2, ray_3, sun_7)) * metered_0, edge_1, summer_8);
}

vec3 stationEncode_0(vec3 light_1)
{

    return mix(light_1 * 12.920000076293945, pow(max(light_1, vec3(0.0)), vec3(0.41666001081466675)) * 1.0549999475479126 - 0.054999999701976776, step(vec3(0.0031308000907301903), light_1));
}
