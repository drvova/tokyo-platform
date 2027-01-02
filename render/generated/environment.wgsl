fn stationAir_0( path_0 : vec3<f32>,  height_0 : f32,  sun_0 : vec3<f32>,  density_0 : f32,  fall_0 : f32) -> vec4<f32>
{
    var away_0 : f32 = length(path_0);
    var rise_0 : f32 = path_0.y * fall_0;
    var _S1 : f32;
    if(((abs(rise_0)) > 0.0010000000474974513f))
    {
        _S1 = (1.0f - exp(- rise_0)) / rise_0;
    }
    else
    {
        _S1 = 1.0f;
    }
    var depth_0 : f32 = density_0 * away_0;
    return vec4<f32>(exp(vec3<f32>((- depth_0 * depth_0 * (_S1 * exp(- max(height_0, -2.0f) * fall_0)))) * vec3<f32>(0.8399999737739563f, 1.0f, 1.2200000286102295f)), pow(0.14440000057220459f / (1.3844000101089478f - 1.2400000095367432f * (dot(path_0, sun_0) / max(away_0, 0.0010000000474974513f))), 1.5f));
}

fn stationTrainRange_0( p_0 : vec3<f32>,  sun_1 : vec3<f32>,  nose_0 : f32) -> vec2<f32>
{
    var a_0 : vec3<f32> = (vec3<f32>(-7.4200000762939453f, -0.37000000476837158f, nose_0 - 240.0f) - p_0) / sun_1;
    var b_0 : vec3<f32> = (vec3<f32>(-4.559999942779541f, 2.7200000286102295f, nose_0) - p_0) / sun_1;
    var _S2 : vec3<f32> = min(a_0, b_0);
    var _S3 : vec3<f32> = max(a_0, b_0);
    return vec2<f32>(max(_S2.x, max(_S2.y, _S2.z)), min(_S3.x, min(_S3.y, _S3.z)));
}

fn stationTrainShadow_0( p_1 : vec3<f32>,  sun_2 : vec3<f32>,  nose_1 : f32) -> f32
{
    var interval_0 : vec2<f32> = stationTrainRange_0(p_1, sun_2, nose_1);
    return 1.0f - smoothstep(0.0f, 0.1379999965429306f, interval_0.y - max(0.0f, interval_0.x));
}

fn stationLobe_0( roughness_0 : f32,  nl_0 : f32,  nv_0 : f32,  nh_0 : f32) -> f32
{
    var alpha_0 : f32 = roughness_0 * roughness_0;
    var a2_0 : f32 = alpha_0 * alpha_0;
    var _S4 : f32 = 1.0f - a2_0;
    var d_0 : f32 = 1.0f - nh_0 * nh_0 * _S4;
    return 0.5f / max(nl_0 * sqrt(a2_0 + _S4 * nv_0 * nv_0) + nv_0 * sqrt(a2_0 + _S4 * nl_0 * nl_0), 9.99999997475242708e-07f) * a2_0 / (d_0 * d_0 * 3.1415927410125732f);
}

fn stationDirect_0( n_0 : vec3<f32>,  eyeDir_0 : vec3<f32>,  sun_3 : vec3<f32>,  arriving_0 : vec3<f32>,  diffuse_0 : vec3<f32>,  f0_0 : vec3<f32>,  roughness_1 : f32,  dfg_0 : vec2<f32>) -> vec3<f32>
{
    var nl_1 : f32 = saturate(dot(n_0, sun_3));
    var h_0 : vec3<f32> = normalize(sun_3 + eyeDir_0);
    var vh_0 : f32 = saturate(dot(eyeDir_0, h_0));
    var grazing_0 : f32 = exp2((-5.5547299385070801f * vh_0 - 6.9831600189208984f) * vh_0);
    return vec3<f32>(nl_1) * arriving_0 * (diffuse_0 / vec3<f32>(3.1415927410125732f) * vec3<f32>((1.0f - mix(0.039999999105930328f, 1.0f, grazing_0))) + mix(f0_0, vec3<f32>(vec3<i32>(i32(1))), vec3<f32>(grazing_0)) * vec3<f32>(stationLobe_0(roughness_1, nl_1, saturate(dot(n_0, eyeDir_0)), saturate(dot(n_0, h_0)))) * (vec3<f32>(1.0f) + f0_0 * vec3<f32>((1.0f / (dfg_0.x + dfg_0.y) - 1.0f))));
}

fn stationProbeCell_0( p_2 : vec3<f32>,  n_1 : vec3<f32>) -> vec3<f32>
{
    const count_0 : vec3<f32> = vec3<f32>(32.0f, 12.0f, 224.0f);
    var _S5 : vec3<f32> = vec3<f32>(0.5f);
    return (clamp((p_2 + n_1 * vec3<f32>(0.18500000238418579f) - vec3<f32>(-7.75f, -0.75f, -55.75f)) / _S5, vec3<f32>(0.0f), count_0 - vec3<f32>(1.0f)) + _S5) / count_0;
}

fn stationProbeFace_0( n_2 : vec3<f32>) -> vec3<f32>
{
    return vec3<f32>(1.0f, 3.0f, 5.0f) - step(vec3<f32>(vec3<i32>(i32(0))), n_2);
}

fn stationRoom_0( p_3 : vec3<f32>) -> f32
{
    var _S6 : f32 = p_3.x;
    var _S7 : bool;
    if(((abs(_S6)) > 1.1000000238418579f))
    {
        _S7 = ((p_3.z) > -21.120000839233398f);
    }
    else
    {
        _S7 = false;
    }
    var _S8 : f32;
    if(_S7)
    {
        _S8 = f32((i32(sign((_S6)))));
    }
    else
    {
        _S8 = 0.0f;
    }
    return _S8;
}

fn stationInside_0( p_4 : vec3<f32>) -> f32
{
    var _S9 : f32 = p_4.x;
    var _S10 : bool;
    if((_S9 >= 3.7999999523162842f))
    {
        _S10 = true;
    }
    else
    {
        _S10 = (_S9 <= -5.6999998092651367f);
    }
    if(_S10)
    {
        _S10 = true;
    }
    else
    {
        _S10 = ((p_4.z) >= -12.0f);
    }
    if(_S10)
    {
        _S10 = true;
    }
    else
    {
        _S10 = ((p_4.z) <= -38.5f);
    }
    if(_S10)
    {
        _S10 = true;
    }
    else
    {
        _S10 = ((p_4.y) >= -0.69999998807907104f);
    }
    if(_S10)
    {
        return 0.0f;
    }
    var _S11 : f32 = p_4.y;
    return max(smoothstep(1.2000000476837158f, 3.0f, - _S11), max(1.0f - smoothstep(-21.0f, -19.399999618530273f, p_4.z), step(1.1000000238418579f, abs(_S9))) * step(_S11, -1.7000000476837158f));
}

fn stationAmbient_0( p_5 : vec3<f32>,  n_3 : vec3<f32>,  summer_0 : bool) -> vec4<f32>
{
    var _S12 : f32 = p_5.z;
    var _S13 : f32 = p_5.y;
    var outside_0 : f32 = smoothstep(6.4000000953674316f, 8.0f, abs(p_5.x)) + smoothstep(51.0f, 56.0f, abs(_S12)) + smoothstep(3.9000000953674316f, 5.0f, _S13) + smoothstep(0.30000001192092896f, 1.7999999523162842f, - _S13);
    var _S14 : vec3<f32> = vec3<f32>((n_3.y * 0.5f + 0.5f));
    var sky_0 : vec3<f32> = mix(vec3<f32>(0.125f, 0.097999997437000275f, 0.082000002264976501f), vec3<f32>(0.47999998927116394f, 0.56999999284744263f, 0.73000001907348633f), _S14);
    var _S15 : vec3<f32> = mix(vec3<f32>(0.20000000298023224f, 0.18999999761581421f, 0.17000000178813934f), vec3<f32>(0.17000000178813934f, 0.17000000178813934f, 0.15999999642372131f), _S14);
    var bounced_0 : vec3<f32>;
    if(summer_0)
    {
        var foot_0 : f32;
        if((stationRoom_0(p_5)) != 0.0f)
        {
            foot_0 = 3.0f + _S12 + 21.120000839233398f;
        }
        else
        {
            foot_0 = max(-19.5f - _S12, 0.0f);
        }
        bounced_0 = vec3<f32>(0.05000000074505806f, 0.068000003695487976f, 0.065999999642372131f) + vec3<f32>(0.10999999940395355f, 0.15000000596046448f, 0.14000000059604645f) * vec3<f32>(exp(- min(foot_0, abs(_S12 + 35.799999237060547f)) * 0.30000001192092896f));
    }
    else
    {
        bounced_0 = _S15;
    }
    return vec4<f32>(mix(sky_0, bounced_0, vec3<f32>(stationInside_0(p_5))), saturate(outside_0));
}

fn stationProbe_0( sky_1 : vec4<f32>,  n_4 : vec3<f32>,  x_0 : vec3<f32>,  y_0 : vec3<f32>,  z_0 : vec3<f32>) -> vec3<f32>
{
    var w_0 : vec3<f32> = n_4 * n_4;
    return mix(x_0 * vec3<f32>(w_0.x) + y_0 * vec3<f32>(w_0.y) + z_0 * vec3<f32>(w_0.z), sky_1.xyz, vec3<f32>(sky_1.w));
}

fn stationLampColor_0( color_0 : vec3<f32>,  summer_1 : bool,  day_0 : f32) -> vec3<f32>
{
    var _S16 : vec3<f32>;
    if(summer_1)
    {
        _S16 = color_0 * vec3<f32>(0.75f, 1.25f, 1.5499999523162842f) * vec3<f32>(day_0);
    }
    else
    {
        _S16 = color_0;
    }
    return _S16;
}

fn stationFalloff_0( reach_0 : f32,  offset_0 : vec3<f32>) -> f32
{
    var d2_0 : f32 = dot(offset_0, offset_0);
    var share_0 : f32 = d2_0 / (reach_0 * reach_0);
    var window_0 : f32 = saturate(1.0f - share_0 * share_0);
    return window_0 * window_0 / max(d2_0, 0.019999999552965164f);
}

fn stationPassage_0( start_0 : vec3<f32>,  p_6 : vec3<f32>) -> f32
{
    var a_1 : f32 = stationRoom_0(start_0);
    var b_1 : f32 = stationRoom_0(p_6);
    if(a_1 == b_1)
    {
        return 1.0f;
    }
    var nextDoor_0 : bool;
    if((a_1 * b_1) == 0.0f)
    {
        nextDoor_0 = ((abs(p_6.x)) > 1.1000000238418579f);
    }
    else
    {
        nextDoor_0 = false;
    }
    if(nextDoor_0)
    {
        if(b_1 != 0.0f)
        {
            nextDoor_0 = true;
        }
        else
        {
            nextDoor_0 = ((a_1 * p_6.x) > 0.0f);
        }
    }
    else
    {
        nextDoor_0 = false;
    }
    var _S17 : f32;
    if(nextDoor_0)
    {
        _S17 = 0.69999998807907104f * (1.0f - smoothstep(0.0f, 1.6000000238418579f, abs(p_6.z + 21.120000839233398f)));
    }
    else
    {
        _S17 = 0.0f;
    }
    return _S17;
}

fn stationLamp_0( p_7 : vec3<f32>,  n_5 : vec3<f32>,  wrap_0 : f32,  start_1 : vec4<f32>,  end_0 : vec4<f32>,  color_1 : vec3<f32>,  summer_2 : bool) -> vec3<f32>
{
    var _S18 : vec3<f32> = start_1.xyz;
    var line_0 : vec3<f32> = end_0.xyz - _S18;
    var offset_1 : vec3<f32> = _S18 + line_0 * vec3<f32>(saturate(dot(p_7 - _S18, line_0) / max(dot(line_0, line_0), 9.9999997473787516e-06f))) - p_7;
    return stationLampColor_0(color_1, summer_2, end_0.w) * vec3<f32>(saturate(mix(dot(normalize(offset_1), n_5), 1.0f, wrap_0))) * vec3<f32>(stationFalloff_0(start_1.w, offset_1)) * vec3<f32>(stationPassage_0(_S18, p_7));
}

fn stationLampShine_0( p_8 : vec3<f32>,  n_6 : vec3<f32>,  v_0 : vec3<f32>,  f0_1 : vec3<f32>,  rough_0 : f32,  start_2 : vec4<f32>,  end_1 : vec4<f32>,  color_2 : vec3<f32>,  summer_3 : bool) -> vec3<f32>
{
    var mirrored_0 : vec3<f32> = reflect(- v_0, n_6);
    var _S19 : vec3<f32> = start_2.xyz;
    var a_2 : vec3<f32> = _S19 - p_8;
    var line_1 : vec3<f32> = end_1.xyz - _S19;
    var ahead_0 : f32 = dot(mirrored_0, line_1);
    var offset_2 : vec3<f32> = a_2 + line_1 * vec3<f32>(saturate((dot(mirrored_0, a_2) * ahead_0 - dot(a_2, line_1)) / max(dot(line_1, line_1) - ahead_0 * ahead_0, 9.9999997473787516e-05f)));
    var toward_0 : vec3<f32> = normalize(offset_2);
    var nl_2 : f32 = dot(n_6, toward_0);
    if((nl_2 <= 0.0f))
    {
        return vec3<f32>(vec3<i32>(i32(0)));
    }
    var alpha_1 : f32 = rough_0 * rough_0;
    var h_1 : vec3<f32> = normalize(toward_0 + v_0);
    return stationLampColor_0(color_2, summer_3, end_1.w) * (f0_1 + (vec3<f32>(1.0f) - f0_1) * vec3<f32>(pow(1.0f - saturate(dot(v_0, h_1)), 5.0f))) * vec3<f32>((3.1415927410125732f * nl_2 * stationLobe_0(rough_0, nl_2, max(dot(n_6, v_0), 0.0010000000474974513f), saturate(dot(n_6, h_1))) * (alpha_1 / saturate(alpha_1 + length(line_1) / (3.0f * max(length(offset_2), 9.9999997473787516e-05f)))) * stationFalloff_0(start_2.w, offset_2) * stationPassage_0(_S19, p_8)));
}

fn stationLocalShine_0( p_9 : vec3<f32>,  rough_1 : f32) -> f32
{
    var _S20 : bool;
    if(((abs(p_9.x)) > 7.5999999046325684f))
    {
        _S20 = true;
    }
    else
    {
        _S20 = ((abs(p_9.z)) > 55.5f);
    }
    if(_S20)
    {
        _S20 = true;
    }
    else
    {
        _S20 = ((p_9.y) > 4.4000000953674316f);
    }
    if(_S20)
    {
        _S20 = true;
    }
    else
    {
        _S20 = ((p_9.y) < -0.89999997615814209f);
    }
    if(_S20)
    {
        _S20 = true;
    }
    else
    {
        _S20 = (rough_1 <= 0.11999999731779099f);
    }
    var _S21 : f32;
    if(_S20)
    {
        _S21 = 0.0f;
    }
    else
    {
        _S21 = 1.0f;
    }
    return _S21;
}

fn stationEclipse_0( p_10 : vec3<f32>,  n_7 : vec3<f32>,  color_3 : vec3<f32>,  key_0 : vec3<f32>,  bounce_0 : vec3<f32>,  eclipse_1 : vec3<f32>) -> vec3<f32>
{
    var t_0 : f32 = eclipse_1.x;
    var full_0 : vec3<f32> = bounce_0 + key_0;
    if((t_0 < 0.0f))
    {
        return full_0;
    }
    var _S22 : f32 = p_10.z;
    var delay_0 : f32 = clamp((_S22 - eclipse_1.z) * 0.020999999716877937f, -0.52999997138977051f, 0.61000001430511475f);
    var corona_0 : f32 = eclipse_1.y;
    var _S23 : vec3<f32> = vec3<f32>(corona_0);
    var straight_0 : vec3<f32> = vec3<f32>(f32((i32(sign((p_10.x))))) * 2.9700000286102295f, 3.2000000476837158f, floor((_S22 - 4.0f) / 12.0f) * 12.0f + 10.0f) - p_10;
    var _S24 : f32 = straight_0.z;
    var offset_3 : vec3<f32> = vec3<f32>(straight_0.xy, f32((i32(sign((_S24))))) * max(0.0f, abs(_S24) - 1.2799999713897705f));
    return mix(full_0, bounce_0 * vec3<f32>(0.035999998450279236f, 0.11900000274181366f, 0.210999995470047f) * vec3<f32>((0.52999997138977051f + corona_0 * 0.62000000476837158f)) + key_0 * (vec3<f32>(0.25999999046325684f, 0.087999999523162842f, 0.028000000864267349f) * _S23 * vec3<f32>((1.0f + sin(t_0 * 3.0399999618530273f + _S22 * 0.23000000417232513f) * 0.071000002324581146f)) + vec3<f32>(0.012000000104308128f, 0.035000000149011612f, 0.057999998331069946f)) + vec3<f32>(0.057000000029802322f, 0.23800000548362732f, 0.38499999046325684f) * vec3<f32>(max(0.0f, dot(normalize(offset_3 + vec3<f32>(9.9999997473787516e-05f)), n_7))) * color_3 * _S23 / vec3<f32>((1.0f + dot(offset_3, offset_3) * 0.15000000596046448f)), vec3<f32>((smoothstep(0.46000000834465027f, 1.0f, t_0 - delay_0) * (1.0f - smoothstep(12.25f, 12.710000038146973f, t_0 + delay_0 * 0.46000000834465027f))))) + vec3<f32>((exp(abs(t_0 - 2.2599999904632568f - delay_0 * 0.75f) * -9.0f) + exp(abs(t_0 - 12.25f - delay_0 * 0.38999998569488525f) * -7.0f) * 0.8399999737739563f)) * (key_0 * vec3<f32>(1.3999999761581421f, 0.95999997854232788f, 0.72000002861022949f) + color_3 * vec3<f32>(0.62999999523162842f, 0.44999998807907104f, 0.25999999046325684f));
}

fn stationElectricity_0( position_0 : vec3<f32>,  eclipse_2 : vec3<f32>) -> vec3<f32>
{
    var t_1 : f32 = eclipse_2.x;
    if((t_1 < 0.0f))
    {
        return vec3<f32>(vec3<i32>(i32(1)));
    }
    var _S25 : f32 = position_0.z;
    var delay_1 : f32 = clamp((_S25 - eclipse_2.z) * 0.020999999716877937f, -0.52999997138977051f, 0.61000001430511475f);
    var outage_0 : f32 = smoothstep(0.51999998092651367f, 0.59600001573562622f, t_1 - delay_1) * (1.0f - smoothstep(12.529999732971191f, 12.630000114440918f, t_1 + delay_1 * 0.77999997138977051f));
    var _S26 : f32 = position_0.y;
    var _S27 : vec3<f32> = vec3<f32>(vec3<i32>(i32(1)));
    return mix(_S27, vec3<f32>(0.061000000685453415f, 0.11800000071525574f, 0.18000000715255737f), vec3<f32>(outage_0)) * mix(_S27, mix(vec3<f32>(0.045000001788139343f), vec3<f32>(1.1000000238418579f, 2.7699999809265137f, 3.2100000381469727f), vec3<f32>((step(1.5f, fract(floor(_S25 * 0.25f) / 3.0f) * 3.0f) * eclipse_2.y))), vec3<f32>((outage_0 * (step(3.1400001049041748f, _S26) * step(_S26, 3.25f)))));
}

fn stationLeaving_0( p_11 : vec3<f32>,  n_8 : vec3<f32>,  color_4 : vec3<f32>,  key_1 : vec3<f32>,  bounce_1 : vec3<f32>,  emission_1 : vec3<f32>,  eclipse_3 : vec3<f32>,  air_0 : vec4<f32>,  fog_0 : vec3<f32>,  glow_0 : vec3<f32>) -> vec3<f32>
{
    return mix(fog_0 + glow_0 * vec3<f32>(air_0.w), stationEclipse_0(p_11, n_8, color_4, key_1, bounce_1, eclipse_3) + emission_1 * stationElectricity_0(p_11, eclipse_3), air_0.xyz);
}

fn stationPanorama_0( ray_0 : vec3<f32>,  sun_4 : vec3<f32>,  summer_4 : bool) -> vec2<f32>
{
    var elevation_0 : f32 = asin(clamp(ray_0.y, -1.0f, 1.0f));
    var azimuth_0 : f32 = atan2(ray_0.z, ray_0.x) - atan2(sun_4.z, sun_4.x);
    var height_1 : f32 = asin(sun_4.y);
    var lift_0 : f32;
    if(summer_4)
    {
        lift_0 = 0.0f;
    }
    else
    {
        lift_0 = (height_1 - 0.039900001138448715f) * (1.0f - smoothstep(height_1, 1.5499999523162842f, elevation_0));
    }
    var _S28 : f32;
    if(summer_4)
    {
        _S28 = 0.59500002861022949f;
    }
    else
    {
        _S28 = 0.60034000873565674f;
    }
    return vec2<f32>(_S28 + azimuth_0 / 6.2831854820251465f, 0.5f + (elevation_0 - lift_0) / 3.1415927410125732f);
}

fn stationSky_0( ray_1 : vec3<f32>,  sun_5 : vec3<f32>,  radiance_0 : vec3<f32>,  summer_5 : bool) -> vec3<f32>
{
    var d_1 : f32 = distance(ray_1, sun_5);
    if(summer_5)
    {
        var _S29 : f32 = radiance_0.z;
        return min(mix(mix(vec3<f32>(0.097000002861022949f, 0.40999999642372131f, 1.0399999618530273f), vec3<f32>(0.012000000104308128f, 0.14599999785423279f, 0.68999999761581421f), vec3<f32>(smoothstep(0.019999999552965164f, 0.75f, ray_1.y))) * vec3<f32>((0.67000001668930054f + min(2.0f, _S29) * 1.3400000333786011f)), radiance_0 * vec3<f32>(1.8300000429153442f, 2.0199999809265137f, 2.2599999904632568f), vec3<f32>(smoothstep(0.46000000834465027f, 0.93000000715255737f, radiance_0.x / max(0.0010000000474974513f, _S29)))) + vec3<f32>(1.0f, 0.93999999761581421f, 0.81999999284744263f) * vec3<f32>((0.0060000000521540642f / (d_1 * d_1 + 0.0020000000949949026f) + (1.0f - smoothstep(0.004999999888241291f, 0.0080000003799796104f, d_1)) * 35.0f)), vec3<f32>(42.0f));
    }
    var _S30 : f32 = ray_1.y;
    return mix(mix(vec3<f32>(0.88999998569488525f, 0.48500001430511475f, 0.23199999332427979f), vec3<f32>(0.27000001072883606f, 0.50999999046325684f, 0.85000002384185791f), vec3<f32>(smoothstep(0.014999999664723873f, 0.51999998092651367f, _S30))), mix(vec3<f32>(0.18999999761581421f, 0.40000000596046448f, 0.77999997138977051f), radiance_0 * vec3<f32>(0.37999999523162842f, 0.46000000834465027f, 0.64999997615814209f), vec3<f32>(0.70999997854232788f)), vec3<f32>(smoothstep(0.23000000417232513f, 0.56999999284744263f, _S30))) + vec3<f32>(1.0f, 0.46500000357627869f, 0.090999998152256012f) * vec3<f32>((0.046999998390674591f / (d_1 * d_1 + 0.014000000432133675f) + (1.0f - smoothstep(0.0070000002160668373f, 0.008999999612569809f, d_1)) * 38.0f)) + vec3<f32>(1.0f, 0.52999997138977051f, 0.18999999761581421f) * min(vec3<f32>(0.52999997138977051f), radiance_0 * vec3<f32>(0.048999998718500137f)) * vec3<f32>(exp(d_1 * -2.9000000953674316f));
}

fn stationLens_0( lens_0 : vec2<f32>,  sunPlace_1 : vec2<f32>,  aspect_1 : f32,  seconds_0 : f32,  disk_0 : f32) -> vec4<f32>
{
    var _S31 : vec2<f32> = vec2<f32>(0.5f);
    var place_0 : vec2<f32> = lens_0 * vec2<f32>((0.93500000238418579f + dot(lens_0, lens_0) * 0.032000001519918442f)) * _S31 + _S31;
    if((seconds_0 <= 0.0f))
    {
        return vec4<f32>(place_0, 0.0f, 0.0f);
    }
    var since_0 : f32 = seconds_0 - 2.0499999523162842f;
    var age_0 : f32;
    if((since_0 > 6.0f))
    {
        age_0 = seconds_0 - 12.25f;
    }
    else
    {
        age_0 = since_0;
    }
    var radial_0 : vec2<f32> = place_0 - sunPlace_1;
    var flash_0 : f32 = smoothstep(-0.15999999642372131f, 0.012000000104308128f, age_0) * exp(max(0.0f, age_0) * -6.8000001907348633f);
    var shell_0 : f32 = exp(- abs((length(radial_0 * vec2<f32>(aspect_1, 1.0f)) - age_0 * 2.7599999904632568f) * 11.0f)) * smoothstep(-0.039999999105930328f, 0.059999998658895493f, age_0) * (1.0f - smoothstep(0.27000001072883606f, 0.81999999284744263f, age_0));
    return vec4<f32>(place_0 + (radial_0 * vec2<f32>(shell_0) * vec2<f32>(0.024000000208616257f) + lens_0 * vec2<f32>(flash_0) * vec2<f32>(0.010999999940395355f) - lens_0 * vec2<f32>(disk_0) * vec2<f32>(0.0080000003799796104f)), flash_0, shell_0);
}

fn stationDepthWeight_0( stored_0 : f32,  away_1 : f32,  share_1 : vec2<f32>,  nearest_0 : f32,  softness_0 : f32,  sharpness_0 : f32) -> f32
{
    var gap_0 : f32 = abs(stored_0 - away_1) / max(away_1, nearest_0);
    return share_1.x * share_1.y / (softness_0 + gap_0 * gap_0 * sharpness_0);
}

fn stationFilmLight_0( glow_1 : vec3<f32>,  air_1 : vec3<f32>,  glare_1 : vec3<f32>,  summer_6 : bool,  night_0 : f32,  disk_1 : f32,  flash_1 : f32,  ray_2 : vec3<f32>,  sun_6 : vec3<f32>) -> vec3<f32>
{
    var _S32 : vec3<f32> = vec3<f32>(disk_1);
    var hole_0 : f32 = night_0 * (1.0f - smoothstep(0.098999999463558197f, 0.14300000667572021f, length(ray_2 - normalize(sun_6 + vec3<f32>(0.041000001132488251f, 0.061000000685453415f, 0.029999999329447746f) * _S32)) / max(0.0010000000474974513f, disk_1)));
    var _S33 : f32;
    if(summer_6)
    {
        _S33 = 0.81999999284744263f;
    }
    else
    {
        _S33 = 1.0f;
    }
    var shafts_1 : vec3<f32> = mix(vec3<f32>(_S33), vec3<f32>(0.41999998688697815f, 0.17000000178813934f, 0.074000000953674316f) * _S32, vec3<f32>(night_0));
    if(summer_6)
    {
        _S33 = 0.063000001013278961f;
    }
    else
    {
        _S33 = 0.10499999672174454f;
    }
    var scattered_0 : vec3<f32> = glow_1 * vec3<f32>((_S33 + night_0 * 0.046000000089406967f)) + air_1 * shafts_1;
    var _S34 : vec3<f32>;
    if(summer_6)
    {
        _S34 = vec3<f32>(0.70999997854232788f, 1.2599999904632568f, 2.0999999046325684f);
    }
    else
    {
        _S34 = vec3<f32>(vec3<i32>(i32(1)));
    }
    return vec3<f32>((1.0f - hole_0 * 0.93999999761581421f)) * scattered_0 + glare_1 * _S34 * vec3<f32>((1.0f - night_0)) + vec3<f32>(0.18999999761581421f, 0.15399999916553497f, 0.10199999809265137f) * vec3<f32>(flash_1);
}

fn stationAgx_0( light_0 : vec3<f32>) -> vec3<f32>
{
    var x_1 : vec3<f32> = saturate((log2(max(vec3<f32>(light_0.x) * vec3<f32>(0.84247905015945435f, 0.042328242212533951f, 0.042375653982162476f) + vec3<f32>(light_0.y) * vec3<f32>(0.078433603048324585f, 0.87846863269805908f, 0.078433603048324585f) + vec3<f32>(light_0.z) * vec3<f32>(0.079223744571208954f, 0.079166129231452942f, 0.87914299964904785f), vec3<f32>(1.00000001335143196e-10f))) + vec3<f32>(12.473930358886719f)) / vec3<f32>(16.5f));
    var x2_0 : vec3<f32> = x_1 * x_1;
    var x4_0 : vec3<f32> = x2_0 * x2_0;
    var ink_0 : vec3<f32> = pow(saturate(vec3<f32>(15.5f) * x4_0 * x2_0 - vec3<f32>(40.139999389648438f) * x4_0 * x_1 + vec3<f32>(31.959999084472656f) * x4_0 - vec3<f32>(6.8680000305175781f) * x2_0 * x_1 + vec3<f32>(0.42980000376701355f) * x2_0 + vec3<f32>(0.11909999698400497f) * x_1 - vec3<f32>(0.0023199999704957008f)), vec3<f32>(1.3600000143051147f));
    var _S35 : vec3<f32> = max(mix(vec3<f32>(dot(ink_0, vec3<f32>(0.2125999927520752f, 0.71520000696182251f, 0.072200000286102295f))), ink_0, vec3<f32>(1.2999999523162842f)), vec3<f32>(0.0f));
    return pow(saturate(vec3<f32>(_S35.x) * vec3<f32>(1.1968790292739868f, -0.052896853536367416f, -0.052971635013818741f) + vec3<f32>(_S35.y) * vec3<f32>(-0.098020881414413452f, 1.1519031524658203f, -0.098043449223041534f) + vec3<f32>(_S35.z) * vec3<f32>(-0.099029742181301117f, -0.098961174488067627f, 1.151073694229126f)), vec3<f32>(2.2000000476837158f));
}

fn stationGrade_0( color_5 : vec3<f32>,  edge_0 : f32,  summer_7 : bool) -> vec4<f32>
{
    var exposure_0 : f32;
    if(summer_7)
    {
        exposure_0 = 1.9500000476837158f;
    }
    else
    {
        exposure_0 = 1.8200000524520874f;
    }
    var _S36 : vec3<f32> = color_5 * vec3<f32>(exposure_0);
    if(summer_7)
    {
        exposure_0 = 0.10899999737739563f;
    }
    else
    {
        exposure_0 = 0.20399999618530273f;
    }
    var tone_0 : vec3<f32> = stationAgx_0(_S36 * vec3<f32>((1.0f - exposure_0 * edge_0)));
    var luma_0 : f32 = dot(tone_0, vec3<f32>(0.23000000417232513f, 0.68999999761581421f, 0.079999998211860657f));
    var _S37 : vec3<f32> = vec3<f32>(luma_0);
    if(summer_7)
    {
        exposure_0 = 1.0859999656677246f;
    }
    else
    {
        exposure_0 = 0.86799997091293335f;
    }
    var tone_1 : vec3<f32> = mix(_S37, tone_0, vec3<f32>(exposure_0));
    var tone_2 : vec3<f32>;
    if(summer_7)
    {
        tone_2 = tone_1 * mix(vec3<f32>(0.77999997138977051f, 0.99599999189376831f, 1.1699999570846558f), vec3<f32>(1.0140000581741333f, 1.0049999952316284f, 0.9779999852180481f), vec3<f32>(smoothstep(0.029999999329447746f, 0.55000001192092896f, luma_0)));
    }
    else
    {
        tone_2 = tone_1;
    }
    var _S38 : vec3<f32>;
    if(summer_7)
    {
        _S38 = vec3<f32>(0.0074999998323619366f, 0.017999999225139618f, 0.02500000037252903f);
    }
    else
    {
        _S38 = vec3<f32>(0.001500000013038516f, 0.0060000000521540642f, 0.012000000104308128f);
    }
    return vec4<f32>(max(tone_2 + _S38 * vec3<f32>((1.0f - smoothstep(0.0f, 0.31999999284744263f, luma_0))), vec3<f32>(0.0f)), luma_0);
}

fn stationDevelop_0( color_6 : vec3<f32>,  glow_2 : vec3<f32>,  air_2 : vec3<f32>,  glare_2 : vec3<f32>,  summer_8 : bool,  night_1 : f32,  disk_2 : f32,  flash_2 : f32,  ray_3 : vec3<f32>,  sun_7 : vec3<f32>,  metered_0 : f32,  edge_1 : f32) -> vec4<f32>
{
    return stationGrade_0((color_6 + stationFilmLight_0(glow_2, air_2, glare_2, summer_8, night_1, disk_2, flash_2, ray_3, sun_7)) * vec3<f32>(metered_0), edge_1, summer_8);
}

fn stationEncode_0( light_1 : vec3<f32>) -> vec3<f32>
{
    return mix(light_1 * vec3<f32>(12.920000076293945f), pow(max(light_1, vec3<f32>(0.0f)), vec3<f32>(0.41666001081466675f)) * vec3<f32>(1.0549999475479126f) - vec3<f32>(0.054999999701976776f), step(vec3<f32>(0.0031308000907301903f), light_1));
}
