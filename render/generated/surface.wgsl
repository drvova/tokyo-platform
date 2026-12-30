fn stationTilt_0( n_0 : vec3<f32>,  dx_0 : vec3<f32>,  dy_0 : vec3<f32>,  du_0 : vec2<f32>,  dv_0 : vec2<f32>,  slope_0 : vec3<f32>) -> vec3<f32>
{
    var across_0 : vec3<f32> = cross(n_0, dx_0);
    var down_0 : vec3<f32> = cross(dy_0, n_0);
    var tangent_0 : vec3<f32> = down_0 * vec3<f32>(du_0.x) + across_0 * vec3<f32>(dv_0.x);
    var bitangent_0 : vec3<f32> = down_0 * vec3<f32>(du_0.y) + across_0 * vec3<f32>(dv_0.y);
    var _S1 : f32 = max(dot(tangent_0, tangent_0), dot(bitangent_0, bitangent_0));
    var scale_0 : f32;
    if((_S1 > 0.0f))
    {
        scale_0 = inverseSqrt(_S1);
    }
    else
    {
        scale_0 = 0.0f;
    }
    return normalize((tangent_0 * vec3<f32>(slope_0.x) + bitangent_0 * vec3<f32>(slope_0.y)) * vec3<f32>(scale_0) + n_0 * vec3<f32>(slope_0.z));
}

fn stationTileSlope_0( heights_0 : vec3<f32>,  reach_0 : vec2<f32>,  tile_0 : vec2<f32>) -> vec2<f32>
{
    return (heights_0.yz - vec2<f32>(heights_0.x)) * vec2<f32>(0.012000000104308128f) / (reach_0 * tile_0);
}

fn stationEmboss_0( n_1 : vec3<f32>,  across_1 : vec3<f32>,  along_0 : vec3<f32>,  gradient_0 : vec2<f32>) -> vec3<f32>
{
    var a_0 : vec3<f32> = cross(along_0, n_1);
    var area_0 : f32 = dot(across_1, a_0);
    return normalize(n_1 - vec3<f32>(f32((i32(sign((area_0)))))) * (a_0 * vec3<f32>(gradient_0.x) + cross(n_1, across_1) * vec3<f32>(gradient_0.y)) / vec3<f32>(max(abs(area_0), 9.99999997475242708e-07f)));
}

fn compareShadow_0( uv_0 : vec2<f32>,  z_0 : f32) -> f32
{
    return (textureSampleCompareLevel((shadow_map), (shadow_sampler), (uv_0), (z_0)));
}

fn stationSpiral_0( tap_0 : i32,  turn_0 : f32) -> vec2<f32>
{
    var _S2 : f32 = f32(tap_0);
    var angle_0 : f32 = _S2 * 2.3999631404876709f + turn_0;
    return vec2<f32>(cos(angle_0), sin(angle_0)) * vec2<f32>(sqrt((_S2 + 0.5f) / 8.0f));
}

fn readBlocker_0( p_0 : vec2<i32>) -> f32
{
    var _S3 : vec3<i32> = vec3<i32>(p_0, i32(0));
    return (textureLoad((shadow_map), ((_S3)).xy, ((_S3)).z));
}

fn stationShadow_0( clip_0 : vec3<f32>,  lean_0 : vec3<f32>,  axisX_0 : vec3<f32>,  axisY_0 : vec3<f32>,  axisZ_0 : vec3<f32>,  size_0 : vec2<f32>,  pixel_0 : vec2<f32>,  flip_0 : f32) -> f32
{
    var _S4 : vec2<f32> = vec2<f32>(0.5f, 0.5f * flip_0);
    var uv_1 : vec2<f32> = clip_0.xy * _S4 + vec2<f32>(0.5f);
    var _S5 : bool;
    if((any(((uv_1 < vec2<f32>(0.0f))))))
    {
        _S5 = true;
    }
    else
    {
        _S5 = (any(((uv_1 > vec2<f32>(1.0f)))));
    }
    if(_S5)
    {
        _S5 = true;
    }
    else
    {
        _S5 = ((clip_0.z) > 1.0f);
    }
    if(_S5)
    {
        return 1.0f;
    }
    if((dot(lean_0, lean_0)) == 0.0f)
    {
        return compareShadow_0(uv_1, clip_0.z + 1.2999999853491317e-05f);
    }
    var _S6 : f32 = length(axisX_0);
    var _S7 : f32 = length(axisY_0);
    var _S8 : f32 = length(axisZ_0);
    var n_2 : vec3<f32> = normalize(lean_0);
    var local_0 : vec3<f32> = vec3<f32>(dot(n_2, axisX_0), dot(n_2, axisY_0), dot(n_2, axisZ_0)) / vec3<f32>(_S6, _S7, _S8);
    var _S9 : vec2<f32> = - local_0.xy / vec2<f32>(max(local_0.z, 0.10000000149011612f)) * vec2<f32>(_S8);
    var _S10 : vec2<f32> = vec2<f32>(_S6, _S7) * _S4;
    var _S11 : f32 = 6.2831854820251465f * fract(52.982917785644531f * fract(dot(pixel_0, vec2<f32>(0.067110560834407806f, 0.0058371499180793762f))));
    var i_0 : i32 = i32(0);
    var count_0 : i32 = i32(0);
    var distanceSum_0 : f32 = 0.0f;
    loop
    {
        if((i_0 < i32(8)))
        {
        }
        else
        {
            break;
        }
        var delta_0 : vec2<f32> = stationSpiral_0(i_0, _S11) * vec2<f32>(0.11999999731779099f);
        var gap_0 : f32 = readBlocker_0(vec2<i32>(saturate(uv_1 + delta_0 * _S10) * (size_0 - vec2<f32>(1.0f)))) - clip_0.z - dot(_S9, delta_0) - 1.2999999853491317e-05f;
        if((gap_0 > 0.0f))
        {
            var distanceSum_1 : f32 = distanceSum_0 + gap_0 / _S8;
            count_0 = count_0 + i32(1);
            distanceSum_0 = distanceSum_1;
        }
        i_0 = i_0 + i32(1);
    }
    if(count_0 == i32(0))
    {
        return 1.0f;
    }
    if(count_0 == i32(8))
    {
        return 0.0f;
    }
    var _S12 : f32 = clamp(distanceSum_0 / f32(count_0) * 0.0046500000171363354f, 0.014000000432133675f, 0.11999999731779099f);
    var j_0 : i32 = i32(0);
    var lit_0 : f32 = 0.0f;
    loop
    {
        if((j_0 < i32(8)))
        {
        }
        else
        {
            break;
        }
        var delta_1 : vec2<f32> = stationSpiral_0(j_0, _S11) * vec2<f32>(_S12);
        var lit_1 : f32 = lit_0 + compareShadow_0(uv_1 + delta_1 * _S10, clip_0.z + dot(_S9, delta_1) + 1.2999999853491317e-05f);
        j_0 = j_0 + i32(1);
        lit_0 = lit_1;
    }
    return lit_0 / 8.0f;
}

fn stationScramble_0( cell_0 : vec2<f32>) -> f32
{
    var _S13 : vec2<u32> = vec2<u32>(vec2<i32>(cell_0)) * vec2<u32>(u32(2654435761), u32(2246822519));
    var h_0 : vec2<u32> = _S13;
    var _S14 : u32 = _S13.x;
    h_0[i32(0)] = ((((_S14 ^ ((_S13.y)))) ^ (((_S14 >> (u32(15))))))) * u32(3266489917);
    return f32(((((h_0.x) ^ ((((h_0.x) >> (u32(13))))))) >> (u32(8)))) / 1.6777215e+07f;
}

fn stationNoise_0( at_0 : vec2<f32>) -> f32
{
    var cell_1 : vec2<f32> = floor(at_0);
    var f_0 : vec2<f32> = fract(at_0);
    var ease_0 : vec2<f32> = f_0 * f_0 * (vec2<f32>(3.0f) - vec2<f32>(2.0f) * f_0);
    var row_0 : vec2<f32> = mix(vec2<f32>(stationScramble_0(cell_1), stationScramble_0(cell_1 + vec2<f32>(0.0f, 1.0f))), vec2<f32>(stationScramble_0(cell_1 + vec2<f32>(1.0f, 0.0f)), stationScramble_0(cell_1 + vec2<f32>(1.0f))), vec2<f32>(ease_0.x));
    return mix(row_0.x, row_0.y, ease_0.y);
}

fn stationCloud_0( position_0 : vec3<f32>,  sun_0 : vec3<f32>,  time_1 : f32) -> f32
{
    var at_1 : vec2<f32> = (position_0.xz - sun_0.xz / vec2<f32>(sun_0.y) * vec2<f32>(position_0.y) + vec2<f32>(time_1) * vec2<f32>(1.7000000476837158f, 0.80000001192092896f)) / vec2<f32>(44.0f);
    return 1.0f - 0.60000002384185791f * smoothstep(0.5f, 0.69999998807907104f, stationNoise_0(at_1) * 0.60000002384185791f + stationNoise_0(at_1 * vec2<f32>(2.2999999523162842f) + vec2<f32>(17.0f)) * 0.2800000011920929f + stationNoise_0(at_1 * vec2<f32>(5.0999999046325684f) + vec2<f32>(5.0f)) * 0.11999999731779099f);
}

fn stationGrout_0( grid_0 : vec2<f32>,  footprint_0 : vec2<f32>) -> f32
{
    var _S15 : vec2<f32> = vec2<f32>(0.5f);
    var blur_0 : vec2<f32> = min(footprint_0, vec2<f32>(0.2800000011920929f)) * _S15;
    var lines_0 : vec2<f32> = vec2<f32>(1.0f) - smoothstep(vec2<f32>(0.0030000000260770321f, 0.0010000000474974513f) - blur_0, vec2<f32>(0.008999999612569809f, 0.004999999888241291f) + blur_0, _S15 - abs(fract(grid_0) - _S15));
    return max(lines_0.x, lines_0.y);
}

fn stationPaving_0( color_0 : vec3<f32>,  roughness_0 : f32,  x_0 : f32,  variation_0 : f32,  grout_0 : f32,  pits_0 : f32,  dirt_0 : f32,  scuffs_0 : f32,  relief_0 : vec2<f32>) -> vec4<f32>
{
    var broken_0 : f32 = (1.0f - grout_0) * (1.0f - smoothstep(0.60000002384185791f, 0.75999999046325684f, relief_0.x));
    return vec4<f32>(color_0 * (vec3<f32>(0.95999997854232788f, 0.99000000953674316f, 1.0f) * vec3<f32>((0.875f + variation_0 * 0.20000000298023224f))) * vec3<f32>((0.97000002861022949f + clamp((pits_0 - 0.1080000028014183f) * 1.1200000047683716f, -0.12999999523162842f, 0.20999999344348907f))) * vec3<f32>(clamp(scuffs_0 * 1.0499999523162842f - 0.05000000074505806f, 0.2800000011920929f, 1.0f)) * vec3<f32>(mix(0.9649999737739563f, 1.125f, smoothstep(0.059999998658895493f, 0.28999999165534973f, dirt_0))) * vec3<f32>((1.0f - (1.0f - smoothstep(0.0f, 0.43000000715255737f, abs(abs(x_0) - 3.0f))) * 0.2199999988079071f)) * vec3<f32>(((1.0f - grout_0 * 0.60000002384185791f) * (1.0f + broken_0 * 0.15999999642372131f) * mix(0.34999999403953552f, 1.0f, relief_0.y))), clamp(roughness_0 - 0.10499999672174454f + variation_0 * 0.071999996900558472f + grout_0 * 0.34999999403953552f + abs(pits_0 - 0.090000003576278687f) * 0.34000000357627869f + (1.0f - scuffs_0) * 0.36000001430511475f + broken_0 * 0.30000001192092896f, 0.31999999284744263f, 0.93999999761581421f));
}

fn stationPaint_0( color_1 : vec3<f32>,  roughness_1 : f32,  metal_0 : f32,  height_0 : f32,  fine_0 : f32,  stains_0 : f32,  cracks_0 : f32,  coating_0 : f32) -> vec4<f32>
{
    var bare_0 : f32 = smoothstep(0.46000000834465027f, 0.69999998807907104f, coating_0);
    var pits_1 : f32 = smoothstep(0.20999999344348907f, 0.51999998092651367f, fine_0 * 1.2000000476837158f + stains_0 * 0.30000001192092896f) * bare_0 * 0.60000002384185791f;
    return vec4<f32>(mix(color_1 * vec3<f32>(mix(1.0f, clamp(0.86000001430511475f + min(0.31000000238418579f, fine_0) * 0.8399999737739563f + (stains_0 - 0.10999999940395355f) * 0.6600000262260437f, 0.54000002145767212f, 1.2300000190734863f) * (0.74000000953674316f + cracks_0 * 0.25999999046325684f), 0.44999998807907104f + 0.55000001192092896f * bare_0)) * vec3<f32>((1.0f - (1.0f - smoothstep(0.017999999225139618f, 0.50999999046325684f, abs(height_0))) * (0.14000000059604645f + stains_0 * 0.46000000834465027f))), vec3<f32>(0.10599999874830246f, 0.056000001728534698f, 0.027000000700354576f), vec3<f32>((pits_1 * 0.40000000596046448f * (1.0f - metal_0 * 0.60000002384185791f)))), clamp(roughness_1 + pits_1 * 0.25f + (1.0f - cracks_0) * 0.2199999988079071f, 0.079999998211860657f, 0.98000001907348633f));
}

fn stationWear_0( scan_0 : f32,  roughness_2 : f32,  metal_1 : f32,  summer_0 : bool) -> f32
{
    if(summer_0)
    {
        return 1.0f;
    }
    var _S16 : bool;
    if((scan_0 > 63.0f))
    {
        _S16 = (scan_0 <= 89.0f);
    }
    else
    {
        _S16 = false;
    }
    if(_S16)
    {
        return 0.20000000298023224f;
    }
    if((scan_0 <= 41.0f))
    {
        _S16 = (roughness_2 < 0.5f);
    }
    else
    {
        _S16 = false;
    }
    if(_S16)
    {
        return 0.30000001192092896f;
    }
    if((scan_0 <= 63.0f))
    {
        if((scan_0 > 41.0f))
        {
            _S16 = true;
        }
        else
        {
            _S16 = (metal_1 <= 0.20000000298023224f);
        }
    }
    else
    {
        _S16 = false;
    }
    var _S17 : f32;
    if(_S16)
    {
        _S17 = 0.5f;
    }
    else
    {
        _S17 = 1.0f;
    }
    return _S17;
}

fn stationRelief_0( scan_1 : f32) -> f32
{
    var _S18 : f32;
    if((scan_1 <= 41.0f))
    {
        _S18 = 0.059999998658895493f;
    }
    else
    {
        if((scan_1 <= 63.0f))
        {
            _S18 = 0.34999999403953552f;
        }
        else
        {
            _S18 = 1.0f;
        }
    }
    return _S18;
}

fn stationDepth_0( strength_0 : f32,  near_0 : f32,  relief_1 : f32,  metal_2 : f32) -> f32
{
    return 0.010999999940395355f * strength_0 * near_0 * relief_1 * (1.0f - 0.85000002384185791f * saturate(metal_2 * 1.6000000238418579f));
}

fn stationScan_0( scan_2 : f32,  sampleHeights_0 : vec3<f32>,  fine_1 : vec3<f32>,  strength_1 : f32,  near_1 : f32,  metal_3 : f32,  rough_0 : f32) -> vec4<f32>
{
    var relief_2 : f32 = stationRelief_0(scan_2);
    var _S19 : f32 = sampleHeights_0.x;
    var detail_0 : f32 = _S19 - 0.5f;
    var slope_1 : vec2<f32> = sampleHeights_0.yz - vec2<f32>(_S19);
    var _S20 : bool = (scan_2 >= 105.0f);
    var slope_2 : vec2<f32>;
    var detail_1 : f32;
    if(_S20)
    {
        slope_2 = slope_1 * vec2<f32>(3.2914285659790039f);
        detail_1 = detail_0;
    }
    else
    {
        var _S21 : f32 = fine_1.x;
        var detail_2 : f32 = detail_0 + (_S21 - 0.5f) * 0.44999998807907104f * near_1 * relief_2;
        slope_2 = slope_1 * vec2<f32>((0.40000000596046448f + near_1 * relief_2 * 1.6000000238418579f)) + (fine_1.yz - vec2<f32>(_S21)) * vec2<f32>(0.69999998807907104f) * vec2<f32>(near_1) * vec2<f32>(relief_2);
        detail_1 = detail_2;
    }
    var slope_3 : vec2<f32> = slope_2 * vec2<f32>((strength_1 * (1.0f - metal_3 * 0.60000002384185791f)));
    var hollow_0 : f32 = 1.0f - near_1 * relief_2 * strength_1 * 0.5f * smoothstep(0.019999999552965164f, 0.30000001192092896f, - detail_1) * (1.0f - metal_3 * 0.69999998807907104f);
    var contrast_0 : f32;
    if(_S20)
    {
        contrast_0 = 0.25f;
    }
    else
    {
        if((scan_2 <= 41.0f))
        {
            contrast_0 = 0.30000001192092896f;
        }
        else
        {
            contrast_0 = 1.7000000476837158f;
        }
    }
    var _S22 : f32 = detail_1 * strength_1;
    var gain_0 : f32 = max(1.0f + _S22 * contrast_0, 0.10000000149011612f) * hollow_0;
    var _S23 : vec2<f32> = slope_3 * vec2<f32>(0.94999998807907104f);
    if((scan_2 <= 41.0f))
    {
        detail_1 = 0.89999997615814209f;
    }
    else
    {
        detail_1 = 0.60000002384185791f;
    }
    return vec4<f32>(_S23, gain_0, clamp(rough_0 - _S22 * detail_1, 0.059999998658895493f, 1.0f));
}

fn stationDecay_0( detail_3 : vec3<f32>,  stain_0 : f32,  runs_0 : f32,  grain_0 : f32,  metal_4 : f32,  height_1 : f32,  facing_0 : f32,  wear_0 : f32) -> vec4<f32>
{
    var damage_0 : f32 = stain_0 * 0.57999998331069946f + detail_3.x * 0.34999999403953552f + runs_0 * 0.25999999046325684f + detail_3.z * 0.075999997556209564f + 0.052000001072883606f + grain_0 * 0.62999999523162842f;
    var solid_0 : f32 = smoothstep(0.079999998211860657f, 0.51999998092651367f, metal_4);
    var loss_0 : f32 = smoothstep(0.76999998092651367f, 1.0800000429153442f, damage_0 + solid_0 * 0.078000001609325409f);
    var growth_0 : f32 = smoothstep(0.92000001668930054f, 1.2100000381469727f, damage_0 + (1.0f - smoothstep(0.05000000074505806f, 0.88999998569488525f, abs(height_1))) * 0.34799998998641968f + step(0.68000000715255737f, facing_0) * 0.14100000262260437f);
    var corrosion_0 : f32 = clamp(0.070000000298023224f + solid_0 * 0.8399999737739563f + step(2.7999999523162842f, height_1) * 0.25999999046325684f, 0.0f, 0.88999998569488525f);
    var _S24 : bool = wear_0 == 2.0f;
    var _S25 : f32;
    if(_S24)
    {
        _S25 = loss_0 * 0.4699999988079071f;
    }
    else
    {
        _S25 = loss_0;
    }
    var _S26 : f32;
    if(_S24)
    {
        _S26 = 0.30000001192092896f;
    }
    else
    {
        _S26 = corrosion_0;
    }
    return vec4<f32>(damage_0, _S25, growth_0, _S26);
}

fn stationRuin_0( color_2 : vec3<f32>,  decay_0 : vec4<f32>,  detail_4 : f32,  grain_1 : f32,  seam_0 : f32,  flaked_0 : f32,  oxide_0 : vec3<f32>,  green_0 : vec3<f32>,  wear_1 : f32) -> vec3<f32>
{
    var _S27 : vec3<f32> = pow(max(mix(color_2, vec3<f32>(dot(color_2, vec3<f32>(0.25999999046325684f, 0.60000002384185791f, 0.14000000059604645f))), vec3<f32>(0.43000000715255737f)), vec3<f32>(0.0010000000474974513f)), vec3<f32>(0.8399999737739563f)) * vec3<f32>(0.88999998569488525f, 0.93000000715255737f, 0.88700002431869507f);
    var _S28 : f32;
    if(wear_1 == 2.0f)
    {
        _S28 = 1.1399999856948853f;
    }
    else
    {
        _S28 = 1.0f;
    }
    return mix(mix(_S27 * vec3<f32>(_S28), mix(vec3<f32>(0.11500000208616257f, 0.12399999797344208f, 0.10300000011920929f) * vec3<f32>((grain_1 * 4.0f + 0.5f)), oxide_0, vec3<f32>(decay_0.w)), vec3<f32>(flaked_0)) * vec3<f32>(clamp(0.88999998569488525f + grain_1 * 0.2199999988079071f + detail_4 * 0.25999999046325684f - smoothstep(0.4699999988079071f, 0.99000000953674316f, decay_0.x) * 0.34999999403953552f - seam_0 * 0.25f, 0.14000000059604645f, 1.0499999523162842f)), green_0, vec3<f32>((decay_0.z * 0.93999999761581421f)));
}

fn stationGrowth_0( x_1 : f32,  margin_0 : f32,  stain_1 : f32,  detail_5 : f32,  grain_2 : f32,  mudHeight_0 : f32) -> vec4<f32>
{
    var edge_0 : f32 = abs(x_1);
    var _S29 : f32 = abs(margin_0);
    var _S30 : f32 = mudHeight_0 - 0.5f;
    var growth_1 : f32 = smoothstep(0.62300002574920654f, 0.85100001096725464f, stain_1 * 0.56999999284744263f + detail_5 * 0.46000000834465027f + grain_2 * 0.68999999761581421f + (1.0f - smoothstep(0.20999999344348907f, 1.2300000190734863f, min(edge_0, abs(edge_0 - 3.8599998950958252f)))) * 0.28999999165534973f + (1.0f - smoothstep(0.014999999664723873f, 0.34999999403953552f, _S29)) * 0.31000000238418579f + _S30 * 0.23999999463558197f);
    var mud_0 : f32 = smoothstep(0.51999998092651367f, 0.63999998569488525f, stain_1 + _S30 * 0.20000000298023224f);
    return vec4<f32>(growth_1, smoothstep(-0.02199999988079071f, 0.090999998152256012f, margin_0), mud_0, growth_1 * mud_0 * (1.0f - smoothstep(0.0f, 0.5f, _S29)));
}

fn stationSteel_0( p_1 : vec3<f32>,  n_3 : vec3<f32>,  pixel_1 : f32) -> vec3<f32>
{
    var across_2 : f32 = p_1.y - p_1.x * f32((i32(sign((n_3.x + 0.0010000000474974513f)))));
    var _S31 : f32 = p_1.z;
    var lines_1 : f32 = (stationNoise_0(vec2<f32>(_S31 * 9.0f, across_2 * 2900.0f)) - 0.5f) * (1.0f - smoothstep(9.9999997473787516e-05f, 0.00039999998989515007f, pixel_1)) + (stationNoise_0(vec2<f32>(_S31 * 3.0999999046325684f + 40.0f, across_2 * 460.0f)) - 0.5f) * (1.0f - smoothstep(0.00079999997979030013f, 0.0030000000260770321f, pixel_1));
    var slid_0 : f32 = smoothstep(0.55000001192092896f, 0.85000002384185791f, stationNoise_0(vec2<f32>(_S31 * 95.0f, across_2 * 4.0f + 7.0f))) * smoothstep(0.30000001192092896f, 0.89999997615814209f, n_3.y);
    var _S32 : vec2<f32> = vec2<f32>(31.0f);
    var _S33 : f32 = 0.11999999731779099f * stationNoise_0(p_1.zy * _S32 + p_1.xx * _S32);
    return vec3<f32>(1.0f + 0.15999999642372131f * lines_1 + 0.2199999988079071f * slid_0 - _S33, _S33 + 0.079999998211860657f * lines_1 - 0.10000000149011612f * slid_0, lines_1 * 0.15999999642372131f);
}

fn stationMirror_0( ray_0 : vec3<f32>,  n_4 : vec3<f32>,  roughness_3 : f32) -> vec4<f32>
{
    var r2_0 : f32 = roughness_3 * roughness_3;
    return vec4<f32>(normalize(mix(reflect(ray_0, n_4), n_4, vec3<f32>((r2_0 * r2_0)))), roughness_3 * (2.0f - roughness_3));
}

fn stationCoating_0( metal_5 : f32,  rough_1 : f32) -> f32
{
    return (1.0f - smoothstep(0.30000001192092896f, 0.40000000596046448f, metal_5)) * (1.0f - smoothstep(0.41999998688697815f, 0.51999998092651367f, rough_1));
}

fn stationCoat_0( strength_2 : f32,  nv_0 : f32,  vh_0 : f32) -> vec2<f32>
{
    return vec2<f32>(strength_2) * (vec2<f32>(0.039999999105930328f) + vec2<f32>(0.95999997854232788f) * pow(vec2<f32>(1.0f) - saturate(vec2<f32>(nv_0, vh_0)), vec2<f32>(5.0f)));
}

fn stationWaveUV_0( at_2 : vec2<f32>,  time_2 : f32) -> vec4<f32>
{
    var drift_0 : vec2<f32> = vec2<f32>(0.028000000864267349f, -0.052000001072883606f) * vec2<f32>(time_2);
    return vec4<f32>(at_2 * vec2<f32>(0.33000001311302185f, 0.50999999046325684f) + drift_0, at_2.yx * vec2<f32>(0.61000001430511475f, 0.37999999523162842f) - drift_0 * vec2<f32>(0.76999998092651367f));
}

fn stationFineWaveUV_0( at_3 : vec2<f32>,  time_3 : f32) -> vec2<f32>
{
    return at_3 * vec2<f32>(1.6399999856948853f, 2.0999999046325684f) + vec2<f32>(0.028000000864267349f, -0.052000001072883606f) * vec2<f32>(time_3) * vec2<f32>(1.6200000047683716f);
}

fn stationDropSeed_0( cell_2 : vec2<f32>) -> f32
{
    return fract(52.982917785644531f * fract(dot(cell_2, vec2<f32>(0.067110560834407806f, 0.0058371499180793762f))));
}

fn stationRing_0( v_0 : vec2<f32>,  age_0 : f32,  speed_0 : f32) -> vec2<f32>
{
    var r_0 : f32 = length(v_0);
    var u_0 : f32 = r_0 - age_0 * speed_0;
    return v_0 * vec2<f32>((cos(u_0 * 59.0f) * (exp(abs(u_0) * -11.0f) + exp(abs(u_0 + 0.18999999761581421f) * -6.0f) * 0.43999999761581421f) * smoothstep(0.0f, 0.090000003576278687f, age_0) * (1.0f - smoothstep(0.17000000178813934f, 1.6799999475479126f, age_0)))) / vec2<f32>(max(r_0, 0.014000000432133675f));
}

fn stationSlope_0( a_1 : vec2<f32>,  b_0 : vec2<f32>,  c_0 : vec2<f32>,  flooded_0 : bool,  at_4 : vec2<f32>,  time_4 : f32) -> vec2<f32>
{
    var _S34 : vec2<f32> = a_1 * vec2<f32>(0.046999998390674591f) + b_0 * vec2<f32>(0.030999999493360519f) + c_0 * vec2<f32>(0.014999999664723873f);
    var _S35 : f32;
    if(flooded_0)
    {
        _S35 = 1.0f;
    }
    else
    {
        _S35 = 0.33000001311302185f;
    }
    var _S36 : vec2<f32> = vec2<f32>(0.47999998927116394f);
    var cell_3 : vec2<f32> = floor(at_4 * _S36);
    var seed_0 : f32 = stationDropSeed_0(cell_3);
    var t_0 : f32 = time_4 + seed_0 * 24.0f;
    return _S34 * vec2<f32>(_S35) + stationRing_0(at_4 - (cell_3 + vec2<f32>(0.30000001192092896f) + vec2<f32>(seed_0, stationDropSeed_0(cell_3 + vec2<f32>(16.0f))) * vec2<f32>(0.40000000596046448f)) / _S36, t_0 - 4.8000001907348633f * floor(t_0 / 4.8000001907348633f), 0.4699999988079071f) * vec2<f32>(0.023000000044703484f);
}

fn stationFootRipple_0( at_5 : vec2<f32>,  time_5 : f32,  stepAt_0 : vec3<f32>) -> vec2<f32>
{
    var age_1 : f32 = time_5 - stepAt_0.z;
    var _S37 : bool;
    if((age_1 < 0.0f))
    {
        _S37 = true;
    }
    else
    {
        _S37 = (age_1 >= 1.6799999475479126f);
    }
    if(_S37)
    {
        return vec2<f32>(vec2<i32>(i32(0)));
    }
    return stationRing_0(at_5 - stepAt_0.xy, age_1, 0.89999997615814209f) * vec2<f32>(0.12999999523162842f);
}

fn stationWaterNormal_0( slope_4 : vec2<f32>,  range_0 : f32) -> vec3<f32>
{
    var _S38 : vec2<f32> = slope_4 * vec2<f32>((1.0f - smoothstep(6.0f, 25.0f, range_0) * 0.82999998331069946f));
    return normalize(vec3<f32>(_S38.x, 1.0f, _S38.y));
}

fn stationBend_0( ray_1 : vec3<f32>,  normal_0 : vec3<f32>,  hall_0 : bool) -> vec3<f32>
{
    var bent_0 : vec3<f32> = refract(ray_1, normal_0, 0.75099998712539673f);
    var _S39 : f32;
    if(hall_0)
    {
        _S39 = 0.15999999642372131f;
    }
    else
    {
        _S39 = 0.68999999761581421f;
    }
    return bent_0 * vec3<f32>((_S39 / max(- bent_0.y, 0.30000001192092896f)));
}

fn stationThrough_0( place_0 : vec2<f32>,  aim_0 : vec2<f32>,  slope_5 : vec2<f32>) -> vec2<f32>
{
    return mix(place_0, aim_0, vec2<f32>(0.23999999463558197f)) + slope_5 * vec2<f32>(0.11599999666213989f);
}

fn stationDrowned_0( position_1 : vec3<f32>,  color_3 : vec3<f32>,  detail_6 : vec3<f32>,  stain_2 : f32,  grain_3 : f32,  runs_1 : f32,  oxide_1 : vec3<f32>,  green_1 : vec3<f32>) -> vec3<f32>
{
    var center_0 : f32 = abs(abs(position_1.x) - 5.9899997711181641f);
    var _S40 : bool;
    if(((abs(center_0 - 0.56749999523162842f)) < 0.082999996840953827f))
    {
        _S40 = ((position_1.y) > -1.2699999809265137f);
    }
    else
    {
        _S40 = false;
    }
    if(_S40)
    {
        return mix(mix(vec3<f32>(0.17000000178813934f, 0.061999998986721039f, 0.018999999389052391f), vec3<f32>(0.50999999046325684f, 0.23999999463558197f, 0.078000001609325409f), vec3<f32>((detail_6.x * 0.6600000262260437f + detail_6.z * 0.23999999463558197f))), oxide_1, vec3<f32>(0.47999998927116394f)) * vec3<f32>((0.74000000953674316f + grain_3 + stain_2 * 0.23999999463558197f));
    }
    return mix(mix(color_3 * vec3<f32>(1.4700000286102295f, 1.3400000333786011f, 1.1399999856948853f), mix(color_3 * vec3<f32>(1.3700000047683716f, 1.0099999904632568f, 0.75999999046325684f), oxide_1, vec3<f32>(0.18000000715255737f)) * vec3<f32>((0.57999998331069946f + runs_1 * 0.6600000262260437f + detail_6.z * 0.15999999642372131f)), vec3<f32>((step(abs(fract(position_1.z / 0.625f) - 0.5f), 0.19900000095367432f) * step(center_0, 1.0449999570846558f)))), green_1 * vec3<f32>(0.8399999737739563f, 1.1699999570846558f, 0.70999997854232788f), vec3<f32>((smoothstep(0.54000002145767212f, 0.87000000476837158f, detail_6.x * 0.6600000262260437f + stain_2 * 0.40999999642372131f + grain_3 * 0.2199999988079071f) * 0.72000002861022949f)));
}

fn stationCausticUV_0( at_6 : vec2<f32>,  time_6 : f32) -> vec4<f32>
{
    var drift_1 : vec2<f32> = vec2<f32>(0.018999999389052391f, -0.030999999493360519f) * vec2<f32>(time_6);
    var _S41 : vec2<f32> = vec2<f32>(0.44600000977516174f);
    return vec4<f32>(at_6 * _S41 + drift_1, at_6.yx * _S41 * vec2<f32>(1.3799999952316284f) - drift_1 * vec2<f32>(0.81000000238418579f));
}

fn stationCaustic_0( a_2 : f32,  b_1 : f32) -> f32
{
    return a_2 * b_1 * 1.7999999523162842f + (a_2 + b_1) * 0.54000002145767212f;
}

fn stationBed_0( base_0 : vec3<f32>,  depth_0 : f32,  bent_1 : vec3<f32>,  gathered_0 : f32,  sun_1 : f32,  tint_0 : f32) -> vec3<f32>
{
    var shimmer_0 : f32 = gathered_0 * smoothstep(0.0f, 0.34000000357627869f, depth_0);
    var clear_0 : vec3<f32> = exp(- vec3<f32>(0.6600000262260437f, 0.2800000011920929f, 0.18999999761581421f) * vec3<f32>(depth_0) / vec3<f32>(max(- normalize(bent_1).y, 0.30000001192092896f)));
    return base_0 * vec3<f32>((0.93000000715255737f + shimmer_0)) * clear_0 + mix(vec3<f32>(0.008999999612569809f, 0.15299999713897705f, 0.20499999821186066f), vec3<f32>(0.016000000759959221f, 0.4699999988079071f, 0.54000002145767212f), vec3<f32>(sun_1)) * mix(vec3<f32>(0.86000001430511475f, 1.1699999570846558f, 0.82999998331069946f), vec3<f32>(0.81000000238418579f, 0.81999999284744263f, 1.1699999570846558f), vec3<f32>(tint_0)) * (vec3<f32>(1.0f) - clear_0) * vec3<f32>((0.74000000953674316f + shimmer_0 * 0.49000000953674316f));
}

fn stationThickness_0( kind_0 : f32,  uv_2 : vec2<f32>,  base_1 : vec3<f32>) -> f32
{
    if(kind_0 == 1.0f)
    {
        var _S42 : f32 = base_1.y;
        return 1.0399999618530273f - smoothstep(0.039999999105930328f, 0.44999998807907104f, _S42) * 0.50999999046325684f + (1.0f - smoothstep(-0.004999999888241291f, 0.039999999105930328f, _S42 - base_1.x)) * 4.0f;
    }
    if(kind_0 == 2.0f)
    {
        return mix(1.4800000190734863f, 0.49000000953674316f, uv_2.y);
    }
    if(kind_0 == 3.0f)
    {
        return uv_2.x;
    }
    var local_1 : vec2<f32> = fract(uv_2 * vec2<f32>(2.0f));
    var center_1 : f32 = abs(local_1.x - 0.5f);
    var tip_0 : f32 = smoothstep(0.039999999105930328f, 0.93000000715255737f, local_1.y);
    return mix(0.98000001907348633f - tip_0 * 0.34000000357627869f - center_1 * 0.34999999403953552f + (1.0f - smoothstep(0.004999999888241291f, 0.026000000536441803f, center_1)) * 0.63999998569488525f + smoothstep(0.6600000262260437f, 0.93000000715255737f, base_1.x) * 0.34000000357627869f, mix(1.2799999713897705f, 0.31999999284744263f, tip_0), step(0.5f, uv_2.x) * step(uv_2.y, 0.5f));
}

fn stationCrown_0( color_4 : vec3<f32>,  age_2 : f32) -> vec3<f32>
{
    return color_4 * mix(vec3<f32>(0.62000000476837158f, 0.77999997138977051f, 0.55000001192092896f), vec3<f32>(1.4199999570846558f, 1.1599999666213989f, 0.81999999284744263f), vec3<f32>(smoothstep(0.15000000596046448f, 0.69999998807907104f, age_2)));
}

fn stationLily_0( color_5 : vec3<f32>,  blotches_0 : vec2<f32>) -> vec4<f32>
{
    var _S43 : f32 = blotches_0.x;
    var _S44 : f32 = blotches_0.y;
    return vec4<f32>(color_5 * (vec3<f32>((0.68999999761581421f + _S43 * 0.47999998927116394f + _S44 * 0.11999999731779099f)) + vec3<f32>(0.37000000476837158f, -0.44999998807907104f, -0.25999999046325684f) * vec3<f32>(smoothstep(0.63999998569488525f, 0.87999999523162842f, _S43 + _S44 * 0.090000003576278687f))), 0.37000000476837158f + _S43 * 0.25999999046325684f);
}

fn stationTransmission_0( color_6 : vec3<f32>,  thickness_0 : f32) -> vec3<f32>
{
    var pigment_0 : vec3<f32> = saturate(color_6);
    return mix(pigment_0, sqrt(pigment_0), vec3<f32>(0.54000002145767212f)) * exp(- vec3<f32>(0.81999999284744263f, 0.73000001907348633f, 1.9500000476837158f) * vec3<f32>(thickness_0));
}

fn stationLeaf_0( transmission_0 : vec3<f32>,  thickness_1 : f32,  behind_0 : f32,  ahead_0 : f32) -> vec3<f32>
{
    return transmission_0 * exp(- vec3<f32>(0.81999999284744263f, 0.73000001907348633f, 1.9500000476837158f) * vec3<f32>(thickness_1) * vec3<f32>(0.41999998688697815f) * vec3<f32>((1.0f - abs(behind_0)))) * vec3<f32>(max(0.0f, (behind_0 + 0.23999999463558197f) / 1.2400000095367432f)) * vec3<f32>((0.62999999523162842f + 0.72960001230239868f * pow(max(0.0099999997764825821f, 1.2704000473022461f - ahead_0 * 2.0f * 0.51999998092651367f), -1.5f) * 0.33000001311302185f)) / vec3<f32>(3.1415927410125732f);
}

fn stationShafts_0( origin_0 : vec3<f32>,  stride_0 : vec3<f32>,  pixel_2 : vec2<f32>,  reach_1 : f32,  alignment_0 : f32,  summer_1 : bool) -> vec3<f32>
{
    var _S45 : vec3<f32> = origin_0 + stride_0 * vec3<f32>(fract(52.982917785644531f * fract(dot(pixel_2, vec2<f32>(0.067110560834407806f, 0.0058371499180793762f)))));
    var i_1 : i32 = i32(0);
    var at_7 : vec3<f32> = _S45;
    var lit_2 : f32 = 0.0f;
    loop
    {
        if((i_1 < i32(32)))
        {
        }
        else
        {
            break;
        }
        var lit_3 : f32 = lit_2 + compareShadow_0(at_7.xy, at_7.z);
        var at_8 : vec3<f32> = at_7 + stride_0;
        i_1 = i_1 + i32(1);
        at_7 = at_8;
        lit_2 = lit_3;
    }
    var air_0 : f32 = lit_2 / 32.0f * reach_1 * (0.00052000000141561031f + 1.0f / (0.056000001728534698f + max(0.0f, 1.0f - alignment_0)) * 0.00039999998989515007f);
    if(summer_1)
    {
        at_7 = vec3<f32>(0.93999999761581421f, 0.98000001907348633f, 0.88999998569488525f);
    }
    else
    {
        at_7 = vec3<f32>(1.0f, 0.55699998140335083f, 0.18700000643730164f);
    }
    return at_7 * vec3<f32>(air_0);
}

fn stationGlare_0( place_1 : vec2<f32>,  sun_2 : vec2<f32>,  aspect_0 : f32,  visible_0 : f32) -> vec3<f32>
{
    var v_1 : vec2<f32> = (place_1 - sun_2) * vec2<f32>(aspect_0, 1.0f);
    var l_0 : f32 = length(v_1);
    var _S46 : vec2<f32> = vec2<f32>(0.5f);
    var ghost_0 : f32 = length(place_1 - _S46 + (sun_2 - _S46) * vec2<f32>(0.63999998569488525f));
    return (vec3<f32>(1.0f, 0.46200001239776611f, 0.10400000214576721f) * vec3<f32>((exp(l_0 * -4.9000000953674316f) * 0.12800000607967377f + exp(l_0 * -24.0f) * 0.51999998092651367f)) + vec3<f32>(1.0f, 0.76999998092651367f, 0.4699999988079071f) * vec3<f32>((pow(abs(cos(atan2(v_1.y, v_1.x) * 5.0f + 0.32499998807907104f)), 68.0f) * exp(l_0 * -47.0f))) * vec3<f32>(3.4000000953674316f) + vec3<f32>(0.0020000000949949026f, 0.0030000000260770321f, 0.0010000000474974513f) * vec3<f32>((smoothstep(0.048000000417232513f, 0.071999996900558472f, ghost_0) * (1.0f - smoothstep(0.071999996900558472f, 0.085000000894069672f, ghost_0))))) * vec3<f32>(visible_0);
}

fn stationExposure_0( average_0 : f32,  summer_2 : bool,  night_0 : f32) -> f32
{
    var _S47 : f32;
    if(summer_2)
    {
        _S47 = -3.5f;
    }
    else
    {
        _S47 = -2.7000000476837158f;
    }
    return exp2(clamp((_S47 - average_0) * 0.34999999403953552f, -0.5f, 0.69999998807907104f) * (1.0f - night_0));
}

fn stationWater_0( base_2 : vec3<f32>,  reflection_0 : vec3<f32>,  ray_2 : vec3<f32>,  n_5 : vec3<f32>,  sun_3 : vec3<f32>,  visibility_0 : f32,  wet_0 : f32,  deep_0 : bool,  range_1 : f32,  fog_0 : vec3<f32>) -> vec3<f32>
{
    var fresnel_0 : f32 = 0.024000000208616257f + pow(1.0f - saturate(dot(n_5, - ray_2)), 4.6999998092651367f) * 0.9570000171661377f;
    var color_7 : vec3<f32>;
    if(deep_0)
    {
        color_7 = mix(base_2, reflection_0 * vec3<f32>(0.87999999523162842f, 0.99000000953674316f, 1.0399999618530273f), vec3<f32>(min(0.93999999761581421f, 0.046999998390674591f + fresnel_0 * 0.86000001430511475f)));
    }
    else
    {
        color_7 = mix(base_2, mix(base_2 * vec3<f32>(0.52999997138977051f, 0.5899999737739563f, 0.61000001430511475f), reflection_0, vec3<f32>(min(0.95999997854232788f, 0.25f + fresnel_0 * 0.94999998807907104f))), vec3<f32>(wet_0));
    }
    var _S48 : f32 = max(dot(reflect(ray_2, n_5), sun_3), 0.0f);
    return mix(color_7 + vec3<f32>(1.0f, 0.99000000953674316f, 0.9100000262260437f) * vec3<f32>(visibility_0) * vec3<f32>(wet_0) * vec3<f32>((pow(_S48, 1860.0f) * 17.0f + pow(_S48, 140.0f) * 0.67000001668930054f)), fog_0, vec3<f32>((1.0f - exp(range_1 * range_1 * -4.5000000682193786e-05f))));
}
