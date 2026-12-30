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

fn stationLobe_0( roughness_0 : f32,  nl_0 : f32,  nv_0 : f32,  nh_0 : f32) -> f32
{
    var alpha_0 : f32 = roughness_0 * roughness_0;
    var a2_0 : f32 = alpha_0 * alpha_0;
    var _S2 : f32 = 1.0f - a2_0;
    var d_0 : f32 = 1.0f - nh_0 * nh_0 * _S2;
    return 0.5f / max(nl_0 * sqrt(a2_0 + _S2 * nv_0 * nv_0) + nv_0 * sqrt(a2_0 + _S2 * nl_0 * nl_0), 9.99999997475242708e-07f) * a2_0 / (d_0 * d_0 * 3.1415927410125732f);
}

fn stationDirect_0( n_0 : vec3<f32>,  eyeDir_0 : vec3<f32>,  sun_1 : vec3<f32>,  arriving_0 : vec3<f32>,  diffuse_0 : vec3<f32>,  f0_0 : vec3<f32>,  roughness_1 : f32,  dfg_0 : vec2<f32>) -> vec3<f32>
{
    var nl_1 : f32 = saturate(dot(n_0, sun_1));
    var h_0 : vec3<f32> = normalize(sun_1 + eyeDir_0);
    var vh_0 : f32 = saturate(dot(eyeDir_0, h_0));
    var grazing_0 : f32 = exp2((-5.5547299385070801f * vh_0 - 6.9831600189208984f) * vh_0);
    return vec3<f32>(nl_1) * arriving_0 * (diffuse_0 / vec3<f32>(3.1415927410125732f) * vec3<f32>((1.0f - mix(0.039999999105930328f, 1.0f, grazing_0))) + mix(f0_0, vec3<f32>(vec3<i32>(i32(1))), vec3<f32>(grazing_0)) * vec3<f32>(stationLobe_0(roughness_1, nl_1, saturate(dot(n_0, eyeDir_0)), saturate(dot(n_0, h_0)))) * (vec3<f32>(1.0f) + f0_0 * vec3<f32>((1.0f / (dfg_0.x + dfg_0.y) - 1.0f))));
}

fn stationInside_0( p_0 : vec3<f32>) -> f32
{
    var _S3 : f32 = p_0.x;
    var _S4 : bool;
    if((_S3 >= 3.7999999523162842f))
    {
        _S4 = true;
    }
    else
    {
        _S4 = (_S3 <= -5.6999998092651367f);
    }
    if(_S4)
    {
        _S4 = true;
    }
    else
    {
        _S4 = ((p_0.z) >= -12.0f);
    }
    if(_S4)
    {
        _S4 = true;
    }
    else
    {
        _S4 = ((p_0.z) <= -38.5f);
    }
    if(_S4)
    {
        _S4 = true;
    }
    else
    {
        _S4 = ((p_0.y) >= -0.69999998807907104f);
    }
    if(_S4)
    {
        return 0.0f;
    }
    var _S5 : f32 = p_0.y;
    return max(smoothstep(1.2000000476837158f, 3.0f, - _S5), max(1.0f - smoothstep(-21.0f, -19.399999618530273f, p_0.z), step(1.1000000238418579f, abs(_S3))) * step(_S5, -1.7000000476837158f));
}

fn stationFalloff_0( reach_0 : f32,  offset_0 : vec3<f32>) -> f32
{
    var d2_0 : f32 = dot(offset_0, offset_0);
    var share_0 : f32 = d2_0 / (reach_0 * reach_0);
    var window_0 : f32 = saturate(1.0f - share_0 * share_0);
    return window_0 * window_0 / max(d2_0, 0.019999999552965164f);
}

fn stationPanorama_0( ray_0 : vec3<f32>,  sun_2 : vec3<f32>,  summer_0 : bool) -> vec2<f32>
{
    var elevation_0 : f32 = asin(clamp(ray_0.y, -1.0f, 1.0f));
    var azimuth_0 : f32 = atan2(ray_0.z, ray_0.x) - atan2(sun_2.z, sun_2.x);
    var height_1 : f32 = asin(sun_2.y);
    var lift_0 : f32;
    if(summer_0)
    {
        lift_0 = 0.0f;
    }
    else
    {
        lift_0 = (height_1 - 0.039900001138448715f) * (1.0f - smoothstep(height_1, 1.5499999523162842f, elevation_0));
    }
    var _S6 : f32;
    if(summer_0)
    {
        _S6 = 0.59500002861022949f;
    }
    else
    {
        _S6 = 0.60034000873565674f;
    }
    return vec2<f32>(_S6 + azimuth_0 / 6.2831854820251465f, 0.5f + (elevation_0 - lift_0) / 3.1415927410125732f);
}

fn stationSky_0( ray_1 : vec3<f32>,  sun_3 : vec3<f32>,  radiance_0 : vec3<f32>,  summer_1 : bool) -> vec3<f32>
{
    var d_1 : f32 = distance(ray_1, sun_3);
    if(summer_1)
    {
        var _S7 : f32 = radiance_0.z;
        return min(mix(mix(vec3<f32>(0.097000002861022949f, 0.40999999642372131f, 1.0399999618530273f), vec3<f32>(0.012000000104308128f, 0.14599999785423279f, 0.68999999761581421f), vec3<f32>(smoothstep(0.019999999552965164f, 0.75f, ray_1.y))) * vec3<f32>((0.67000001668930054f + min(2.0f, _S7) * 1.3400000333786011f)), radiance_0 * vec3<f32>(1.8300000429153442f, 2.0199999809265137f, 2.2599999904632568f), vec3<f32>(smoothstep(0.46000000834465027f, 0.93000000715255737f, radiance_0.x / max(0.0010000000474974513f, _S7)))) + vec3<f32>(1.0f, 0.93999999761581421f, 0.81999999284744263f) * vec3<f32>((0.0060000000521540642f / (d_1 * d_1 + 0.0020000000949949026f) + (1.0f - smoothstep(0.004999999888241291f, 0.0080000003799796104f, d_1)) * 35.0f)), vec3<f32>(42.0f));
    }
    var _S8 : f32 = ray_1.y;
    return mix(mix(vec3<f32>(0.88999998569488525f, 0.48500001430511475f, 0.23199999332427979f), vec3<f32>(0.27000001072883606f, 0.50999999046325684f, 0.85000002384185791f), vec3<f32>(smoothstep(0.014999999664723873f, 0.51999998092651367f, _S8))), mix(vec3<f32>(0.18999999761581421f, 0.40000000596046448f, 0.77999997138977051f), radiance_0 * vec3<f32>(0.37999999523162842f, 0.46000000834465027f, 0.64999997615814209f), vec3<f32>(0.70999997854232788f)), vec3<f32>(smoothstep(0.23000000417232513f, 0.56999999284744263f, _S8))) + vec3<f32>(1.0f, 0.46500000357627869f, 0.090999998152256012f) * vec3<f32>((0.046999998390674591f / (d_1 * d_1 + 0.014000000432133675f) + (1.0f - smoothstep(0.0070000002160668373f, 0.008999999612569809f, d_1)) * 38.0f)) + vec3<f32>(1.0f, 0.52999997138977051f, 0.18999999761581421f) * min(vec3<f32>(0.52999997138977051f), radiance_0 * vec3<f32>(0.048999998718500137f)) * vec3<f32>(exp(d_1 * -2.9000000953674316f));
}

fn stationAgx_0( light_0 : vec3<f32>) -> vec3<f32>
{
    var x_0 : vec3<f32> = saturate((log2(max(vec3<f32>(light_0.x) * vec3<f32>(0.84247905015945435f, 0.042328242212533951f, 0.042375653982162476f) + vec3<f32>(light_0.y) * vec3<f32>(0.078433603048324585f, 0.87846863269805908f, 0.078433603048324585f) + vec3<f32>(light_0.z) * vec3<f32>(0.079223744571208954f, 0.079166129231452942f, 0.87914299964904785f), vec3<f32>(1.00000001335143196e-10f))) + vec3<f32>(12.473930358886719f)) / vec3<f32>(16.5f));
    var x2_0 : vec3<f32> = x_0 * x_0;
    var x4_0 : vec3<f32> = x2_0 * x2_0;
    var ink_0 : vec3<f32> = pow(saturate(vec3<f32>(15.5f) * x4_0 * x2_0 - vec3<f32>(40.139999389648438f) * x4_0 * x_0 + vec3<f32>(31.959999084472656f) * x4_0 - vec3<f32>(6.8680000305175781f) * x2_0 * x_0 + vec3<f32>(0.42980000376701355f) * x2_0 + vec3<f32>(0.11909999698400497f) * x_0 - vec3<f32>(0.0023199999704957008f)), vec3<f32>(1.3600000143051147f));
    var _S9 : vec3<f32> = max(mix(vec3<f32>(dot(ink_0, vec3<f32>(0.2125999927520752f, 0.71520000696182251f, 0.072200000286102295f))), ink_0, vec3<f32>(1.2999999523162842f)), vec3<f32>(0.0f));
    return pow(saturate(vec3<f32>(_S9.x) * vec3<f32>(1.1968790292739868f, -0.052896853536367416f, -0.052971635013818741f) + vec3<f32>(_S9.y) * vec3<f32>(-0.098020881414413452f, 1.1519031524658203f, -0.098043449223041534f) + vec3<f32>(_S9.z) * vec3<f32>(-0.099029742181301117f, -0.098961174488067627f, 1.151073694229126f)), vec3<f32>(2.2000000476837158f));
}

fn stationGrade_0( color_0 : vec3<f32>,  edge_0 : f32,  summer_2 : bool) -> vec4<f32>
{
    var exposure_0 : f32;
    if(summer_2)
    {
        exposure_0 = 1.9500000476837158f;
    }
    else
    {
        exposure_0 = 1.8200000524520874f;
    }
    var _S10 : vec3<f32> = color_0 * vec3<f32>(exposure_0);
    if(summer_2)
    {
        exposure_0 = 0.10899999737739563f;
    }
    else
    {
        exposure_0 = 0.20399999618530273f;
    }
    var tone_0 : vec3<f32> = stationAgx_0(_S10 * vec3<f32>((1.0f - exposure_0 * edge_0)));
    var luma_0 : f32 = dot(tone_0, vec3<f32>(0.23000000417232513f, 0.68999999761581421f, 0.079999998211860657f));
    var _S11 : vec3<f32> = vec3<f32>(luma_0);
    if(summer_2)
    {
        exposure_0 = 1.0859999656677246f;
    }
    else
    {
        exposure_0 = 0.86799997091293335f;
    }
    var tone_1 : vec3<f32> = mix(_S11, tone_0, vec3<f32>(exposure_0));
    var tone_2 : vec3<f32>;
    if(summer_2)
    {
        tone_2 = tone_1 * mix(vec3<f32>(0.77999997138977051f, 0.99599999189376831f, 1.1699999570846558f), vec3<f32>(1.0140000581741333f, 1.0049999952316284f, 0.9779999852180481f), vec3<f32>(smoothstep(0.029999999329447746f, 0.55000001192092896f, luma_0)));
    }
    else
    {
        tone_2 = tone_1;
    }
    var _S12 : vec3<f32>;
    if(summer_2)
    {
        _S12 = vec3<f32>(0.0074999998323619366f, 0.017999999225139618f, 0.02500000037252903f);
    }
    else
    {
        _S12 = vec3<f32>(0.001500000013038516f, 0.0060000000521540642f, 0.012000000104308128f);
    }
    return vec4<f32>(max(tone_2 + _S12 * vec3<f32>((1.0f - smoothstep(0.0f, 0.31999999284744263f, luma_0))), vec3<f32>(0.0f)), luma_0);
}
