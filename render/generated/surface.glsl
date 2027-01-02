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

vec3 stationSlide_0(vec2 uv_0, float slides_1, float seconds_0, bool summer_0)
{

    float turn_0;
    if(summer_0)
    {

        turn_0 = 0.0;

    }
    else
    {

        turn_0 = seconds_0 / 6.0;

    }

    return vec3(fract((uv_0.x + (floor(turn_0) + smoothstep(0.88333332538604736, 1.0, fract(turn_0)))) / slides_1), uv_0.y, 1.0 / slides_1);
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

vec3 stationTileNormal_0(vec3 mapped_0, vec3 heights_1, vec2 reach_1, vec2 span_0)
{

    vec2 slope_1 = stationTileSlope_0(heights_1, reach_1, span_0);
    return normalize(mapped_0 - vec3(slope_1.x, 0.0, slope_1.y));
}

vec3 stationEmboss_0(vec3 n_1, vec3 across_1, vec3 along_0, vec2 gradient_0)
{

    vec3 a_0 = cross(along_0, n_1);
    float area_0 = dot(across_1, a_0);
    return normalize(n_1 - float((int(sign((area_0))))) * (a_0 * gradient_0.x + cross(n_1, across_1) * gradient_0.y) / max(abs(area_0), 9.99999997475242708e-07));
}

vec2 stationSpiral_0(int tap_0, float turn_1)
{

    float _S3 = float(tap_0);

    float angle_0 = _S3 * 2.3999631404876709 + turn_1;
    return vec2(cos(angle_0), sin(angle_0)) * sqrt((_S3 + 0.5) / 8.0);
}

float stationShadow_0(vec3 clip_0, vec3 lean_0, vec3 axisX_0, vec3 axisY_0, vec3 axisZ_0, vec2 size_0, vec2 pixel_0, float flip_0)
{
    vec2 _S5 = vec2(0.5, 0.5 * flip_0);

    vec2 uv_2 = clip_0.xy * _S5 + 0.5;

    bool _S6;
    if((any(bvec2((lessThan(uv_2,vec2(0.0)))))))
    {

        _S6 = true;

    }
    else
    {

        _S6 = (any(bvec2((greaterThan(uv_2,vec2(1.0))))));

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

        return compareShadow_0(uv_2, clip_0.z + 1.2999999853491317e-05);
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

        float gap_0 = readBlocker_0(ivec2(surfaceSaturate_2(uv_2 + delta_0 * _S11) * (size_0 - 1.0))) - clip_0.z - dot(_S10, delta_0) - 1.2999999853491317e-05;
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
        float lit_1 = lit_0 + compareShadow_0(uv_2 + delta_1 * _S11, clip_0.z + dot(_S10, delta_1) + 1.2999999853491317e-05);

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

vec4 stationSeeded_0(vec2 cell_2)
{

    return fract(stationScramble_0(cell_2 + 2026.0) * vec4(0.99989998340606689, 57.310001373291016, 911.70001220703125, 7919.2998046875));
}

vec4 stationTileUV_0(vec2 grid_1, vec4 own_0)
{

    float pick_0 = floor(own_0.x * 16.0);
    float _S16 = floor(pick_0 * 0.25);
    vec2 _S17 = vec2((ivec2(sign((own_0.yz - 0.5)))));
    return vec4(vec2(pick_0 - 4.0 * _S16, _S16) + ((fract(grid_1) - 0.5) * _S17 + 0.5), _S17) * 0.25;
}

float stationTileVariation_0(vec2 cell_3)
{

    return fract(fract(dot(cell_3, vec2(0.067110002040863037, 0.53060001134872437))) * 52.981998443603516);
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

float stationWear_0(float scan_0, float roughness_2, float metal_1, bool summer_1)
{

    if(summer_1)
    {

        return 1.0;
    }

    bool _S18;
    if(scan_0 > 63.0)
    {

        _S18 = scan_0 <= 89.0;

    }
    else
    {

        _S18 = false;

    }

    if(_S18)
    {

        return 0.20000000298023224;
    }

    if(scan_0 <= 41.0)
    {

        _S18 = roughness_2 < 0.5;

    }
    else
    {

        _S18 = false;

    }

    if(_S18)
    {

        return 0.30000001192092896;
    }

    if(scan_0 <= 63.0)
    {

        if(scan_0 > 41.0)
        {

            _S18 = true;

        }
        else
        {

            _S18 = metal_1 <= 0.20000000298023224;

        }

    }
    else
    {

        _S18 = false;

    }

    float _S19;

    if(_S18)
    {

        _S19 = 0.5;

    }
    else
    {

        _S19 = 1.0;

    }

    return _S19;
}

vec3 stationVariation_0(vec3 at_2, float kind_0, float seed_0)
{
    float patches_0 = stationNoise_0((at_2.xz + at_2.y * vec2(0.37000000476837158, -0.61000001430511475) + kind_0 * vec2(17.299999237060547, 5.9000000953674316) + seed_0) * 0.80000001192092896) * 7.0;
    return vec3(floor(patches_0), smoothstep(0.34999999403953552, 0.64999997615814209, fract(patches_0)), 0.97500002384185791 + 0.42500001192092896 * sin(patches_0 * 1.7000000476837158 + kind_0));
}

vec2 stationScanFrame_0(vec3 at_3, vec3 geometric_0, out vec3 right_0, out vec3 up_0)
{

    bool floorFace_0 = (abs(geometric_0.y)) > 0.62000000476837158;

    bool _S20;
    if((abs(geometric_0.x)) > 0.69999998807907104)
    {

        _S20 = !floorFace_0;

    }
    else
    {

        _S20 = false;

    }

    vec3 _S21;

    if(_S20)
    {

        _S21 = vec3(0.0, 0.0, 1.0);

    }
    else
    {

        _S21 = vec3(1.0, 0.0, 0.0);

    }

    right_0 = _S21;
    if(floorFace_0)
    {

        _S21 = vec3(0.0, 0.0, 1.0);

    }
    else
    {

        _S21 = vec3(0.0, 1.0, 0.0);

    }

    up_0 = _S21;
    return vec2(dot(at_3, right_0), dot(at_3, _S21)) / 1.3999999761581421;
}

float stationScanRange_0(vec2 dx_1, vec2 dy_1, bool mirror_0)
{

    float pixel_1 = min(length(dx_1), length(dy_1)) * 1.3999999761581421;

    float _S22;
    if(mirror_0)
    {

        _S22 = 0.0;

    }
    else
    {

        _S22 = 1.0 - smoothstep(0.0024999999441206455, 0.0099999997764825821, pixel_1);

    }

    return _S22;
}

float stationRelief_0(float scan_1)
{

    float _S23;
    if(scan_1 <= 41.0)
    {

        _S23 = 0.059999998658895493;

    }
    else
    {

        if(scan_1 <= 63.0)
        {

            _S23 = 0.34999999403953552;

        }
        else
        {

            _S23 = 1.0;

        }

    }

    return _S23;
}

float stationDepth_0(float strength_0, float near_0, float relief_1, float metal_2)
{

    return 0.010999999940395355 * strength_0 * near_0 * relief_1 * (1.0 - 0.85000002384185791 * surfaceSaturate_1(metal_2 * 1.6000000238418579));
}

vec4 stationScan_0(float scan_2, vec3 sampleHeights_0, vec3 fine_1, float strength_1, float near_1, float metal_3, float rough_0)
{

    float relief_2 = stationRelief_0(scan_2);
    float _S24 = sampleHeights_0.x;

    float detail_0 = _S24 - 0.5;
    vec2 slope_2 = sampleHeights_0.yz - _S24;
    bool _S25 = scan_2 >= 105.0;

    vec2 slope_3;

    float detail_1;

    if(_S25)
    {

        slope_3 = slope_2 * 3.2914285659790039;

        detail_1 = detail_0;

    }
    else
    {
        float _S26 = fine_1.x;

        float detail_2 = detail_0 + (_S26 - 0.5) * 0.44999998807907104 * near_1 * relief_2;

        slope_3 = slope_2 * (0.40000000596046448 + near_1 * relief_2 * 1.6000000238418579) + (fine_1.yz - _S26) * 0.69999998807907104 * near_1 * relief_2;

        detail_1 = detail_2;

    }

    vec2 slope_4 = slope_3 * (strength_1 * (1.0 - metal_3 * 0.60000002384185791));
    float hollow_0 = 1.0 - near_1 * relief_2 * strength_1 * 0.5 * smoothstep(0.019999999552965164, 0.30000001192092896, - detail_1) * (1.0 - metal_3 * 0.69999998807907104);

    float contrast_0;
    if(_S25)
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
    float _S27 = detail_1 * strength_1;

    float gain_0 = max(1.0 + _S27 * contrast_0, 0.10000000149011612) * hollow_0;
    vec2 _S28 = slope_4 * 0.94999998807907104;

    if(scan_2 <= 41.0)
    {

        detail_1 = 0.89999997615814209;

    }
    else
    {

        detail_1 = 0.60000002384185791;

    }

    return vec4(_S28, gain_0, clamp(rough_0 - _S27 * detail_1, 0.059999998658895493, 1.0));
}

vec2 stationWeatherUV_0(vec3 p_1, vec3 normal_0)
{

    if((abs(normal_0.y)) > 0.68000000715255737)
    {

        return p_1.xz;
    }

    float _S29;
    if((abs(normal_0.x)) > 0.69999998807907104)
    {

        _S29 = p_1.z;

    }
    else
    {

        _S29 = p_1.x;

    }

    return vec2(_S29, - p_1.y);
}

vec4 stationDecay_0(vec3 detail_3, float stain_0, float runs_0, float grain_0, float metal_4, float height_1, float facing_0, float wear_0)
{

    float damage_0 = stain_0 * 0.57999998331069946 + detail_3.x * 0.34999999403953552 + runs_0 * 0.25999999046325684 + detail_3.z * 0.075999997556209564 + 0.052000001072883606 + grain_0 * 0.62999999523162842;
    float solid_0 = smoothstep(0.079999998211860657, 0.51999998092651367, metal_4);
    float loss_0 = smoothstep(0.76999998092651367, 1.0800000429153442, damage_0 + solid_0 * 0.078000001609325409);

    float growth_0 = smoothstep(0.92000001668930054, 1.2100000381469727, damage_0 + (1.0 - smoothstep(0.05000000074505806, 0.88999998569488525, abs(height_1))) * 0.34799998998641968 + step(0.68000000715255737, facing_0) * 0.14100000262260437);
    float corrosion_0 = clamp(0.070000000298023224 + solid_0 * 0.8399999737739563 + step(2.7999999523162842, height_1) * 0.25999999046325684, 0.0, 0.88999998569488525);
    bool _S30 = wear_0 == 2.0;

    float _S31;

    if(_S30)
    {

        _S31 = loss_0 * 0.4699999988079071;

    }
    else
    {

        _S31 = loss_0;

    }

    float _S32;

    if(_S30)
    {

        _S32 = 0.30000001192092896;

    }
    else
    {

        _S32 = corrosion_0;

    }

    return vec4(damage_0, _S31, growth_0, _S32);
}

vec2 stationWeather_0(float metal_5, float detail_4, float flaked_0)
{
    return vec2(clamp(0.6600000262260437 + detail_4 * 0.27000001072883606 - smoothstep(0.079999998211860657, 0.51999998092651367, metal_5) * 0.14000000059604645, 0.4699999988079071, 1.0), metal_5 * 0.23999999463558197 * (1.0 - flaked_0));
}

vec3 stationRuin_0(vec3 color_2, vec4 decay_0, float detail_5, float grain_1, float seam_0, float flaked_1, vec3 oxide_0, vec3 green_0, float wear_1)
{

    vec3 _S33 = pow(max(mix(color_2, vec3(dot(color_2, vec3(0.25999999046325684, 0.60000002384185791, 0.14000000059604645))), vec3(0.43000000715255737)), vec3(0.0010000000474974513)), vec3(0.8399999737739563)) * vec3(0.88999998569488525, 0.93000000715255737, 0.88700002431869507);

    float _S34;

    if(wear_1 == 2.0)
    {

        _S34 = 1.1399999856948853;

    }
    else
    {

        _S34 = 1.0;

    }



    return mix(mix(_S33 * _S34, mix(vec3(0.11500000208616257, 0.12399999797344208, 0.10300000011920929) * (grain_1 * 4.0 + 0.5), oxide_0, vec3(decay_0.w)), vec3(flaked_1)) * clamp(0.88999998569488525 + grain_1 * 0.2199999988079071 + detail_5 * 0.25999999046325684 - smoothstep(0.4699999988079071, 0.99000000953674316, decay_0.x) * 0.34999999403953552 - seam_0 * 0.25, 0.14000000059604645, 1.0499999523162842), green_0, vec3(decay_0.z * 0.93999999761581421));
}

float stationPatchIndex_0(vec2 at_4)
{

    return stationNoise_0(at_4 * 0.33000001311302185) * 8.0;
}

vec4 stationPatches_0(float index_0)
{

    float first_0 = floor(index_0) + 2026.0;
    float _S35 = first_0 + 1.0;

    return sin(vec4(3.0, 7.0, 3.0, 7.0) * vec4(first_0, first_0, _S35, _S35));
}

vec4 stationGrowth_0(float x_4, float margin_0, float stain_1, float detail_6, float grain_2, float mudHeight_0)
{

    float edge_0 = abs(x_4);

    float _S36 = abs(margin_0);
    float _S37 = mudHeight_0 - 0.5;

    float growth_1 = smoothstep(0.62300002574920654, 0.85100001096725464, stain_1 * 0.56999999284744263 + detail_6 * 0.46000000834465027 + grain_2 * 0.68999999761581421 + (1.0 - smoothstep(0.20999999344348907, 1.2300000190734863, min(edge_0, abs(edge_0 - 3.8599998950958252)))) * 0.28999999165534973 + (1.0 - smoothstep(0.014999999664723873, 0.34999999403953552, _S36)) * 0.31000000238418579 + _S37 * 0.23999999463558197);

    float mud_0 = smoothstep(0.51999998092651367, 0.63999998569488525, stain_1 + _S37 * 0.20000000298023224);

    return vec4(growth_1, smoothstep(-0.02199999988079071, 0.090999998152256012, margin_0), mud_0, growth_1 * mud_0 * (1.0 - smoothstep(0.0, 0.5, _S36)));
}

vec3 stationMoss_0(vec3 sprigs_0, float detail_7, float grain_3)
{
    return mix(sprigs_0 * vec3(1.0800000429153442, 1.7699999809265137, 0.93999999761581421), vec3(0.097999997437000275, 0.23299999535083771, 0.018999999389052391) * (0.25999999046325684 + detail_7 * 0.85000002384185791 + grain_3 * 2.2400000095367432), vec3(0.43000000715255737));
}

float stationFlakes_0(float grain_4, float detail_8, float flaked_2, float seam_1)
{

    return grain_4 * 0.0020000000949949026 + detail_8 * 0.00139999995008111 + flaked_2 * 0.00085000001126900315 - seam_1 * 0.0020000000949949026;
}

vec4 stationSoil_0(vec3 base_0, vec4 earth_0, vec3 moss_0, vec4 cover_0, float detail_9, float seam_2, float flakes_0)
{

    float _S38 = cover_0.z;
    float _S39 = cover_0.x;

    float _S40 = cover_0.y;

    vec3 color_3 = mix(base_0 * 1.2699999809265137 * (0.56999999284744263 + detail_9), mix(moss_0, earth_0.xyz * vec3(1.25, 1.2000000476837158, 1.1000000238418579), vec3(_S38)) * (1.0 - cover_0.w * 0.44999998807907104), vec3(_S39 * (1.0 - _S40 * 0.81000000238418579))) * (1.0 - seam_2 * 0.81000000238418579);

    return vec4(color_3, (flakes_0 + _S39 * (0.0060000000521540642 + earth_0.w * _S38 * 0.014000000432133675) + dot(color_3, vec3(0.30000001192092896, 0.62000000476837158, 0.079999998211860657)) * 0.0060000000521540642 - seam_2 * 0.008999999612569809) * (1.0 - _S40 * 0.69999998807907104));
}

vec2 stationSoilFinish_0(float metal_6, float flaked_3, float cover_1)
{

    return vec2(0.89999997615814209 - cover_1 * 0.5, metal_6 * 0.23999999463558197 * (1.0 - flaked_3));
}

vec3 stationSteel_0(vec3 p_2, vec3 n_3, float pixel_2)
{

    float across_2 = p_2.y - p_2.x * float((int(sign((n_3.x + 0.0010000000474974513)))));
    float _S41 = p_2.z;

    float lines_1 = (stationNoise_0(vec2(_S41 * 9.0, across_2 * 2900.0)) - 0.5) * (1.0 - smoothstep(9.9999997473787516e-05, 0.00039999998989515007, pixel_2)) + (stationNoise_0(vec2(_S41 * 3.0999999046325684 + 40.0, across_2 * 460.0)) - 0.5) * (1.0 - smoothstep(0.00079999997979030013, 0.0030000000260770321, pixel_2));
    float slid_0 = smoothstep(0.55000001192092896, 0.85000002384185791, stationNoise_0(vec2(_S41 * 95.0, across_2 * 4.0 + 7.0))) * smoothstep(0.30000001192092896, 0.89999997615814209, n_3.y);

    float _S42 = 0.11999999731779099 * stationNoise_0(p_2.zy * 31.0 + p_2.xx * 31.0);

    return vec3(1.0 + 0.15999999642372131 * lines_1 + 0.2199999988079071 * slid_0 - _S42, _S42 + 0.079999998211860657 * lines_1 - 0.10000000149011612 * slid_0, lines_1 * 0.15999999642372131);
}

vec4 stationMirror_0(vec3 ray_0, vec3 n_4, float roughness_3)
{

    float r2_0 = roughness_3 * roughness_3;
    return vec4(normalize(mix(reflect(ray_0, n_4), n_4, vec3(r2_0 * r2_0))), roughness_3 * (2.0 - roughness_3));
}

float stationCoating_0(float metal_7, float rough_1)
{

    return (1.0 - smoothstep(0.30000001192092896, 0.40000000596046448, metal_7)) * (1.0 - smoothstep(0.41999998688697815, 0.51999998092651367, rough_1));
}

vec2 stationCoat_0(float strength_2, float nv_0, float vh_0)
{

    return strength_2 * (0.039999999105930328 + 0.95999997854232788 * pow(1.0 - surfaceSaturate_2(vec2(nv_0, vh_0)), vec2(5.0)));
}

vec3 stationDrowned_0(vec3 position_1, vec3 color_4, vec3 detail_10, float stain_2, float grain_5, float runs_1, vec3 oxide_1, vec3 green_1)
{
    float center_0 = abs(abs(position_1.x) - 5.9899997711181641);

    bool _S43;
    if((abs(center_0 - 0.56749999523162842)) < 0.082999996840953827)
    {

        _S43 = (position_1.y) > -1.2699999809265137;

    }
    else
    {

        _S43 = false;

    }

    if(_S43)
    {
        return mix(mix(vec3(0.17000000178813934, 0.061999998986721039, 0.018999999389052391), vec3(0.50999999046325684, 0.23999999463558197, 0.078000001609325409), vec3(detail_10.x * 0.6600000262260437 + detail_10.z * 0.23999999463558197)), oxide_1, vec3(0.47999998927116394)) * (0.74000000953674316 + grain_5 + stain_2 * 0.23999999463558197);
    }

    return mix(mix(color_4 * vec3(1.4700000286102295, 1.3400000333786011, 1.1399999856948853), mix(color_4 * vec3(1.3700000047683716, 1.0099999904632568, 0.75999999046325684), oxide_1, vec3(0.18000000715255737)) * (0.57999998331069946 + runs_1 * 0.6600000262260437 + detail_10.z * 0.15999999642372131), vec3(step(abs(fract(position_1.z / 0.625) - 0.5), 0.19900000095367432) * step(center_0, 1.0449999570846558))), green_1 * vec3(0.8399999737739563, 1.1699999570846558, 0.70999997854232788), vec3(smoothstep(0.54000002145767212, 0.87000000476837158, detail_10.x * 0.6600000262260437 + stain_2 * 0.40999999642372131 + grain_5 * 0.2199999988079071) * 0.72000002861022949));
}

float stationTrackBed_0(vec3 p_3)
{

    float x_5 = abs(p_3.x);
    return smoothstep(0.0020000000949949026, 0.029999999329447746, min(x_5 - 4.25, 8.3500003814697266 - x_5)) * step(p_3.y, -1.0700000524520874);
}

float stationRoomChance_0(float room_0, float i_1)
{

    return fract(sin(room_0 * 12.989800453186035 + i_1 * 78.233001708984375) * 43758.546875);
}

vec4 stationWindow_0(vec2 uv_3, vec2 footprint_1, vec3 normal_1, vec3 viewRay_0, float room_1, float metal_8, float lamp_0, out vec3 emission_0)
{
    vec3 _S44 = vec3(ivec3(0));

    emission_0 = _S44;
    float glass_0 = smoothstep(0.25, 0.41999998688697815, metal_8) * step(abs(normal_1.y), 0.5);
    if(glass_0 == 0.0)
    {

        return vec4(ivec4(0));
    }
    vec3 ray_1 = vec3(dot(viewRay_0, normalize(cross(vec3(0.0, 1.0, 0.0), normal_1))), viewRay_0.y, max(- dot(viewRay_0, normal_1), 0.019999999552965164));
    float row_1 = floor((1.0 - uv_3.y) * 8.0);

    bool is_office_0;
    if(row_1 == 1.0)
    {

        is_office_0 = true;

    }
    else
    {

        is_office_0 = row_1 == 3.0;

    }

    if(is_office_0)
    {

        is_office_0 = true;

    }
    else
    {

        is_office_0 = row_1 == 6.0;

    }
    float lit_2 = smoothstep(0.019999999552965164, 0.20000000298023224, lamp_0);
    float pixel_3 = max(footprint_1.x, footprint_1.y) * 8.0;

    const vec3 ROOM_0 = vec3(3.0999999046325684, 3.0999999046325684, 3.7999999523162842);


    vec3 step_in_0 = ray_1 / ROOM_0;
    const vec3 _S45 = vec3(9.9999997473787516e-05);

    vec3 d_0 = mix(step_in_0, _S45, lessThan(abs(step_in_0),_S45));
    vec3 entry_0 = vec3(fract(uv_3 * 8.0), 0.0);
    vec3 to_wall_0 = (step(_S44, d_0) - entry_0) / d_0;
    float _S46 = to_wall_0.y;

    float _S47 = to_wall_0.z;

    float _S48 = min(to_wall_0.x, min(_S46, _S47));
    vec3 hit_0 = entry_0 + d_0 * _S48;

    vec3 plaster_0 = mix(vec3(0.75999999046325684, 0.69999998807907104, 0.60000002384185791), vec3(0.60000002384185791, 0.6600000262260437, 0.64999997615814209), vec3(stationRoomChance_0(room_1, 1.0)));
    vec3 _S49 = plaster_0 * 0.85000002384185791;

    bool is_covered_0;

    vec3 color_5;
    if(_S48 == _S46)
    {

        if((d_0.y) > 0.0)
        {

            color_5 = vec3(0.80000001192092896);

        }
        else
        {

            if(is_office_0)
            {

                color_5 = vec3(0.27000001072883606, 0.30000001192092896, 0.33000001311302185);

            }
            else
            {

                color_5 = vec3(0.36000001430511475, 0.2199999988079071, 0.11999999731779099);

            }

        }

    }
    else
    {

        if(_S48 == _S47)
        {
            float left_0 = 0.10000000149011612 + 0.5 * stationRoomChance_0(room_1, 2.0);
            float tall_0 = 0.44999998807907104 + 0.30000001192092896 * stationRoomChance_0(room_1, 3.0);
            float _S50 = hit_0.x;

            if(_S50 > left_0)
            {

                is_covered_0 = _S50 < (left_0 + 0.30000001192092896);

            }
            else
            {

                is_covered_0 = false;

            }

            if(is_covered_0)
            {

                is_covered_0 = (hit_0.y) < tall_0;

            }
            else
            {

                is_covered_0 = false;

            }
            vec2 picture_0 = abs(vec2(_S50 - fract(left_0 + 0.55000001192092896), hit_0.y - 0.57999998331069946)) - vec2(0.090000003576278687, 0.070000000298023224);
            if(is_covered_0)
            {

                color_5 = vec3(0.25, 0.15999999642372131, 0.10000000149011612) + 0.20000000298023224 * stationRoomChance_0(room_1, 4.0);

            }
            else
            {

                color_5 = plaster_0;

            }
            if((max(picture_0.x, picture_0.y)) < 0.0)
            {

                color_5 = vec3(0.20000000298023224, 0.30000001192092896, 0.37999999523162842);

            }

        }
        else
        {

            color_5 = _S49;

        }

    }

    float _S51 = d_0.z;

    vec3 place_0 = entry_0 + d_0 * (0.5 / _S51);

    vec3 hit_1;
    if((0.5 / _S51) < _S48)
    {

        float from_middle_0 = abs(place_0.x - 0.30000001192092896 - 0.40000000596046448 * stationRoomChance_0(room_1, 5.0));
        if(from_middle_0 < 0.25999999046325684)
        {

            is_covered_0 = (place_0.y) < 0.25999999046325684;

        }
        else
        {

            is_covered_0 = false;

        }

        float _S52 = from_middle_0 - 0.10000000149011612;

        float _S53 = abs(place_0.y - 0.33000001311302185) - 0.070000000298023224;

        bool _S54;
        if(is_covered_0)
        {

            _S54 = true;

        }
        else
        {

            _S54 = (max(_S52, _S53)) < 0.0;

        }

        if(_S54)
        {
            if(is_covered_0)
            {

                color_5 = mix(vec3(0.30000001192092896, 0.12999999523162842, 0.090000003576278687), vec3(0.12999999523162842, 0.18000000715255737, 0.25), vec3(stationRoomChance_0(room_1, 6.0)));

            }
            else
            {

                color_5 = vec3(0.079999998211860657, 0.11999999731779099, 0.059999998658895493);

            }

            hit_1 = place_0;

        }
        else
        {

            hit_1 = hit_0;

        }

    }
    else
    {

        hit_1 = hit_0;

    }

    vec3 away_0 = (hit_1 - vec3(0.5, 0.94999998807907104, 0.5)) * ROOM_0;

    vec3 light_0;
    if(is_office_0)
    {

        light_0 = vec3(1.0, 0.77999997138977051, 0.51999998092651367);

    }
    else
    {

        light_0 = vec3(1.0, 0.51999998092651367, 0.20000000298023224);

    }

    vec3 bulb_0 = light_0 * lit_2;

    vec3 light_1 = color_5 * bulb_0 * 2.5999999046325684 / (0.69999998807907104 + dot(away_0, away_0)) + bulb_0 * 2.0 * step(length(away_0.xz), 0.30000001192092896) * step(0.99000000953674316, hit_1.y);
    vec3 color_6 = color_5 * (0.55000001192092896 * exp(-2.0 * hit_1.z));


    vec3 cloth_0 = entry_0 + d_0 * (0.05000000074505806 / _S51);
    float detail_11 = 1.0 - smoothstep(0.0040000001899898052, 0.016000000759959221, pixel_3);

    float drawn_0;
    if((stationRoomChance_0(room_1, 8.0)) < 0.25)
    {

        drawn_0 = 1.0;

    }
    else
    {

        drawn_0 = 0.10000000149011612 + 0.2199999988079071 * stationRoomChance_0(room_1, 7.0);

    }
    if(is_office_0)
    {

        is_covered_0 = (1.0 - cloth_0.y) < (0.15999999642372131 + 0.60000002384185791 * stationRoomChance_0(room_1, 7.0));

    }
    else
    {

        is_covered_0 = (abs(cloth_0.x - 0.5)) > (0.5 - drawn_0);

    }
    if(is_covered_0)
    {

        float wave_0;
        if(is_office_0)
        {

            wave_0 = sin(cloth_0.y * 210.0);

        }
        else
        {

            float _S55 = cloth_0.x;

            wave_0 = sin(_S55 * 95.0 + 2.0 * sin(_S55 * 23.0));

        }
        vec3 fabric_0 = mix(vec3(0.62000000476837158, 0.56999999284744263, 0.47999998927116394), vec3(0.4699999988079071, 0.52999997138977051, 0.51999998092651367), vec3(stationRoomChance_0(room_1, 9.0))) * (0.80000001192092896 + 0.20000000298023224 * wave_0 * detail_11);
        vec3 _S56 = fabric_0 * 0.60000002384185791;

        light_0 = fabric_0 * bulb_0 * 0.80000001192092896;

        color_5 = _S56;

    }
    else
    {

        light_0 = light_1;

        color_5 = color_6;

    }

    emission_0 = light_0 * glass_0 * 0.86000001430511475;
    return vec4(color_5, glass_0);
}

float stationThickness_0(float kind_1, vec2 uv_4, vec3 base_1)
{

    if(kind_1 == 1.0)
    {

        float _S57 = base_1.y;
        return 1.0399999618530273 - smoothstep(0.039999999105930328, 0.44999998807907104, _S57) * 0.50999999046325684 + (1.0 - smoothstep(-0.004999999888241291, 0.039999999105930328, _S57 - base_1.x)) * 4.0;
    }
    if(kind_1 == 2.0)
    {

        return mix(1.4800000190734863, 0.49000000953674316, uv_4.y);
    }

    if(kind_1 == 3.0)
    {

        return uv_4.x;
    }

    vec2 local_1 = fract(uv_4 * 2.0);
    float center_1 = abs(local_1.x - 0.5);

    float tip_0 = smoothstep(0.039999999105930328, 0.93000000715255737, local_1.y);


    return mix(0.98000001907348633 - tip_0 * 0.34000000357627869 - center_1 * 0.34999999403953552 + (1.0 - smoothstep(0.004999999888241291, 0.026000000536441803, center_1)) * 0.63999998569488525 + smoothstep(0.6600000262260437, 0.93000000715255737, base_1.x) * 0.34000000357627869, mix(1.2799999713897705, 0.31999999284744263, tip_0), step(0.5, uv_4.x) * step(uv_4.y, 0.5));
}

vec2 stationLeafOptics_0(float kind_2, vec2 uv_5, vec3 base_2, bool distant_0)
{

    if(distant_0)
    {

        return vec2(0.94999998807907104, 1.0);
    }

    if(kind_2 == 4.0)
    {

        return vec2(0.86000001430511475, 1.0);
    }

    float _S58 = stationThickness_0(kind_2, uv_5, base_2);

    float _S59;

    if(kind_2 >= 2.0)
    {

        _S59 = 1.0;

    }
    else
    {

        _S59 = 0.0;

    }

    return vec2(_S58, _S59);
}

vec2 stationLeafUV_0(vec3 p_4, bool crown_0)
{

    vec2 _S60;
    if(crown_0)
    {

        _S60 = p_4.xz * 0.046999998390674591 + p_4.yy * 0.030999999493360519;

    }
    else
    {

        _S60 = p_4.xz * 4.4699997901916504;

    }

    return _S60;
}

vec3 stationCrown_0(vec3 color_7, float age_0)
{

    return color_7 * mix(vec3(0.62000000476837158, 0.77999997138977051, 0.55000001192092896), vec3(1.4199999570846558, 1.1599999666213989, 0.81999999284744263), vec3(smoothstep(0.15000000596046448, 0.69999998807907104, age_0)));
}

vec4 stationLily_0(vec3 color_8, vec2 blotches_0)
{

    float _S61 = blotches_0.x;

    float _S62 = blotches_0.y;

    return vec4(color_8 * (0.68999999761581421 + _S61 * 0.47999998927116394 + _S62 * 0.11999999731779099 + vec3(0.37000000476837158, -0.44999998807907104, -0.25999999046325684) * smoothstep(0.63999998569488525, 0.87999999523162842, _S61 + _S62 * 0.090000003576278687)), 0.37000000476837158 + _S61 * 0.25999999046325684);
}

vec4 stationLeafFinish_0(vec3 color_9, float rough_2, float kind_3, bool crown_1, bool distant_1, vec2 variation_1)
{

    if(distant_1)
    {

        return vec4(color_9, 0.80000001192092896);
    }

    if(crown_1)
    {

        return vec4(stationCrown_0(color_9, variation_1.x), rough_2);
    }

    if(kind_3 == 3.0)
    {

        return stationLily_0(color_9, variation_1);
    }

    return vec4(color_9, rough_2);
}

vec3 stationTransmission_0(vec3 color_10, float thickness_0)
{

    vec3 pigment_0 = surfaceSaturate_0(color_10);
    return mix(pigment_0, sqrt(pigment_0), vec3(0.54000002145767212)) * exp(- vec3(0.81999999284744263, 0.73000001907348633, 1.9500000476837158) * thickness_0);
}

vec3 stationLeafBounce_0(vec3 light_2, vec3 transmission_0)
{

    return light_2 * transmission_0 * 0.46000000834465027;
}

vec3 stationLeaf_0(vec3 transmission_1, float thickness_1, float behind_0, float ahead_0)
{

    return transmission_1 * exp(- vec3(0.81999999284744263, 0.73000001907348633, 1.9500000476837158) * thickness_1 * 0.41999998688697815 * (1.0 - abs(behind_0))) * max(0.0, (behind_0 + 0.23999999463558197) / 1.2400000095367432) * (0.62999999523162842 + 0.72960001230239868 * pow(max(0.0099999997764825821, 1.2704000473022461 - ahead_0 * 2.0 * 0.51999998092651367), -1.5) * 0.33000001311302185) / 3.1415927410125732;
}

vec3 stationLeafSun_0(vec3 transmission_2, float thickness_2, vec3 normal_2, vec3 sun_1, vec3 ray_2)
{

    return stationLeaf_0(transmission_2, thickness_2, - dot(normal_2, sun_1), dot(ray_2, sun_1));
}

vec3 stationLeafLight_0(vec3 color_11, float thickness_3, vec3 n_5, vec3 sun_2, vec3 ray_3, vec3 arriving_0, vec3 probe_0, out vec3 bounce_0)
{
    vec3 through_0 = stationTransmission_0(color_11, thickness_3);
    bounce_0 = stationLeafBounce_0(probe_0, through_0);
    return arriving_0 * stationLeafSun_0(through_0, thickness_3, n_5, sun_2, ray_3);
}

vec3 stationShafts_0(vec3 origin_0, vec3 stride_0, vec2 pixel_4, float reach_2, float alignment_0, bool summer_2)
{
    vec3 _S63 = origin_0 + stride_0 * fract(52.982917785644531 * fract(dot(pixel_4, vec2(0.067110560834407806, 0.0058371499180793762))));

    int i_2 = 0;

    vec3 at_5 = _S63;

    float lit_3 = 0.0;

    for(;;)
    {

        if(i_2 < 32)
        {
        }
        else
        {

            break;
        }

        float lit_4 = lit_3 + compareShadow_0(at_5.xy, at_5.z);
        vec3 at_6 = at_5 + stride_0;

        i_2 = i_2 + 1;

        at_5 = at_6;

        lit_3 = lit_4;

    }

    float air_0 = lit_3 / 32.0 * reach_2 * (0.00052000000141561031 + 1.0 / (0.056000001728534698 + max(0.0, 1.0 - alignment_0)) * 0.00039999998989515007);
    if(summer_2)
    {

        at_5 = vec3(0.93999999761581421, 0.98000001907348633, 0.88999998569488525);

    }
    else
    {

        at_5 = vec3(1.0, 0.55699998140335083, 0.18700000643730164);

    }

    return at_5 * air_0;
}

vec3 stationGlare_0(vec2 place_1, vec2 sun_3, float aspect_0, float visible_0)
{

    vec2 v_0 = (place_1 - sun_3) * vec2(aspect_0, 1.0);
    float l_0 = length(v_0);

    float ghost_0 = length(place_1 - 0.5 + (sun_3 - 0.5) * 0.63999998569488525);


    return (vec3(1.0, 0.46200001239776611, 0.10400000214576721) * (exp(l_0 * -4.9000000953674316) * 0.12800000607967377 + exp(l_0 * -24.0) * 0.51999998092651367) + vec3(1.0, 0.76999998092651367, 0.4699999988079071) * (pow(abs(cos((atan((v_0.y),(v_0.x))) * 5.0 + 0.32499998807907104)), 68.0) * exp(l_0 * -47.0)) * 3.4000000953674316 + vec3(0.0020000000949949026, 0.0030000000260770321, 0.0010000000474974513) * (smoothstep(0.048000000417232513, 0.071999996900558472, ghost_0) * (1.0 - smoothstep(0.071999996900558472, 0.085000000894069672, ghost_0)))) * visible_0;
}

float stationExposure_0(float average_0, bool summer_3, float night_0)
{

    float _S64;
    if(summer_3)
    {

        _S64 = -3.5;

    }
    else
    {

        _S64 = -2.7000000476837158;

    }
    return (exp2((clamp((_S64 - average_0) * 0.34999999403953552, -0.5, 0.69999998807907104) * (1.0 - night_0))));
}

vec4 stationGlass_0(vec3 lit_5, vec3 mirrored_0, float opacity_1, float roughness_4, float facing_1)
{
    float face_0 = 0.039999999105930328 + 0.95999997854232788 * pow(1.0 - surfaceSaturate_1(facing_1), 5.0);
    float reflected_0 = (1.0 - smoothstep(0.20000000298023224, 0.31999999284744263, roughness_4)) * 2.0 * face_0 / (1.0 + face_0) * (1.0 - opacity_1);
    float covered_0 = opacity_1 + reflected_0;
    return vec4((lit_5 * opacity_1 + mirrored_0 * reflected_0) / max(covered_0, 9.9999997473787516e-05), covered_0);
}
