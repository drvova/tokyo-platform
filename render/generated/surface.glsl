vec3 surfaceSaturate_0(vec3 x_0)
{

    return clamp(x_0, vec3(0.0), vec3(1.0));
}

float surfaceSaturate_1(float x_1)
{

    return clamp(x_1, 0.0, 1.0);
}

vec2 surfaceSaturate_2(vec2 x_2)
{

    return clamp(x_2, vec2(0.0), vec2(1.0));
}

vec3 stationTilt_0(vec3 n_0, vec3 dx_0, vec3 dy_0, vec2 du_0, vec2 dv_0, vec3 slope_0)
{

    vec3 across_0 = cross(n_0, dx_0);

    vec3 down_0 = cross(dy_0, n_0);
    vec3 tangent_0 = down_0 * du_0.x + across_0 * dv_0.x;
    vec3 bitangent_0 = down_0 * du_0.y + across_0 * dv_0.y;
    float _S1 = max(dot(tangent_0, tangent_0), dot(bitangent_0, bitangent_0));

    float scale_0;
    if(_S1 > 0.0)
    {

        scale_0 = (inversesqrt((_S1)));

    }
    else
    {

        scale_0 = 0.0;

    }
    return normalize((tangent_0 * slope_0.x + bitangent_0 * slope_0.y) * scale_0 + n_0 * slope_0.z);
}

vec2 stationTileSlope_0(vec3 heights_0, vec2 reach_0, vec2 tile_0)
{

    return (heights_0.yz - heights_0.x) * 0.012000000104308128 / (reach_0 * tile_0);
}

vec3 stationEmboss_0(vec3 n_1, vec3 across_1, vec3 along_0, vec2 gradient_0)
{

    vec3 a_0 = cross(along_0, n_1);
    float area_0 = dot(across_1, a_0);
    return normalize(n_1 - float((int(sign((area_0))))) * (a_0 * gradient_0.x + cross(n_1, across_1) * gradient_0.y) / max(abs(area_0), 9.99999997475242708e-07));
}

vec2 stationSpiral_0(int tap_0, float turn_0)
{

    float _S3 = float(tap_0);

    float angle_0 = _S3 * 2.3999631404876709 + turn_0;
    return vec2(cos(angle_0), sin(angle_0)) * sqrt((_S3 + 0.5) / 8.0);
}

float stationShadow_0(vec3 clip_0, vec3 lean_0, vec3 axisX_0, vec3 axisY_0, vec3 axisZ_0, vec2 size_0, vec2 pixel_0, float flip_0)
{
    vec2 _S5 = vec2(0.5, 0.5 * flip_0);

    vec2 uv_1 = clip_0.xy * _S5 + 0.5;

    bool _S6;
    if((any(bvec2((lessThan(uv_1,vec2(0.0)))))))
    {

        _S6 = true;

    }
    else
    {

        _S6 = (any(bvec2((greaterThan(uv_1,vec2(1.0))))));

    }

    if(_S6)
    {

        _S6 = true;

    }
    else
    {

        _S6 = (clip_0.z) > 1.0;

    }

    if(_S6)
    {

        return 1.0;
    }
    if((dot(lean_0, lean_0)) == 0.0)
    {

        return compareShadow_0(uv_1, clip_0.z + 1.2999999853491317e-05);
    }

    float _S7 = length(axisX_0);

    float _S8 = length(axisY_0);

    float _S9 = length(axisZ_0);
    vec3 n_2 = normalize(lean_0);
    vec3 local_0 = vec3(dot(n_2, axisX_0), dot(n_2, axisY_0), dot(n_2, axisZ_0)) / vec3(_S7, _S8, _S9);
    vec2 _S10 = - local_0.xy / max(local_0.z, 0.10000000149011612) * _S9;
    vec2 _S11 = vec2(_S7, _S8) * _S5;
    float _S12 = 6.2831854820251465 * fract(52.982917785644531 * fract(dot(pixel_0, vec2(0.067110560834407806, 0.0058371499180793762))));

    int i_0 = 0;

    int count_0 = 0;

    float distanceSum_0 = 0.0;


    for(;;)
    {

        if(i_0 < 8)
        {
        }
        else
        {

            break;
        }

        vec2 delta_0 = stationSpiral_0(i_0, _S12) * 0.11999999731779099;

        float gap_0 = readBlocker_0(ivec2(surfaceSaturate_2(uv_1 + delta_0 * _S11) * (size_0 - 1.0))) - clip_0.z - dot(_S10, delta_0) - 1.2999999853491317e-05;
        if(gap_0 > 0.0)
        {

            float distanceSum_1 = distanceSum_0 + gap_0 / _S9;

            count_0 = count_0 + 1;

            distanceSum_0 = distanceSum_1;

        }

        i_0 = i_0 + 1;

    }

    if(count_0 == 0)
    {

        return 1.0;
    }

    if(count_0 == 8)
    {

        return 0.0;
    }

    float _S13 = clamp(distanceSum_0 / float(count_0) * 0.0046500000171363354, 0.014000000432133675, 0.11999999731779099);

    int j_0 = 0;

    float lit_0 = 0.0;

    for(;;)
    {

        if(j_0 < 8)
        {
        }
        else
        {

            break;
        }

        vec2 delta_1 = stationSpiral_0(j_0, _S12) * _S13;
        float lit_1 = lit_0 + compareShadow_0(uv_1 + delta_1 * _S11, clip_0.z + dot(_S10, delta_1) + 1.2999999853491317e-05);

        j_0 = j_0 + 1;

        lit_0 = lit_1;

    }



    return lit_0 / 8.0;
}

float stationScramble_0(vec2 cell_0)
{

    uvec2 _S14 = uvec2(ivec2(cell_0)) * uvec2(2654435761U, 2246822519U);

    uvec2 h_0 = _S14;
    uint _S15 = _S14.x;

    h_0[0] = ((_S15 ^ (_S14.y)) ^ (_S15 >> 15)) * 3266489917U;
    return float(((h_0.x) ^ ((h_0.x) >> 13)) >> 8) / 1.6777215e+07;
}

float stationNoise_0(vec2 at_0)
{

    vec2 cell_1 = floor(at_0);
    vec2 f_0 = fract(at_0);
    vec2 ease_0 = f_0 * f_0 * (3.0 - 2.0 * f_0);
    vec2 row_0 = mix(vec2(stationScramble_0(cell_1), stationScramble_0(cell_1 + vec2(0.0, 1.0))), vec2(stationScramble_0(cell_1 + vec2(1.0, 0.0)), stationScramble_0(cell_1 + 1.0)), vec2(ease_0.x));

    return mix(row_0.x, row_0.y, ease_0.y);
}

float stationCloud_0(vec3 position_0, vec3 sun_0, float time_1)
{

    vec2 at_1 = (position_0.xz - sun_0.xz / sun_0.y * position_0.y + time_1 * vec2(1.7000000476837158, 0.80000001192092896)) / 44.0;

    return 1.0 - 0.60000002384185791 * smoothstep(0.5, 0.69999998807907104, stationNoise_0(at_1) * 0.60000002384185791 + stationNoise_0(at_1 * 2.2999999523162842 + 17.0) * 0.2800000011920929 + stationNoise_0(at_1 * 5.0999999046325684 + 5.0) * 0.11999999731779099);
}

float stationGrout_0(vec2 grid_0, vec2 footprint_0)
{

    vec2 blur_0 = min(footprint_0, vec2(0.2800000011920929)) * 0.5;

    vec2 lines_0 = 1.0 - smoothstep(vec2(0.0030000000260770321, 0.0010000000474974513) - blur_0, vec2(0.008999999612569809, 0.004999999888241291) + blur_0, 0.5 - abs(fract(grid_0) - 0.5));
    return max(lines_0.x, lines_0.y);
}

vec4 stationPaving_0(vec3 color_0, float roughness_0, float x_3, float variation_0, float grout_0, float pits_0, float dirt_0, float scuffs_0, vec2 relief_0)
{
    float broken_0 = (1.0 - grout_0) * (1.0 - smoothstep(0.60000002384185791, 0.75999999046325684, relief_0.x));

    return vec4(color_0 * (vec3(0.95999997854232788, 0.99000000953674316, 1.0) * (0.875 + variation_0 * 0.20000000298023224)) * (0.97000002861022949 + clamp((pits_0 - 0.1080000028014183) * 1.1200000047683716, -0.12999999523162842, 0.20999999344348907)) * clamp(scuffs_0 * 1.0499999523162842 - 0.05000000074505806, 0.2800000011920929, 1.0) * mix(0.9649999737739563, 1.125, smoothstep(0.059999998658895493, 0.28999999165534973, dirt_0)) * (1.0 - (1.0 - smoothstep(0.0, 0.43000000715255737, abs(abs(x_3) - 3.0))) * 0.2199999988079071) * ((1.0 - grout_0 * 0.60000002384185791) * (1.0 + broken_0 * 0.15999999642372131) * mix(0.34999999403953552, 1.0, relief_0.y)), clamp(roughness_0 - 0.10499999672174454 + variation_0 * 0.071999996900558472 + grout_0 * 0.34999999403953552 + abs(pits_0 - 0.090000003576278687) * 0.34000000357627869 + (1.0 - scuffs_0) * 0.36000001430511475 + broken_0 * 0.30000001192092896, 0.31999999284744263, 0.93999999761581421));
}

vec4 stationPaint_0(vec3 color_1, float roughness_1, float metal_0, float height_0, float fine_0, float stains_0, float cracks_0, float coating_0)
{

    float bare_0 = smoothstep(0.46000000834465027, 0.69999998807907104, coating_0);
    float pits_1 = smoothstep(0.20999999344348907, 0.51999998092651367, fine_0 * 1.2000000476837158 + stains_0 * 0.30000001192092896) * bare_0 * 0.60000002384185791;



    return vec4(mix(color_1 * mix(1.0, clamp(0.86000001430511475 + min(0.31000000238418579, fine_0) * 0.8399999737739563 + (stains_0 - 0.10999999940395355) * 0.6600000262260437, 0.54000002145767212, 1.2300000190734863) * (0.74000000953674316 + cracks_0 * 0.25999999046325684), 0.44999998807907104 + 0.55000001192092896 * bare_0) * (1.0 - (1.0 - smoothstep(0.017999999225139618, 0.50999999046325684, abs(height_0))) * (0.14000000059604645 + stains_0 * 0.46000000834465027)), vec3(0.10599999874830246, 0.056000001728534698, 0.027000000700354576), vec3(pits_1 * 0.40000000596046448 * (1.0 - metal_0 * 0.60000002384185791))), clamp(roughness_1 + pits_1 * 0.25 + (1.0 - cracks_0) * 0.2199999988079071, 0.079999998211860657, 0.98000001907348633));
}

float stationWear_0(float scan_0, float roughness_2, float metal_1, bool summer_0)
{

    if(summer_0)
    {

        return 1.0;
    }

    bool _S16;
    if(scan_0 > 63.0)
    {

        _S16 = scan_0 <= 89.0;

    }
    else
    {

        _S16 = false;

    }

    if(_S16)
    {

        return 0.20000000298023224;
    }

    if(scan_0 <= 41.0)
    {

        _S16 = roughness_2 < 0.5;

    }
    else
    {

        _S16 = false;

    }

    if(_S16)
    {

        return 0.30000001192092896;
    }

    if(scan_0 <= 63.0)
    {

        if(scan_0 > 41.0)
        {

            _S16 = true;

        }
        else
        {

            _S16 = metal_1 <= 0.20000000298023224;

        }

    }
    else
    {

        _S16 = false;

    }

    float _S17;

    if(_S16)
    {

        _S17 = 0.5;

    }
    else
    {

        _S17 = 1.0;

    }

    return _S17;
}

float stationRelief_0(float scan_1)
{

    float _S18;
    if(scan_1 <= 41.0)
    {

        _S18 = 0.059999998658895493;

    }
    else
    {

        if(scan_1 <= 63.0)
        {

            _S18 = 0.34999999403953552;

        }
        else
        {

            _S18 = 1.0;

        }

    }

    return _S18;
}

float stationDepth_0(float strength_0, float near_0, float relief_1, float metal_2)
{

    return 0.010999999940395355 * strength_0 * near_0 * relief_1 * (1.0 - 0.85000002384185791 * surfaceSaturate_1(metal_2 * 1.6000000238418579));
}

vec4 stationScan_0(float scan_2, vec3 sampleHeights_0, vec3 fine_1, float strength_1, float near_1, float metal_3, float rough_0)
{

    float relief_2 = stationRelief_0(scan_2);
    float _S19 = sampleHeights_0.x;

    float detail_0 = _S19 - 0.5;
    vec2 slope_1 = sampleHeights_0.yz - _S19;
    bool _S20 = scan_2 >= 105.0;

    vec2 slope_2;

    float detail_1;

    if(_S20)
    {

        slope_2 = slope_1 * 3.2914285659790039;

        detail_1 = detail_0;

    }
    else
    {
        float _S21 = fine_1.x;

        float detail_2 = detail_0 + (_S21 - 0.5) * 0.44999998807907104 * near_1 * relief_2;

        slope_2 = slope_1 * (0.40000000596046448 + near_1 * relief_2 * 1.6000000238418579) + (fine_1.yz - _S21) * 0.69999998807907104 * near_1 * relief_2;

        detail_1 = detail_2;

    }

    vec2 slope_3 = slope_2 * (strength_1 * (1.0 - metal_3 * 0.60000002384185791));
    float hollow_0 = 1.0 - near_1 * relief_2 * strength_1 * 0.5 * smoothstep(0.019999999552965164, 0.30000001192092896, - detail_1) * (1.0 - metal_3 * 0.69999998807907104);

    float contrast_0;
    if(_S20)
    {

        contrast_0 = 0.25;

    }
    else
    {

        if(scan_2 <= 41.0)
        {

            contrast_0 = 0.30000001192092896;

        }
        else
        {

            contrast_0 = 1.7000000476837158;

        }

    }
    float _S22 = detail_1 * strength_1;

    float gain_0 = max(1.0 + _S22 * contrast_0, 0.10000000149011612) * hollow_0;
    vec2 _S23 = slope_3 * 0.94999998807907104;

    if(scan_2 <= 41.0)
    {

        detail_1 = 0.89999997615814209;

    }
    else
    {

        detail_1 = 0.60000002384185791;

    }

    return vec4(_S23, gain_0, clamp(rough_0 - _S22 * detail_1, 0.059999998658895493, 1.0));
}

vec4 stationDecay_0(vec3 detail_3, float stain_0, float runs_0, float grain_0, float metal_4, float height_1, float facing_0, float wear_0)
{

    float damage_0 = stain_0 * 0.57999998331069946 + detail_3.x * 0.34999999403953552 + runs_0 * 0.25999999046325684 + detail_3.z * 0.075999997556209564 + 0.052000001072883606 + grain_0 * 0.62999999523162842;
    float solid_0 = smoothstep(0.079999998211860657, 0.51999998092651367, metal_4);
    float loss_0 = smoothstep(0.76999998092651367, 1.0800000429153442, damage_0 + solid_0 * 0.078000001609325409);

    float growth_0 = smoothstep(0.92000001668930054, 1.2100000381469727, damage_0 + (1.0 - smoothstep(0.05000000074505806, 0.88999998569488525, abs(height_1))) * 0.34799998998641968 + step(0.68000000715255737, facing_0) * 0.14100000262260437);
    float corrosion_0 = clamp(0.070000000298023224 + solid_0 * 0.8399999737739563 + step(2.7999999523162842, height_1) * 0.25999999046325684, 0.0, 0.88999998569488525);
    bool _S24 = wear_0 == 2.0;

    float _S25;

    if(_S24)
    {

        _S25 = loss_0 * 0.4699999988079071;

    }
    else
    {

        _S25 = loss_0;

    }

    float _S26;

    if(_S24)
    {

        _S26 = 0.30000001192092896;

    }
    else
    {

        _S26 = corrosion_0;

    }

    return vec4(damage_0, _S25, growth_0, _S26);
}

vec3 stationRuin_0(vec3 color_2, vec4 decay_0, float detail_4, float grain_1, float seam_0, float flaked_0, vec3 oxide_0, vec3 green_0, float wear_1)
{

    vec3 _S27 = pow(max(mix(color_2, vec3(dot(color_2, vec3(0.25999999046325684, 0.60000002384185791, 0.14000000059604645))), vec3(0.43000000715255737)), vec3(0.0010000000474974513)), vec3(0.8399999737739563)) * vec3(0.88999998569488525, 0.93000000715255737, 0.88700002431869507);

    float _S28;

    if(wear_1 == 2.0)
    {

        _S28 = 1.1399999856948853;

    }
    else
    {

        _S28 = 1.0;

    }



    return mix(mix(_S27 * _S28, mix(vec3(0.11500000208616257, 0.12399999797344208, 0.10300000011920929) * (grain_1 * 4.0 + 0.5), oxide_0, vec3(decay_0.w)), vec3(flaked_0)) * clamp(0.88999998569488525 + grain_1 * 0.2199999988079071 + detail_4 * 0.25999999046325684 - smoothstep(0.4699999988079071, 0.99000000953674316, decay_0.x) * 0.34999999403953552 - seam_0 * 0.25, 0.14000000059604645, 1.0499999523162842), green_0, vec3(decay_0.z * 0.93999999761581421));
}

vec4 stationGrowth_0(float x_4, float margin_0, float stain_1, float detail_5, float grain_2, float mudHeight_0)
{

    float edge_0 = abs(x_4);

    float _S29 = abs(margin_0);
    float _S30 = mudHeight_0 - 0.5;

    float growth_1 = smoothstep(0.62300002574920654, 0.85100001096725464, stain_1 * 0.56999999284744263 + detail_5 * 0.46000000834465027 + grain_2 * 0.68999999761581421 + (1.0 - smoothstep(0.20999999344348907, 1.2300000190734863, min(edge_0, abs(edge_0 - 3.8599998950958252)))) * 0.28999999165534973 + (1.0 - smoothstep(0.014999999664723873, 0.34999999403953552, _S29)) * 0.31000000238418579 + _S30 * 0.23999999463558197);

    float mud_0 = smoothstep(0.51999998092651367, 0.63999998569488525, stain_1 + _S30 * 0.20000000298023224);

    return vec4(growth_1, smoothstep(-0.02199999988079071, 0.090999998152256012, margin_0), mud_0, growth_1 * mud_0 * (1.0 - smoothstep(0.0, 0.5, _S29)));
}

vec3 stationSteel_0(vec3 p_1, vec3 n_3, float pixel_1)
{

    float across_2 = p_1.y - p_1.x * float((int(sign((n_3.x + 0.0010000000474974513)))));
    float _S31 = p_1.z;

    float lines_1 = (stationNoise_0(vec2(_S31 * 9.0, across_2 * 2900.0)) - 0.5) * (1.0 - smoothstep(9.9999997473787516e-05, 0.00039999998989515007, pixel_1)) + (stationNoise_0(vec2(_S31 * 3.0999999046325684 + 40.0, across_2 * 460.0)) - 0.5) * (1.0 - smoothstep(0.00079999997979030013, 0.0030000000260770321, pixel_1));
    float slid_0 = smoothstep(0.55000001192092896, 0.85000002384185791, stationNoise_0(vec2(_S31 * 95.0, across_2 * 4.0 + 7.0))) * smoothstep(0.30000001192092896, 0.89999997615814209, n_3.y);

    float _S32 = 0.11999999731779099 * stationNoise_0(p_1.zy * 31.0 + p_1.xx * 31.0);

    return vec3(1.0 + 0.15999999642372131 * lines_1 + 0.2199999988079071 * slid_0 - _S32, _S32 + 0.079999998211860657 * lines_1 - 0.10000000149011612 * slid_0, lines_1 * 0.15999999642372131);
}

vec4 stationMirror_0(vec3 ray_0, vec3 n_4, float roughness_3)
{

    float r2_0 = roughness_3 * roughness_3;
    return vec4(normalize(mix(reflect(ray_0, n_4), n_4, vec3(r2_0 * r2_0))), roughness_3 * (2.0 - roughness_3));
}

float stationCoating_0(float metal_5, float rough_1)
{

    return (1.0 - smoothstep(0.30000001192092896, 0.40000000596046448, metal_5)) * (1.0 - smoothstep(0.41999998688697815, 0.51999998092651367, rough_1));
}

vec2 stationCoat_0(float strength_2, float nv_0, float vh_0)
{

    return strength_2 * (0.039999999105930328 + 0.95999997854232788 * pow(1.0 - surfaceSaturate_2(vec2(nv_0, vh_0)), vec2(5.0)));
}

vec4 stationWaveUV_0(vec2 at_2, float time_2)
{

    vec2 drift_0 = vec2(0.028000000864267349, -0.052000001072883606) * time_2;
    return vec4(at_2 * vec2(0.33000001311302185, 0.50999999046325684) + drift_0, at_2.yx * vec2(0.61000001430511475, 0.37999999523162842) - drift_0 * 0.76999998092651367);
}

vec2 stationFineWaveUV_0(vec2 at_3, float time_3)
{

    return at_3 * vec2(1.6399999856948853, 2.0999999046325684) + vec2(0.028000000864267349, -0.052000001072883606) * time_3 * 1.6200000047683716;
}

float stationDropSeed_0(vec2 cell_2)
{

    return fract(52.982917785644531 * fract(dot(cell_2, vec2(0.067110560834407806, 0.0058371499180793762))));
}

vec2 stationRing_0(vec2 v_0, float age_0, float speed_0)
{

    float r_0 = length(v_0);
    float u_0 = r_0 - age_0 * speed_0;


    return v_0 * (cos(u_0 * 59.0) * (exp(abs(u_0) * -11.0) + exp(abs(u_0 + 0.18999999761581421) * -6.0) * 0.43999999761581421) * smoothstep(0.0, 0.090000003576278687, age_0) * (1.0 - smoothstep(0.17000000178813934, 1.6799999475479126, age_0))) / max(r_0, 0.014000000432133675);
}

vec2 stationSlope_0(vec2 a_1, vec2 b_0, vec2 c_0, bool flooded_0, vec2 at_4, float time_4)
{

    vec2 _S33 = a_1 * 0.046999998390674591 + b_0 * 0.030999999493360519 + c_0 * 0.014999999664723873;

    float _S34;

    if(flooded_0)
    {

        _S34 = 1.0;

    }
    else
    {

        _S34 = 0.33000001311302185;

    }
    vec2 cell_3 = floor(at_4 * 0.47999998927116394);
    float seed_0 = stationDropSeed_0(cell_3);
    float t_0 = time_4 + seed_0 * 24.0;


    return _S33 * _S34 + stationRing_0(at_4 - (cell_3 + 0.30000001192092896 + vec2(seed_0, stationDropSeed_0(cell_3 + 16.0)) * 0.40000000596046448) / 0.47999998927116394, t_0 - 4.8000001907348633 * floor(t_0 / 4.8000001907348633), 0.4699999988079071) * 0.023000000044703484;
}

vec2 stationFootRipple_0(vec2 at_5, float time_5, vec3 stepAt_0)
{

    float age_1 = time_5 - stepAt_0.z;

    bool _S35;
    if(age_1 < 0.0)
    {

        _S35 = true;

    }
    else
    {

        _S35 = age_1 >= 1.6799999475479126;

    }

    if(_S35)
    {

        return vec2(ivec2(0));
    }

    return stationRing_0(at_5 - stepAt_0.xy, age_1, 0.89999997615814209) * 0.12999999523162842;
}

vec3 stationWaterNormal_0(vec2 slope_4, float range_0)
{

    vec2 _S36 = slope_4 * (1.0 - smoothstep(6.0, 25.0, range_0) * 0.82999998331069946);
    return normalize(vec3(_S36.x, 1.0, _S36.y));
}

vec3 stationBend_0(vec3 ray_1, vec3 normal_0, bool hall_0)
{

    vec3 bent_0 = refract(ray_1, normal_0, 0.75099998712539673);

    float _S37;
    if(hall_0)
    {

        _S37 = 0.15999999642372131;

    }
    else
    {

        _S37 = 0.68999999761581421;

    }

    return bent_0 * (_S37 / max(- bent_0.y, 0.30000001192092896));
}

vec2 stationThrough_0(vec2 place_0, vec2 aim_0, vec2 slope_5)
{

    return mix(place_0, aim_0, vec2(0.23999999463558197)) + slope_5 * 0.11599999666213989;
}

vec3 stationDrowned_0(vec3 position_1, vec3 color_3, vec3 detail_6, float stain_2, float grain_3, float runs_1, vec3 oxide_1, vec3 green_1)
{
    float center_0 = abs(abs(position_1.x) - 5.9899997711181641);

    bool _S38;
    if((abs(center_0 - 0.56749999523162842)) < 0.082999996840953827)
    {

        _S38 = (position_1.y) > -1.2699999809265137;

    }
    else
    {

        _S38 = false;

    }

    if(_S38)
    {
        return mix(mix(vec3(0.17000000178813934, 0.061999998986721039, 0.018999999389052391), vec3(0.50999999046325684, 0.23999999463558197, 0.078000001609325409), vec3(detail_6.x * 0.6600000262260437 + detail_6.z * 0.23999999463558197)), oxide_1, vec3(0.47999998927116394)) * (0.74000000953674316 + grain_3 + stain_2 * 0.23999999463558197);
    }

    return mix(mix(color_3 * vec3(1.4700000286102295, 1.3400000333786011, 1.1399999856948853), mix(color_3 * vec3(1.3700000047683716, 1.0099999904632568, 0.75999999046325684), oxide_1, vec3(0.18000000715255737)) * (0.57999998331069946 + runs_1 * 0.6600000262260437 + detail_6.z * 0.15999999642372131), vec3(step(abs(fract(position_1.z / 0.625) - 0.5), 0.19900000095367432) * step(center_0, 1.0449999570846558))), green_1 * vec3(0.8399999737739563, 1.1699999570846558, 0.70999997854232788), vec3(smoothstep(0.54000002145767212, 0.87000000476837158, detail_6.x * 0.6600000262260437 + stain_2 * 0.40999999642372131 + grain_3 * 0.2199999988079071) * 0.72000002861022949));
}

vec4 stationCausticUV_0(vec2 at_6, float time_6)
{

    vec2 drift_1 = vec2(0.018999999389052391, -0.030999999493360519) * time_6;
    return vec4(at_6 * 0.44600000977516174 + drift_1, at_6.yx * 0.44600000977516174 * 1.3799999952316284 - drift_1 * 0.81000000238418579);
}

float stationCaustic_0(float a_2, float b_1)
{

    return a_2 * b_1 * 1.7999999523162842 + (a_2 + b_1) * 0.54000002145767212;
}

vec3 stationBed_0(vec3 base_0, float depth_0, vec3 bent_1, float gathered_0, float sun_1, float tint_0)
{

    float shimmer_0 = gathered_0 * smoothstep(0.0, 0.34000000357627869, depth_0);
    vec3 clear_0 = exp(- vec3(0.6600000262260437, 0.2800000011920929, 0.18999999761581421) * depth_0 / max(- normalize(bent_1).y, 0.30000001192092896));


    return base_0 * (0.93000000715255737 + shimmer_0) * clear_0 + mix(vec3(0.008999999612569809, 0.15299999713897705, 0.20499999821186066), vec3(0.016000000759959221, 0.4699999988079071, 0.54000002145767212), vec3(sun_1)) * mix(vec3(0.86000001430511475, 1.1699999570846558, 0.82999998331069946), vec3(0.81000000238418579, 0.81999999284744263, 1.1699999570846558), vec3(tint_0)) * (1.0 - clear_0) * (0.74000000953674316 + shimmer_0 * 0.49000000953674316);
}

float stationThickness_0(float kind_0, vec2 uv_2, vec3 base_1)
{

    if(kind_0 == 1.0)
    {

        float _S39 = base_1.y;
        return 1.0399999618530273 - smoothstep(0.039999999105930328, 0.44999998807907104, _S39) * 0.50999999046325684 + (1.0 - smoothstep(-0.004999999888241291, 0.039999999105930328, _S39 - base_1.x)) * 4.0;
    }
    if(kind_0 == 2.0)
    {

        return mix(1.4800000190734863, 0.49000000953674316, uv_2.y);
    }

    if(kind_0 == 3.0)
    {

        return uv_2.x;
    }

    vec2 local_1 = fract(uv_2 * 2.0);
    float center_1 = abs(local_1.x - 0.5);

    float tip_0 = smoothstep(0.039999999105930328, 0.93000000715255737, local_1.y);


    return mix(0.98000001907348633 - tip_0 * 0.34000000357627869 - center_1 * 0.34999999403953552 + (1.0 - smoothstep(0.004999999888241291, 0.026000000536441803, center_1)) * 0.63999998569488525 + smoothstep(0.6600000262260437, 0.93000000715255737, base_1.x) * 0.34000000357627869, mix(1.2799999713897705, 0.31999999284744263, tip_0), step(0.5, uv_2.x) * step(uv_2.y, 0.5));
}

vec3 stationCrown_0(vec3 color_4, float age_2)
{

    return color_4 * mix(vec3(0.62000000476837158, 0.77999997138977051, 0.55000001192092896), vec3(1.4199999570846558, 1.1599999666213989, 0.81999999284744263), vec3(smoothstep(0.15000000596046448, 0.69999998807907104, age_2)));
}

vec4 stationLily_0(vec3 color_5, vec2 blotches_0)
{

    float _S40 = blotches_0.x;

    float _S41 = blotches_0.y;

    return vec4(color_5 * (0.68999999761581421 + _S40 * 0.47999998927116394 + _S41 * 0.11999999731779099 + vec3(0.37000000476837158, -0.44999998807907104, -0.25999999046325684) * smoothstep(0.63999998569488525, 0.87999999523162842, _S40 + _S41 * 0.090000003576278687)), 0.37000000476837158 + _S40 * 0.25999999046325684);
}

vec3 stationTransmission_0(vec3 color_6, float thickness_0)
{

    vec3 pigment_0 = surfaceSaturate_0(color_6);
    return mix(pigment_0, sqrt(pigment_0), vec3(0.54000002145767212)) * exp(- vec3(0.81999999284744263, 0.73000001907348633, 1.9500000476837158) * thickness_0);
}

vec3 stationLeaf_0(vec3 transmission_0, float thickness_1, float behind_0, float ahead_0)
{

    return transmission_0 * exp(- vec3(0.81999999284744263, 0.73000001907348633, 1.9500000476837158) * thickness_1 * 0.41999998688697815 * (1.0 - abs(behind_0))) * max(0.0, (behind_0 + 0.23999999463558197) / 1.2400000095367432) * (0.62999999523162842 + 0.72960001230239868 * pow(max(0.0099999997764825821, 1.2704000473022461 - ahead_0 * 2.0 * 0.51999998092651367), -1.5) * 0.33000001311302185) / 3.1415927410125732;
}

vec3 stationShafts_0(vec3 origin_0, vec3 stride_0, vec2 pixel_2, float reach_1, float alignment_0, bool summer_1)
{
    vec3 _S42 = origin_0 + stride_0 * fract(52.982917785644531 * fract(dot(pixel_2, vec2(0.067110560834407806, 0.0058371499180793762))));

    int i_1 = 0;

    vec3 at_7 = _S42;

    float lit_2 = 0.0;

    for(;;)
    {

        if(i_1 < 32)
        {
        }
        else
        {

            break;
        }

        float lit_3 = lit_2 + compareShadow_0(at_7.xy, at_7.z);
        vec3 at_8 = at_7 + stride_0;

        i_1 = i_1 + 1;

        at_7 = at_8;

        lit_2 = lit_3;

    }

    float air_0 = lit_2 / 32.0 * reach_1 * (0.00052000000141561031 + 1.0 / (0.056000001728534698 + max(0.0, 1.0 - alignment_0)) * 0.00039999998989515007);
    if(summer_1)
    {

        at_7 = vec3(0.93999999761581421, 0.98000001907348633, 0.88999998569488525);

    }
    else
    {

        at_7 = vec3(1.0, 0.55699998140335083, 0.18700000643730164);

    }

    return at_7 * air_0;
}

vec3 stationGlare_0(vec2 place_1, vec2 sun_2, float aspect_0, float visible_0)
{

    vec2 v_1 = (place_1 - sun_2) * vec2(aspect_0, 1.0);
    float l_0 = length(v_1);

    float ghost_0 = length(place_1 - 0.5 + (sun_2 - 0.5) * 0.63999998569488525);


    return (vec3(1.0, 0.46200001239776611, 0.10400000214576721) * (exp(l_0 * -4.9000000953674316) * 0.12800000607967377 + exp(l_0 * -24.0) * 0.51999998092651367) + vec3(1.0, 0.76999998092651367, 0.4699999988079071) * (pow(abs(cos((atan((v_1.y),(v_1.x))) * 5.0 + 0.32499998807907104)), 68.0) * exp(l_0 * -47.0)) * 3.4000000953674316 + vec3(0.0020000000949949026, 0.0030000000260770321, 0.0010000000474974513) * (smoothstep(0.048000000417232513, 0.071999996900558472, ghost_0) * (1.0 - smoothstep(0.071999996900558472, 0.085000000894069672, ghost_0)))) * visible_0;
}

float stationExposure_0(float average_0, bool summer_2, float night_0)
{

    float _S43;
    if(summer_2)
    {

        _S43 = -3.5;

    }
    else
    {

        _S43 = -2.7000000476837158;

    }
    return (exp2((clamp((_S43 - average_0) * 0.34999999403953552, -0.5, 0.69999998807907104) * (1.0 - night_0))));
}

vec3 stationWater_0(vec3 base_2, vec3 reflection_0, vec3 ray_2, vec3 n_5, vec3 sun_3, float visibility_0, float wet_0, bool deep_0, float range_1, vec3 fog_0)
{
    float fresnel_0 = 0.024000000208616257 + pow(1.0 - surfaceSaturate_1(dot(n_5, - ray_2)), 4.6999998092651367) * 0.9570000171661377;

    vec3 color_7;

    if(deep_0)
    {

        color_7 = mix(base_2, reflection_0 * vec3(0.87999999523162842, 0.99000000953674316, 1.0399999618530273), vec3(min(0.93999999761581421, 0.046999998390674591 + fresnel_0 * 0.86000001430511475)));

    }
    else
    {

        color_7 = mix(base_2, mix(base_2 * vec3(0.52999997138977051, 0.5899999737739563, 0.61000001430511475), reflection_0, vec3(min(0.95999997854232788, 0.25 + fresnel_0 * 0.94999998807907104))), vec3(wet_0));

    }

    float _S44 = max(dot(reflect(ray_2, n_5), sun_3), 0.0);

    return mix(color_7 + vec3(1.0, 0.99000000953674316, 0.9100000262260437) * visibility_0 * wet_0 * (pow(_S44, 1860.0) * 17.0 + pow(_S44, 140.0) * 0.67000001668930054), fog_0, vec3(1.0 - exp(range_1 * range_1 * -4.5000000682193786e-05)));
}
