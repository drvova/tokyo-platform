float surfaceSaturate_0(float x_0)
{

    return clamp(x_0, 0.0, 1.0);
}

vec2 surfaceSaturate_1(vec2 x_1)
{

    return clamp(x_1, vec2(0.0), vec2(1.0));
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
    vec3 n_1 = normalize(lean_0);
    vec3 local_0 = vec3(dot(n_1, axisX_0), dot(n_1, axisY_0), dot(n_1, axisZ_0)) / vec3(_S7, _S8, _S9);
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

        float gap_0 = readBlocker_0(ivec2(surfaceSaturate_1(uv_1 + delta_0 * _S11) * (size_0 - 1.0))) - clip_0.z - dot(_S10, delta_0) - 1.2999999853491317e-05;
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

float stationGrout_0(vec2 grid_0, vec2 footprint_0)
{

    vec2 blur_0 = min(footprint_0, vec2(0.2800000011920929)) * 0.5;

    vec2 lines_0 = 1.0 - smoothstep(vec2(0.0030000000260770321, 0.0010000000474974513) - blur_0, vec2(0.008999999612569809, 0.004999999888241291) + blur_0, 0.5 - abs(fract(grid_0) - 0.5));
    return max(lines_0.x, lines_0.y);
}

vec4 stationPaving_0(vec3 color_0, float roughness_0, float x_2, float variation_0, float grout_0, float pits_0, float dirt_0, float scuffs_0, vec2 relief_0)
{
    float broken_0 = (1.0 - grout_0) * (1.0 - smoothstep(0.60000002384185791, 0.75999999046325684, relief_0.x));

    return vec4(color_0 * (vec3(0.95999997854232788, 0.99000000953674316, 1.0) * (0.875 + variation_0 * 0.20000000298023224)) * (0.97000002861022949 + clamp((pits_0 - 0.1080000028014183) * 1.1200000047683716, -0.12999999523162842, 0.20999999344348907)) * clamp(scuffs_0 * 1.0499999523162842 - 0.05000000074505806, 0.2800000011920929, 1.0) * mix(0.9649999737739563, 1.125, smoothstep(0.059999998658895493, 0.28999999165534973, dirt_0)) * (1.0 - (1.0 - smoothstep(0.0, 0.43000000715255737, abs(abs(x_2) - 3.0))) * 0.2199999988079071) * ((1.0 - grout_0 * 0.60000002384185791) * (1.0 + broken_0 * 0.15999999642372131) * mix(0.34999999403953552, 1.0, relief_0.y)), clamp(roughness_0 - 0.10499999672174454 + variation_0 * 0.071999996900558472 + grout_0 * 0.34999999403953552 + abs(pits_0 - 0.090000003576278687) * 0.34000000357627869 + (1.0 - scuffs_0) * 0.36000001430511475 + broken_0 * 0.30000001192092896, 0.31999999284744263, 0.93999999761581421));
}

vec4 stationPaint_0(vec3 color_1, float roughness_1, float metal_0, float height_0, float fine_0, float stains_0, float cracks_0, float coating_0)
{

    float bare_0 = smoothstep(0.46000000834465027, 0.69999998807907104, coating_0);
    float pits_1 = smoothstep(0.20999999344348907, 0.51999998092651367, fine_0 * 1.2000000476837158 + stains_0 * 0.30000001192092896) * bare_0 * 0.60000002384185791;



    return vec4(mix(color_1 * mix(1.0, clamp(0.86000001430511475 + min(0.31000000238418579, fine_0) * 0.8399999737739563 + (stains_0 - 0.10999999940395355) * 0.6600000262260437, 0.54000002145767212, 1.2300000190734863) * (0.74000000953674316 + cracks_0 * 0.25999999046325684), 0.44999998807907104 + 0.55000001192092896 * bare_0) * (1.0 - (1.0 - smoothstep(0.017999999225139618, 0.50999999046325684, abs(height_0))) * (0.14000000059604645 + stains_0 * 0.46000000834465027)), vec3(0.10599999874830246, 0.056000001728534698, 0.027000000700354576), vec3(pits_1 * 0.40000000596046448 * (1.0 - metal_0 * 0.60000002384185791))), clamp(roughness_1 + pits_1 * 0.25 + (1.0 - cracks_0) * 0.2199999988079071, 0.079999998211860657, 0.98000001907348633));
}

vec4 stationDecay_0(vec3 detail_0, float stain_0, float runs_0, float grain_0, float metal_1, float height_1, float facing_0, float wear_0)
{

    float damage_0 = stain_0 * 0.57999998331069946 + detail_0.x * 0.34999999403953552 + runs_0 * 0.25999999046325684 + detail_0.z * 0.075999997556209564 + 0.052000001072883606 + grain_0 * 0.62999999523162842;
    float solid_0 = smoothstep(0.079999998211860657, 0.51999998092651367, metal_1);
    float loss_0 = smoothstep(0.76999998092651367, 1.0800000429153442, damage_0 + solid_0 * 0.078000001609325409);

    float growth_0 = smoothstep(0.92000001668930054, 1.2100000381469727, damage_0 + (1.0 - smoothstep(0.05000000074505806, 0.88999998569488525, abs(height_1))) * 0.34799998998641968 + step(0.68000000715255737, facing_0) * 0.14100000262260437);
    float corrosion_0 = clamp(0.070000000298023224 + solid_0 * 0.8399999737739563 + step(2.7999999523162842, height_1) * 0.25999999046325684, 0.0, 0.88999998569488525);
    bool _S14 = wear_0 == 2.0;

    float _S15;

    if(_S14)
    {

        _S15 = loss_0 * 0.4699999988079071;

    }
    else
    {

        _S15 = loss_0;

    }

    float _S16;

    if(_S14)
    {

        _S16 = 0.30000001192092896;

    }
    else
    {

        _S16 = corrosion_0;

    }

    return vec4(damage_0, _S15, growth_0, _S16);
}

vec3 stationRuin_0(vec3 color_2, vec4 decay_0, float detail_1, float grain_1, float seam_0, float flaked_0, vec3 oxide_0, vec3 green_0, float wear_1)
{

    vec3 _S17 = pow(max(mix(color_2, vec3(dot(color_2, vec3(0.25999999046325684, 0.60000002384185791, 0.14000000059604645))), vec3(0.43000000715255737)), vec3(0.0010000000474974513)), vec3(0.8399999737739563)) * vec3(0.88999998569488525, 0.93000000715255737, 0.88700002431869507);

    float _S18;

    if(wear_1 == 2.0)
    {

        _S18 = 1.1399999856948853;

    }
    else
    {

        _S18 = 1.0;

    }



    return mix(mix(_S17 * _S18, mix(vec3(0.11500000208616257, 0.12399999797344208, 0.10300000011920929) * (grain_1 * 4.0 + 0.5), oxide_0, vec3(decay_0.w)), vec3(flaked_0)) * clamp(0.88999998569488525 + grain_1 * 0.2199999988079071 + detail_1 * 0.25999999046325684 - smoothstep(0.4699999988079071, 0.99000000953674316, decay_0.x) * 0.34999999403953552 - seam_0 * 0.25, 0.14000000059604645, 1.0499999523162842), green_0, vec3(decay_0.z * 0.93999999761581421));
}

vec4 stationGrowth_0(float x_3, float margin_0, float stain_1, float detail_2, float grain_2, float mudHeight_0)
{

    float edge_0 = abs(x_3);

    float _S19 = abs(margin_0);
    float _S20 = mudHeight_0 - 0.5;

    float growth_1 = smoothstep(0.62300002574920654, 0.85100001096725464, stain_1 * 0.56999999284744263 + detail_2 * 0.46000000834465027 + grain_2 * 0.68999999761581421 + (1.0 - smoothstep(0.20999999344348907, 1.2300000190734863, min(edge_0, abs(edge_0 - 3.8599998950958252)))) * 0.28999999165534973 + (1.0 - smoothstep(0.014999999664723873, 0.34999999403953552, _S19)) * 0.31000000238418579 + _S20 * 0.23999999463558197);

    float mud_0 = smoothstep(0.51999998092651367, 0.63999998569488525, stain_1 + _S20 * 0.20000000298023224);

    return vec4(growth_1, smoothstep(-0.02199999988079071, 0.090999998152256012, margin_0), mud_0, growth_1 * mud_0 * (1.0 - smoothstep(0.0, 0.5, _S19)));
}

vec4 stationMirror_0(vec3 ray_0, vec3 n_2, float roughness_2)
{

    float r2_0 = roughness_2 * roughness_2;
    return vec4(normalize(mix(reflect(ray_0, n_2), n_2, vec3(r2_0 * r2_0))), roughness_2 * (2.0 - roughness_2));
}

vec3 stationWater_0(vec3 base_0, vec3 reflection_0, vec3 ray_1, vec3 n_3, vec3 sun_0, float visibility_0, float wet_0, bool deep_0, float range_0, vec3 fog_0)
{
    float fresnel_0 = 0.024000000208616257 + pow(1.0 - surfaceSaturate_0(dot(n_3, - ray_1)), 4.6999998092651367) * 0.9570000171661377;

    vec3 color_3;

    if(deep_0)
    {

        color_3 = mix(base_0, reflection_0 * vec3(0.87999999523162842, 0.99000000953674316, 1.0399999618530273), vec3(min(0.93999999761581421, 0.046999998390674591 + fresnel_0 * 0.86000001430511475)));

    }
    else
    {

        color_3 = mix(base_0, mix(base_0 * vec3(0.52999997138977051, 0.5899999737739563, 0.61000001430511475), reflection_0, vec3(min(0.95999997854232788, 0.25 + fresnel_0 * 0.94999998807907104))), vec3(wet_0));

    }

    float _S21 = max(dot(reflect(ray_1, n_3), sun_0), 0.0);

    return mix(color_3 + vec3(1.0, 0.99000000953674316, 0.9100000262260437) * visibility_0 * wet_0 * (pow(_S21, 1860.0) * 17.0 + pow(_S21, 140.0) * 0.67000001668930054), fog_0, vec3(1.0 - exp(range_0 * range_0 * -4.5000000682193786e-05)));
}
