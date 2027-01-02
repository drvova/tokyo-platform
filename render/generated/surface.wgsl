fn stationSlide_0( uv_0 : vec2<f32>,  slides_1 : f32,  seconds_0 : f32,  summer_0 : bool) -> vec3<f32>
{
    var turn_0 : f32;
    if(summer_0)
    {
        turn_0 = 0.0f;
    }
    else
    {
        turn_0 = seconds_0 / 6.0f;
    }
    return vec3<f32>(fract((uv_0.x + (floor(turn_0) + smoothstep(0.88333332538604736f, 1.0f, fract(turn_0)))) / slides_1), uv_0.y, 1.0f / slides_1);
}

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

fn stationTileNormal_0( mapped_0 : vec3<f32>,  heights_1 : vec3<f32>,  reach_1 : vec2<f32>,  span_0 : vec2<f32>) -> vec3<f32>
{
    var slope_1 : vec2<f32> = stationTileSlope_0(heights_1, reach_1, span_0);
    return normalize(mapped_0 - vec3<f32>(slope_1.x, 0.0f, slope_1.y));
}

fn stationEmboss_0( n_1 : vec3<f32>,  across_1 : vec3<f32>,  along_0 : vec3<f32>,  gradient_0 : vec2<f32>) -> vec3<f32>
{
    var a_0 : vec3<f32> = cross(along_0, n_1);
    var area_0 : f32 = dot(across_1, a_0);
    return normalize(n_1 - vec3<f32>(f32((i32(sign((area_0)))))) * (a_0 * vec3<f32>(gradient_0.x) + cross(n_1, across_1) * vec3<f32>(gradient_0.y)) / vec3<f32>(max(abs(area_0), 9.99999997475242708e-07f)));
}

fn compareShadow_0( uv_1 : vec2<f32>,  z_0 : f32) -> f32
{
    return (textureSampleCompareLevel((shadow_map), (shadow_sampler), (uv_1), (z_0)));
}

fn stationSpiral_0( tap_0 : i32,  turn_1 : f32) -> vec2<f32>
{
    var _S2 : f32 = f32(tap_0);
    var angle_0 : f32 = _S2 * 2.3999631404876709f + turn_1;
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
    var uv_2 : vec2<f32> = clip_0.xy * _S4 + vec2<f32>(0.5f);
    var _S5 : bool;
    if((any(((uv_2 < vec2<f32>(0.0f))))))
    {
        _S5 = true;
    }
    else
    {
        _S5 = (any(((uv_2 > vec2<f32>(1.0f)))));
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
        return compareShadow_0(uv_2, clip_0.z + 1.2999999853491317e-05f);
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
        var gap_0 : f32 = readBlocker_0(vec2<i32>(saturate(uv_2 + delta_0 * _S10) * (size_0 - vec2<f32>(1.0f)))) - clip_0.z - dot(_S9, delta_0) - 1.2999999853491317e-05f;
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
        var lit_1 : f32 = lit_0 + compareShadow_0(uv_2 + delta_1 * _S10, clip_0.z + dot(_S9, delta_1) + 1.2999999853491317e-05f);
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

fn stationSeeded_0( cell_2 : vec2<f32>) -> vec4<f32>
{
    return fract(vec4<f32>(stationScramble_0(cell_2 + vec2<f32>(2026.0f))) * vec4<f32>(0.99989998340606689f, 57.310001373291016f, 911.70001220703125f, 7919.2998046875f));
}

fn stationTileUV_0( grid_1 : vec2<f32>,  own_0 : vec4<f32>) -> vec4<f32>
{
    var pick_0 : f32 = floor(own_0.x * 16.0f);
    var _S16 : f32 = floor(pick_0 * 0.25f);
    var _S17 : vec2<f32> = vec2<f32>(0.5f);
    var _S18 : vec2<f32> = vec2<f32>((vec2<i32>(sign((own_0.yz - _S17)))));
    return vec4<f32>(vec2<f32>(pick_0 - 4.0f * _S16, _S16) + ((fract(grid_1) - _S17) * _S18 + _S17), _S18) * vec4<f32>(0.25f);
}

fn stationTileVariation_0( cell_3 : vec2<f32>) -> f32
{
    return fract(fract(dot(cell_3, vec2<f32>(0.067110002040863037f, 0.53060001134872437f))) * 52.981998443603516f);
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

fn stationWear_0( scan_0 : f32,  roughness_2 : f32,  metal_1 : f32,  summer_1 : bool) -> f32
{
    if(summer_1)
    {
        return 1.0f;
    }
    var _S19 : bool;
    if((scan_0 > 63.0f))
    {
        _S19 = (scan_0 <= 89.0f);
    }
    else
    {
        _S19 = false;
    }
    if(_S19)
    {
        return 0.20000000298023224f;
    }
    if((scan_0 <= 41.0f))
    {
        _S19 = (roughness_2 < 0.5f);
    }
    else
    {
        _S19 = false;
    }
    if(_S19)
    {
        return 0.30000001192092896f;
    }
    if((scan_0 <= 63.0f))
    {
        if((scan_0 > 41.0f))
        {
            _S19 = true;
        }
        else
        {
            _S19 = (metal_1 <= 0.20000000298023224f);
        }
    }
    else
    {
        _S19 = false;
    }
    var _S20 : f32;
    if(_S19)
    {
        _S20 = 0.5f;
    }
    else
    {
        _S20 = 1.0f;
    }
    return _S20;
}

fn stationVariation_0( at_2 : vec3<f32>,  kind_0 : f32,  seed_0 : f32) -> vec3<f32>
{
    var patches_0 : f32 = stationNoise_0((at_2.xz + vec2<f32>(at_2.y) * vec2<f32>(0.37000000476837158f, -0.61000001430511475f) + vec2<f32>(kind_0) * vec2<f32>(17.299999237060547f, 5.9000000953674316f) + vec2<f32>(seed_0)) * vec2<f32>(0.80000001192092896f)) * 7.0f;
    return vec3<f32>(floor(patches_0), smoothstep(0.34999999403953552f, 0.64999997615814209f, fract(patches_0)), 0.97500002384185791f + 0.42500001192092896f * sin(patches_0 * 1.7000000476837158f + kind_0));
}

fn stationScanFrame_0( at_3 : vec3<f32>,  geometric_0 : vec3<f32>,  right_0 : ptr<function, vec3<f32>>,  up_0 : ptr<function, vec3<f32>>) -> vec2<f32>
{
    var floorFace_0 : bool = ((abs(geometric_0.y)) > 0.62000000476837158f);
    var _S21 : bool;
    if(((abs(geometric_0.x)) > 0.69999998807907104f))
    {
        _S21 = !floorFace_0;
    }
    else
    {
        _S21 = false;
    }
    var _S22 : vec3<f32>;
    if(_S21)
    {
        _S22 = vec3<f32>(0.0f, 0.0f, 1.0f);
    }
    else
    {
        _S22 = vec3<f32>(1.0f, 0.0f, 0.0f);
    }
    (*right_0) = _S22;
    if(floorFace_0)
    {
        _S22 = vec3<f32>(0.0f, 0.0f, 1.0f);
    }
    else
    {
        _S22 = vec3<f32>(0.0f, 1.0f, 0.0f);
    }
    (*up_0) = _S22;
    return vec2<f32>(dot(at_3, (*right_0)), dot(at_3, _S22)) / vec2<f32>(1.3999999761581421f);
}

fn stationScanRange_0( dx_1 : vec2<f32>,  dy_1 : vec2<f32>,  mirror_0 : bool) -> f32
{
    var pixel_1 : f32 = min(length(dx_1), length(dy_1)) * 1.3999999761581421f;
    var _S23 : f32;
    if(mirror_0)
    {
        _S23 = 0.0f;
    }
    else
    {
        _S23 = 1.0f - smoothstep(0.0024999999441206455f, 0.0099999997764825821f, pixel_1);
    }
    return _S23;
}

fn stationRelief_0( scan_1 : f32) -> f32
{
    var _S24 : f32;
    if((scan_1 <= 41.0f))
    {
        _S24 = 0.059999998658895493f;
    }
    else
    {
        if((scan_1 <= 63.0f))
        {
            _S24 = 0.34999999403953552f;
        }
        else
        {
            _S24 = 1.0f;
        }
    }
    return _S24;
}

fn stationDepth_0( strength_0 : f32,  near_0 : f32,  relief_1 : f32,  metal_2 : f32) -> f32
{
    return 0.010999999940395355f * strength_0 * near_0 * relief_1 * (1.0f - 0.85000002384185791f * saturate(metal_2 * 1.6000000238418579f));
}

fn stationScan_0( scan_2 : f32,  sampleHeights_0 : vec3<f32>,  fine_1 : vec3<f32>,  strength_1 : f32,  near_1 : f32,  metal_3 : f32,  rough_0 : f32) -> vec4<f32>
{
    var relief_2 : f32 = stationRelief_0(scan_2);
    var _S25 : f32 = sampleHeights_0.x;
    var detail_0 : f32 = _S25 - 0.5f;
    var slope_2 : vec2<f32> = sampleHeights_0.yz - vec2<f32>(_S25);
    var _S26 : bool = (scan_2 >= 105.0f);
    var slope_3 : vec2<f32>;
    var detail_1 : f32;
    if(_S26)
    {
        slope_3 = slope_2 * vec2<f32>(3.2914285659790039f);
        detail_1 = detail_0;
    }
    else
    {
        var _S27 : f32 = fine_1.x;
        var detail_2 : f32 = detail_0 + (_S27 - 0.5f) * 0.44999998807907104f * near_1 * relief_2;
        slope_3 = slope_2 * vec2<f32>((0.40000000596046448f + near_1 * relief_2 * 1.6000000238418579f)) + (fine_1.yz - vec2<f32>(_S27)) * vec2<f32>(0.69999998807907104f) * vec2<f32>(near_1) * vec2<f32>(relief_2);
        detail_1 = detail_2;
    }
    var slope_4 : vec2<f32> = slope_3 * vec2<f32>((strength_1 * (1.0f - metal_3 * 0.60000002384185791f)));
    var hollow_0 : f32 = 1.0f - near_1 * relief_2 * strength_1 * 0.5f * smoothstep(0.019999999552965164f, 0.30000001192092896f, - detail_1) * (1.0f - metal_3 * 0.69999998807907104f);
    var contrast_0 : f32;
    if(_S26)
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
    var _S28 : f32 = detail_1 * strength_1;
    var gain_0 : f32 = max(1.0f + _S28 * contrast_0, 0.10000000149011612f) * hollow_0;
    var _S29 : vec2<f32> = slope_4 * vec2<f32>(0.94999998807907104f);
    if((scan_2 <= 41.0f))
    {
        detail_1 = 0.89999997615814209f;
    }
    else
    {
        detail_1 = 0.60000002384185791f;
    }
    return vec4<f32>(_S29, gain_0, clamp(rough_0 - _S28 * detail_1, 0.059999998658895493f, 1.0f));
}

fn stationWeatherUV_0( p_1 : vec3<f32>,  normal_0 : vec3<f32>) -> vec2<f32>
{
    if(((abs(normal_0.y)) > 0.68000000715255737f))
    {
        return p_1.xz;
    }
    var _S30 : f32;
    if(((abs(normal_0.x)) > 0.69999998807907104f))
    {
        _S30 = p_1.z;
    }
    else
    {
        _S30 = p_1.x;
    }
    return vec2<f32>(_S30, - p_1.y);
}

fn stationDecay_0( detail_3 : vec3<f32>,  stain_0 : f32,  runs_0 : f32,  grain_0 : f32,  metal_4 : f32,  height_1 : f32,  facing_0 : f32,  wear_0 : f32) -> vec4<f32>
{
    var damage_0 : f32 = stain_0 * 0.57999998331069946f + detail_3.x * 0.34999999403953552f + runs_0 * 0.25999999046325684f + detail_3.z * 0.075999997556209564f + 0.052000001072883606f + grain_0 * 0.62999999523162842f;
    var solid_0 : f32 = smoothstep(0.079999998211860657f, 0.51999998092651367f, metal_4);
    var loss_0 : f32 = smoothstep(0.76999998092651367f, 1.0800000429153442f, damage_0 + solid_0 * 0.078000001609325409f);
    var growth_0 : f32 = smoothstep(0.92000001668930054f, 1.2100000381469727f, damage_0 + (1.0f - smoothstep(0.05000000074505806f, 0.88999998569488525f, abs(height_1))) * 0.34799998998641968f + step(0.68000000715255737f, facing_0) * 0.14100000262260437f);
    var corrosion_0 : f32 = clamp(0.070000000298023224f + solid_0 * 0.8399999737739563f + step(2.7999999523162842f, height_1) * 0.25999999046325684f, 0.0f, 0.88999998569488525f);
    var _S31 : bool = wear_0 == 2.0f;
    var _S32 : f32;
    if(_S31)
    {
        _S32 = loss_0 * 0.4699999988079071f;
    }
    else
    {
        _S32 = loss_0;
    }
    var _S33 : f32;
    if(_S31)
    {
        _S33 = 0.30000001192092896f;
    }
    else
    {
        _S33 = corrosion_0;
    }
    return vec4<f32>(damage_0, _S32, growth_0, _S33);
}

fn stationWeather_0( metal_5 : f32,  detail_4 : f32,  flaked_0 : f32) -> vec2<f32>
{
    return vec2<f32>(clamp(0.6600000262260437f + detail_4 * 0.27000001072883606f - smoothstep(0.079999998211860657f, 0.51999998092651367f, metal_5) * 0.14000000059604645f, 0.4699999988079071f, 1.0f), metal_5 * 0.23999999463558197f * (1.0f - flaked_0));
}

fn stationRuin_0( color_2 : vec3<f32>,  decay_0 : vec4<f32>,  detail_5 : f32,  grain_1 : f32,  seam_0 : f32,  flaked_1 : f32,  oxide_0 : vec3<f32>,  green_0 : vec3<f32>,  wear_1 : f32) -> vec3<f32>
{
    var _S34 : vec3<f32> = pow(max(mix(color_2, vec3<f32>(dot(color_2, vec3<f32>(0.25999999046325684f, 0.60000002384185791f, 0.14000000059604645f))), vec3<f32>(0.43000000715255737f)), vec3<f32>(0.0010000000474974513f)), vec3<f32>(0.8399999737739563f)) * vec3<f32>(0.88999998569488525f, 0.93000000715255737f, 0.88700002431869507f);
    var _S35 : f32;
    if(wear_1 == 2.0f)
    {
        _S35 = 1.1399999856948853f;
    }
    else
    {
        _S35 = 1.0f;
    }
    return mix(mix(_S34 * vec3<f32>(_S35), mix(vec3<f32>(0.11500000208616257f, 0.12399999797344208f, 0.10300000011920929f) * vec3<f32>((grain_1 * 4.0f + 0.5f)), oxide_0, vec3<f32>(decay_0.w)), vec3<f32>(flaked_1)) * vec3<f32>(clamp(0.88999998569488525f + grain_1 * 0.2199999988079071f + detail_5 * 0.25999999046325684f - smoothstep(0.4699999988079071f, 0.99000000953674316f, decay_0.x) * 0.34999999403953552f - seam_0 * 0.25f, 0.14000000059604645f, 1.0499999523162842f)), green_0, vec3<f32>((decay_0.z * 0.93999999761581421f)));
}

fn stationPatchIndex_0( at_4 : vec2<f32>) -> f32
{
    return stationNoise_0(at_4 * vec2<f32>(0.33000001311302185f)) * 8.0f;
}

fn stationPatches_0( index_0 : f32) -> vec4<f32>
{
    var first_0 : f32 = floor(index_0) + 2026.0f;
    var _S36 : f32 = first_0 + 1.0f;
    return sin(vec4<f32>(3.0f, 7.0f, 3.0f, 7.0f) * vec4<f32>(first_0, first_0, _S36, _S36));
}

fn stationGrowth_0( x_1 : f32,  margin_0 : f32,  stain_1 : f32,  detail_6 : f32,  grain_2 : f32,  mudHeight_0 : f32) -> vec4<f32>
{
    var edge_0 : f32 = abs(x_1);
    var _S37 : f32 = abs(margin_0);
    var _S38 : f32 = mudHeight_0 - 0.5f;
    var growth_1 : f32 = smoothstep(0.62300002574920654f, 0.85100001096725464f, stain_1 * 0.56999999284744263f + detail_6 * 0.46000000834465027f + grain_2 * 0.68999999761581421f + (1.0f - smoothstep(0.20999999344348907f, 1.2300000190734863f, min(edge_0, abs(edge_0 - 3.8599998950958252f)))) * 0.28999999165534973f + (1.0f - smoothstep(0.014999999664723873f, 0.34999999403953552f, _S37)) * 0.31000000238418579f + _S38 * 0.23999999463558197f);
    var mud_0 : f32 = smoothstep(0.51999998092651367f, 0.63999998569488525f, stain_1 + _S38 * 0.20000000298023224f);
    return vec4<f32>(growth_1, smoothstep(-0.02199999988079071f, 0.090999998152256012f, margin_0), mud_0, growth_1 * mud_0 * (1.0f - smoothstep(0.0f, 0.5f, _S37)));
}

fn stationMoss_0( sprigs_0 : vec3<f32>,  detail_7 : f32,  grain_3 : f32) -> vec3<f32>
{
    return mix(sprigs_0 * vec3<f32>(1.0800000429153442f, 1.7699999809265137f, 0.93999999761581421f), vec3<f32>(0.097999997437000275f, 0.23299999535083771f, 0.018999999389052391f) * vec3<f32>((0.25999999046325684f + detail_7 * 0.85000002384185791f + grain_3 * 2.2400000095367432f)), vec3<f32>(0.43000000715255737f));
}

fn stationFlakes_0( grain_4 : f32,  detail_8 : f32,  flaked_2 : f32,  seam_1 : f32) -> f32
{
    return grain_4 * 0.0020000000949949026f + detail_8 * 0.00139999995008111f + flaked_2 * 0.00085000001126900315f - seam_1 * 0.0020000000949949026f;
}

fn stationSoil_0( base_0 : vec3<f32>,  earth_0 : vec4<f32>,  moss_0 : vec3<f32>,  cover_0 : vec4<f32>,  detail_9 : f32,  seam_2 : f32,  flakes_0 : f32) -> vec4<f32>
{
    var _S39 : f32 = cover_0.z;
    var _S40 : f32 = cover_0.x;
    var _S41 : f32 = cover_0.y;
    var color_3 : vec3<f32> = mix(base_0 * vec3<f32>(1.2699999809265137f) * vec3<f32>((0.56999999284744263f + detail_9)), mix(moss_0, earth_0.xyz * vec3<f32>(1.25f, 1.2000000476837158f, 1.1000000238418579f), vec3<f32>(_S39)) * vec3<f32>((1.0f - cover_0.w * 0.44999998807907104f)), vec3<f32>((_S40 * (1.0f - _S41 * 0.81000000238418579f)))) * vec3<f32>((1.0f - seam_2 * 0.81000000238418579f));
    return vec4<f32>(color_3, (flakes_0 + _S40 * (0.0060000000521540642f + earth_0.w * _S39 * 0.014000000432133675f) + dot(color_3, vec3<f32>(0.30000001192092896f, 0.62000000476837158f, 0.079999998211860657f)) * 0.0060000000521540642f - seam_2 * 0.008999999612569809f) * (1.0f - _S41 * 0.69999998807907104f));
}

fn stationSoilFinish_0( metal_6 : f32,  flaked_3 : f32,  cover_1 : f32) -> vec2<f32>
{
    return vec2<f32>(0.89999997615814209f - cover_1 * 0.5f, metal_6 * 0.23999999463558197f * (1.0f - flaked_3));
}

fn stationSteel_0( p_2 : vec3<f32>,  n_3 : vec3<f32>,  pixel_2 : f32) -> vec3<f32>
{
    var across_2 : f32 = p_2.y - p_2.x * f32((i32(sign((n_3.x + 0.0010000000474974513f)))));
    var _S42 : f32 = p_2.z;
    var lines_1 : f32 = (stationNoise_0(vec2<f32>(_S42 * 9.0f, across_2 * 2900.0f)) - 0.5f) * (1.0f - smoothstep(9.9999997473787516e-05f, 0.00039999998989515007f, pixel_2)) + (stationNoise_0(vec2<f32>(_S42 * 3.0999999046325684f + 40.0f, across_2 * 460.0f)) - 0.5f) * (1.0f - smoothstep(0.00079999997979030013f, 0.0030000000260770321f, pixel_2));
    var slid_0 : f32 = smoothstep(0.55000001192092896f, 0.85000002384185791f, stationNoise_0(vec2<f32>(_S42 * 95.0f, across_2 * 4.0f + 7.0f))) * smoothstep(0.30000001192092896f, 0.89999997615814209f, n_3.y);
    var _S43 : vec2<f32> = vec2<f32>(31.0f);
    var _S44 : f32 = 0.11999999731779099f * stationNoise_0(p_2.zy * _S43 + p_2.xx * _S43);
    return vec3<f32>(1.0f + 0.15999999642372131f * lines_1 + 0.2199999988079071f * slid_0 - _S44, _S44 + 0.079999998211860657f * lines_1 - 0.10000000149011612f * slid_0, lines_1 * 0.15999999642372131f);
}

fn stationMirror_0( ray_0 : vec3<f32>,  n_4 : vec3<f32>,  roughness_3 : f32) -> vec4<f32>
{
    var r2_0 : f32 = roughness_3 * roughness_3;
    return vec4<f32>(normalize(mix(reflect(ray_0, n_4), n_4, vec3<f32>((r2_0 * r2_0)))), roughness_3 * (2.0f - roughness_3));
}

fn stationCoating_0( metal_7 : f32,  rough_1 : f32) -> f32
{
    return (1.0f - smoothstep(0.30000001192092896f, 0.40000000596046448f, metal_7)) * (1.0f - smoothstep(0.41999998688697815f, 0.51999998092651367f, rough_1));
}

fn stationCoat_0( strength_2 : f32,  nv_0 : f32,  vh_0 : f32) -> vec2<f32>
{
    return vec2<f32>(strength_2) * (vec2<f32>(0.039999999105930328f) + vec2<f32>(0.95999997854232788f) * pow(vec2<f32>(1.0f) - saturate(vec2<f32>(nv_0, vh_0)), vec2<f32>(5.0f)));
}

fn stationDrowned_0( position_1 : vec3<f32>,  color_4 : vec3<f32>,  detail_10 : vec3<f32>,  stain_2 : f32,  grain_5 : f32,  runs_1 : f32,  oxide_1 : vec3<f32>,  green_1 : vec3<f32>) -> vec3<f32>
{
    var center_0 : f32 = abs(abs(position_1.x) - 5.9899997711181641f);
    var _S45 : bool;
    if(((abs(center_0 - 0.56749999523162842f)) < 0.082999996840953827f))
    {
        _S45 = ((position_1.y) > -1.2699999809265137f);
    }
    else
    {
        _S45 = false;
    }
    if(_S45)
    {
        return mix(mix(vec3<f32>(0.17000000178813934f, 0.061999998986721039f, 0.018999999389052391f), vec3<f32>(0.50999999046325684f, 0.23999999463558197f, 0.078000001609325409f), vec3<f32>((detail_10.x * 0.6600000262260437f + detail_10.z * 0.23999999463558197f))), oxide_1, vec3<f32>(0.47999998927116394f)) * vec3<f32>((0.74000000953674316f + grain_5 + stain_2 * 0.23999999463558197f));
    }
    return mix(mix(color_4 * vec3<f32>(1.4700000286102295f, 1.3400000333786011f, 1.1399999856948853f), mix(color_4 * vec3<f32>(1.3700000047683716f, 1.0099999904632568f, 0.75999999046325684f), oxide_1, vec3<f32>(0.18000000715255737f)) * vec3<f32>((0.57999998331069946f + runs_1 * 0.6600000262260437f + detail_10.z * 0.15999999642372131f)), vec3<f32>((step(abs(fract(position_1.z / 0.625f) - 0.5f), 0.19900000095367432f) * step(center_0, 1.0449999570846558f)))), green_1 * vec3<f32>(0.8399999737739563f, 1.1699999570846558f, 0.70999997854232788f), vec3<f32>((smoothstep(0.54000002145767212f, 0.87000000476837158f, detail_10.x * 0.6600000262260437f + stain_2 * 0.40999999642372131f + grain_5 * 0.2199999988079071f) * 0.72000002861022949f)));
}

fn stationTrackBed_0( p_3 : vec3<f32>) -> f32
{
    var x_2 : f32 = abs(p_3.x);
    return smoothstep(0.0020000000949949026f, 0.029999999329447746f, min(x_2 - 4.25f, 8.3500003814697266f - x_2)) * step(p_3.y, -1.0700000524520874f);
}

fn stationRoomChance_0( room_0 : f32,  i_1 : f32) -> f32
{
    return fract(sin(room_0 * 12.989800453186035f + i_1 * 78.233001708984375f) * 43758.546875f);
}

fn stationWindow_0( uv_3 : vec2<f32>,  footprint_1 : vec2<f32>,  normal_1 : vec3<f32>,  viewRay_0 : vec3<f32>,  room_1 : f32,  metal_8 : f32,  lamp_0 : f32,  emission_0 : ptr<function, vec3<f32>>) -> vec4<f32>
{
    var _S46 : vec3<f32> = vec3<f32>(vec3<i32>(i32(0)));
    (*emission_0) = _S46;
    var glass_0 : f32 = smoothstep(0.25f, 0.41999998688697815f, metal_8) * step(abs(normal_1.y), 0.5f);
    if(glass_0 == 0.0f)
    {
        return vec4<f32>(vec4<i32>(i32(0)));
    }
    var ray_1 : vec3<f32> = vec3<f32>(dot(viewRay_0, normalize(cross(vec3<f32>(0.0f, 1.0f, 0.0f), normal_1))), viewRay_0.y, max(- dot(viewRay_0, normal_1), 0.019999999552965164f));
    var row_1 : f32 = floor((1.0f - uv_3.y) * 8.0f);
    var is_office_0 : bool;
    if(row_1 == 1.0f)
    {
        is_office_0 = true;
    }
    else
    {
        is_office_0 = row_1 == 3.0f;
    }
    if(is_office_0)
    {
        is_office_0 = true;
    }
    else
    {
        is_office_0 = row_1 == 6.0f;
    }
    var lit_2 : f32 = smoothstep(0.019999999552965164f, 0.20000000298023224f, lamp_0);
    var pixel_3 : f32 = max(footprint_1.x, footprint_1.y) * 8.0f;
    const ROOM_0 : vec3<f32> = vec3<f32>(3.0999999046325684f, 3.0999999046325684f, 3.7999999523162842f);
    var step_in_0 : vec3<f32> = ray_1 / ROOM_0;
    var _S47 : vec3<f32> = vec3<f32>(9.9999997473787516e-05f);
    var d_0 : vec3<f32> = select(step_in_0, _S47, ((abs(step_in_0)) < _S47));
    var entry_0 : vec3<f32> = vec3<f32>(fract(uv_3 * vec2<f32>(8.0f)), 0.0f);
    var to_wall_0 : vec3<f32> = (step(_S46, d_0) - entry_0) / d_0;
    var _S48 : f32 = to_wall_0.y;
    var _S49 : f32 = to_wall_0.z;
    var _S50 : f32 = min(to_wall_0.x, min(_S48, _S49));
    var hit_0 : vec3<f32> = entry_0 + d_0 * vec3<f32>(_S50);
    var plaster_0 : vec3<f32> = mix(vec3<f32>(0.75999999046325684f, 0.69999998807907104f, 0.60000002384185791f), vec3<f32>(0.60000002384185791f, 0.6600000262260437f, 0.64999997615814209f), vec3<f32>(stationRoomChance_0(room_1, 1.0f)));
    var _S51 : vec3<f32> = plaster_0 * vec3<f32>(0.85000002384185791f);
    var is_covered_0 : bool;
    var color_5 : vec3<f32>;
    if(_S50 == _S48)
    {
        if(((d_0.y) > 0.0f))
        {
            color_5 = vec3<f32>(0.80000001192092896f);
        }
        else
        {
            if(is_office_0)
            {
                color_5 = vec3<f32>(0.27000001072883606f, 0.30000001192092896f, 0.33000001311302185f);
            }
            else
            {
                color_5 = vec3<f32>(0.36000001430511475f, 0.2199999988079071f, 0.11999999731779099f);
            }
        }
    }
    else
    {
        if(_S50 == _S49)
        {
            var left_0 : f32 = 0.10000000149011612f + 0.5f * stationRoomChance_0(room_1, 2.0f);
            var tall_0 : f32 = 0.44999998807907104f + 0.30000001192092896f * stationRoomChance_0(room_1, 3.0f);
            var _S52 : f32 = hit_0.x;
            if((_S52 > left_0))
            {
                is_covered_0 = (_S52 < (left_0 + 0.30000001192092896f));
            }
            else
            {
                is_covered_0 = false;
            }
            if(is_covered_0)
            {
                is_covered_0 = ((hit_0.y) < tall_0);
            }
            else
            {
                is_covered_0 = false;
            }
            var picture_0 : vec2<f32> = abs(vec2<f32>(_S52 - fract(left_0 + 0.55000001192092896f), hit_0.y - 0.57999998331069946f)) - vec2<f32>(0.090000003576278687f, 0.070000000298023224f);
            if(is_covered_0)
            {
                color_5 = vec3<f32>(0.25f, 0.15999999642372131f, 0.10000000149011612f) + vec3<f32>((0.20000000298023224f * stationRoomChance_0(room_1, 4.0f)));
            }
            else
            {
                color_5 = plaster_0;
            }
            if(((max(picture_0.x, picture_0.y)) < 0.0f))
            {
                color_5 = vec3<f32>(0.20000000298023224f, 0.30000001192092896f, 0.37999999523162842f);
            }
        }
        else
        {
            color_5 = _S51;
        }
    }
    var _S53 : f32 = d_0.z;
    var place_0 : vec3<f32> = entry_0 + d_0 * vec3<f32>((0.5f / _S53));
    var hit_1 : vec3<f32>;
    if(((0.5f / _S53) < _S50))
    {
        var from_middle_0 : f32 = abs(place_0.x - 0.30000001192092896f - 0.40000000596046448f * stationRoomChance_0(room_1, 5.0f));
        if((from_middle_0 < 0.25999999046325684f))
        {
            is_covered_0 = ((place_0.y) < 0.25999999046325684f);
        }
        else
        {
            is_covered_0 = false;
        }
        var _S54 : f32 = from_middle_0 - 0.10000000149011612f;
        var _S55 : f32 = abs(place_0.y - 0.33000001311302185f) - 0.070000000298023224f;
        var _S56 : bool;
        if(is_covered_0)
        {
            _S56 = true;
        }
        else
        {
            _S56 = ((max(_S54, _S55)) < 0.0f);
        }
        if(_S56)
        {
            if(is_covered_0)
            {
                color_5 = mix(vec3<f32>(0.30000001192092896f, 0.12999999523162842f, 0.090000003576278687f), vec3<f32>(0.12999999523162842f, 0.18000000715255737f, 0.25f), vec3<f32>(stationRoomChance_0(room_1, 6.0f)));
            }
            else
            {
                color_5 = vec3<f32>(0.079999998211860657f, 0.11999999731779099f, 0.059999998658895493f);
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
    var away_0 : vec3<f32> = (hit_1 - vec3<f32>(0.5f, 0.94999998807907104f, 0.5f)) * ROOM_0;
    var light_0 : vec3<f32>;
    if(is_office_0)
    {
        light_0 = vec3<f32>(1.0f, 0.77999997138977051f, 0.51999998092651367f);
    }
    else
    {
        light_0 = vec3<f32>(1.0f, 0.51999998092651367f, 0.20000000298023224f);
    }
    var bulb_0 : vec3<f32> = light_0 * vec3<f32>(lit_2);
    var light_1 : vec3<f32> = color_5 * bulb_0 * vec3<f32>(2.5999999046325684f) / vec3<f32>((0.69999998807907104f + dot(away_0, away_0))) + bulb_0 * vec3<f32>(2.0f) * vec3<f32>(step(length(away_0.xz), 0.30000001192092896f)) * vec3<f32>(step(0.99000000953674316f, hit_1.y));
    var color_6 : vec3<f32> = color_5 * vec3<f32>((0.55000001192092896f * exp(-2.0f * hit_1.z)));
    var cloth_0 : vec3<f32> = entry_0 + d_0 * vec3<f32>((0.05000000074505806f / _S53));
    var detail_11 : f32 = 1.0f - smoothstep(0.0040000001899898052f, 0.016000000759959221f, pixel_3);
    var drawn_0 : f32;
    if(((stationRoomChance_0(room_1, 8.0f)) < 0.25f))
    {
        drawn_0 = 1.0f;
    }
    else
    {
        drawn_0 = 0.10000000149011612f + 0.2199999988079071f * stationRoomChance_0(room_1, 7.0f);
    }
    if(is_office_0)
    {
        is_covered_0 = ((1.0f - cloth_0.y) < (0.15999999642372131f + 0.60000002384185791f * stationRoomChance_0(room_1, 7.0f)));
    }
    else
    {
        is_covered_0 = ((abs(cloth_0.x - 0.5f)) > (0.5f - drawn_0));
    }
    if(is_covered_0)
    {
        var wave_0 : f32;
        if(is_office_0)
        {
            wave_0 = sin(cloth_0.y * 210.0f);
        }
        else
        {
            var _S57 : f32 = cloth_0.x;
            wave_0 = sin(_S57 * 95.0f + 2.0f * sin(_S57 * 23.0f));
        }
        var fabric_0 : vec3<f32> = mix(vec3<f32>(0.62000000476837158f, 0.56999999284744263f, 0.47999998927116394f), vec3<f32>(0.4699999988079071f, 0.52999997138977051f, 0.51999998092651367f), vec3<f32>(stationRoomChance_0(room_1, 9.0f))) * vec3<f32>((0.80000001192092896f + 0.20000000298023224f * wave_0 * detail_11));
        var _S58 : vec3<f32> = fabric_0 * vec3<f32>(0.60000002384185791f);
        light_0 = fabric_0 * bulb_0 * vec3<f32>(0.80000001192092896f);
        color_5 = _S58;
    }
    else
    {
        light_0 = light_1;
        color_5 = color_6;
    }
    (*emission_0) = light_0 * vec3<f32>(glass_0) * vec3<f32>(0.86000001430511475f);
    return vec4<f32>(color_5, glass_0);
}

fn stationThickness_0( kind_1 : f32,  uv_4 : vec2<f32>,  base_1 : vec3<f32>) -> f32
{
    if(kind_1 == 1.0f)
    {
        var _S59 : f32 = base_1.y;
        return 1.0399999618530273f - smoothstep(0.039999999105930328f, 0.44999998807907104f, _S59) * 0.50999999046325684f + (1.0f - smoothstep(-0.004999999888241291f, 0.039999999105930328f, _S59 - base_1.x)) * 4.0f;
    }
    if(kind_1 == 2.0f)
    {
        return mix(1.4800000190734863f, 0.49000000953674316f, uv_4.y);
    }
    if(kind_1 == 3.0f)
    {
        return uv_4.x;
    }
    var local_1 : vec2<f32> = fract(uv_4 * vec2<f32>(2.0f));
    var center_1 : f32 = abs(local_1.x - 0.5f);
    var tip_0 : f32 = smoothstep(0.039999999105930328f, 0.93000000715255737f, local_1.y);
    return mix(0.98000001907348633f - tip_0 * 0.34000000357627869f - center_1 * 0.34999999403953552f + (1.0f - smoothstep(0.004999999888241291f, 0.026000000536441803f, center_1)) * 0.63999998569488525f + smoothstep(0.6600000262260437f, 0.93000000715255737f, base_1.x) * 0.34000000357627869f, mix(1.2799999713897705f, 0.31999999284744263f, tip_0), step(0.5f, uv_4.x) * step(uv_4.y, 0.5f));
}

fn stationLeafOptics_0( kind_2 : f32,  uv_5 : vec2<f32>,  base_2 : vec3<f32>,  distant_0 : bool) -> vec2<f32>
{
    if(distant_0)
    {
        return vec2<f32>(0.94999998807907104f, 1.0f);
    }
    if(kind_2 == 4.0f)
    {
        return vec2<f32>(0.86000001430511475f, 1.0f);
    }
    var _S60 : f32 = stationThickness_0(kind_2, uv_5, base_2);
    var _S61 : f32;
    if((kind_2 >= 2.0f))
    {
        _S61 = 1.0f;
    }
    else
    {
        _S61 = 0.0f;
    }
    return vec2<f32>(_S60, _S61);
}

fn stationLeafUV_0( p_4 : vec3<f32>,  crown_0 : bool) -> vec2<f32>
{
    var _S62 : vec2<f32>;
    if(crown_0)
    {
        _S62 = p_4.xz * vec2<f32>(0.046999998390674591f) + p_4.yy * vec2<f32>(0.030999999493360519f);
    }
    else
    {
        _S62 = p_4.xz * vec2<f32>(4.4699997901916504f);
    }
    return _S62;
}

fn stationCrown_0( color_7 : vec3<f32>,  age_0 : f32) -> vec3<f32>
{
    return color_7 * mix(vec3<f32>(0.62000000476837158f, 0.77999997138977051f, 0.55000001192092896f), vec3<f32>(1.4199999570846558f, 1.1599999666213989f, 0.81999999284744263f), vec3<f32>(smoothstep(0.15000000596046448f, 0.69999998807907104f, age_0)));
}

fn stationLily_0( color_8 : vec3<f32>,  blotches_0 : vec2<f32>) -> vec4<f32>
{
    var _S63 : f32 = blotches_0.x;
    var _S64 : f32 = blotches_0.y;
    return vec4<f32>(color_8 * (vec3<f32>((0.68999999761581421f + _S63 * 0.47999998927116394f + _S64 * 0.11999999731779099f)) + vec3<f32>(0.37000000476837158f, -0.44999998807907104f, -0.25999999046325684f) * vec3<f32>(smoothstep(0.63999998569488525f, 0.87999999523162842f, _S63 + _S64 * 0.090000003576278687f))), 0.37000000476837158f + _S63 * 0.25999999046325684f);
}

fn stationLeafFinish_0( color_9 : vec3<f32>,  rough_2 : f32,  kind_3 : f32,  crown_1 : bool,  distant_1 : bool,  variation_1 : vec2<f32>) -> vec4<f32>
{
    if(distant_1)
    {
        return vec4<f32>(color_9, 0.80000001192092896f);
    }
    if(crown_1)
    {
        return vec4<f32>(stationCrown_0(color_9, variation_1.x), rough_2);
    }
    if(kind_3 == 3.0f)
    {
        return stationLily_0(color_9, variation_1);
    }
    return vec4<f32>(color_9, rough_2);
}

fn stationTransmission_0( color_10 : vec3<f32>,  thickness_0 : f32) -> vec3<f32>
{
    var pigment_0 : vec3<f32> = saturate(color_10);
    return mix(pigment_0, sqrt(pigment_0), vec3<f32>(0.54000002145767212f)) * exp(- vec3<f32>(0.81999999284744263f, 0.73000001907348633f, 1.9500000476837158f) * vec3<f32>(thickness_0));
}

fn stationLeafBounce_0( light_2 : vec3<f32>,  transmission_0 : vec3<f32>) -> vec3<f32>
{
    return light_2 * transmission_0 * vec3<f32>(0.46000000834465027f);
}

fn stationLeaf_0( transmission_1 : vec3<f32>,  thickness_1 : f32,  behind_0 : f32,  ahead_0 : f32) -> vec3<f32>
{
    return transmission_1 * exp(- vec3<f32>(0.81999999284744263f, 0.73000001907348633f, 1.9500000476837158f) * vec3<f32>(thickness_1) * vec3<f32>(0.41999998688697815f) * vec3<f32>((1.0f - abs(behind_0)))) * vec3<f32>(max(0.0f, (behind_0 + 0.23999999463558197f) / 1.2400000095367432f)) * vec3<f32>((0.62999999523162842f + 0.72960001230239868f * pow(max(0.0099999997764825821f, 1.2704000473022461f - ahead_0 * 2.0f * 0.51999998092651367f), -1.5f) * 0.33000001311302185f)) / vec3<f32>(3.1415927410125732f);
}

fn stationLeafSun_0( transmission_2 : vec3<f32>,  thickness_2 : f32,  normal_2 : vec3<f32>,  sun_1 : vec3<f32>,  ray_2 : vec3<f32>) -> vec3<f32>
{
    return stationLeaf_0(transmission_2, thickness_2, - dot(normal_2, sun_1), dot(ray_2, sun_1));
}

fn stationLeafLight_0( color_11 : vec3<f32>,  thickness_3 : f32,  n_5 : vec3<f32>,  sun_2 : vec3<f32>,  ray_3 : vec3<f32>,  arriving_0 : vec3<f32>,  probe_0 : vec3<f32>,  bounce_0 : ptr<function, vec3<f32>>) -> vec3<f32>
{
    var through_0 : vec3<f32> = stationTransmission_0(color_11, thickness_3);
    (*bounce_0) = stationLeafBounce_0(probe_0, through_0);
    return arriving_0 * stationLeafSun_0(through_0, thickness_3, n_5, sun_2, ray_3);
}

fn stationShafts_0( origin_0 : vec3<f32>,  stride_0 : vec3<f32>,  pixel_4 : vec2<f32>,  reach_2 : f32,  alignment_0 : f32,  summer_2 : bool) -> vec3<f32>
{
    var _S65 : vec3<f32> = origin_0 + stride_0 * vec3<f32>(fract(52.982917785644531f * fract(dot(pixel_4, vec2<f32>(0.067110560834407806f, 0.0058371499180793762f)))));
    var i_2 : i32 = i32(0);
    var at_5 : vec3<f32> = _S65;
    var lit_3 : f32 = 0.0f;
    loop
    {
        if((i_2 < i32(32)))
        {
        }
        else
        {
            break;
        }
        var lit_4 : f32 = lit_3 + compareShadow_0(at_5.xy, at_5.z);
        var at_6 : vec3<f32> = at_5 + stride_0;
        i_2 = i_2 + i32(1);
        at_5 = at_6;
        lit_3 = lit_4;
    }
    var air_0 : f32 = lit_3 / 32.0f * reach_2 * (0.00052000000141561031f + 1.0f / (0.056000001728534698f + max(0.0f, 1.0f - alignment_0)) * 0.00039999998989515007f);
    if(summer_2)
    {
        at_5 = vec3<f32>(0.93999999761581421f, 0.98000001907348633f, 0.88999998569488525f);
    }
    else
    {
        at_5 = vec3<f32>(1.0f, 0.55699998140335083f, 0.18700000643730164f);
    }
    return at_5 * vec3<f32>(air_0);
}

fn stationGlare_0( place_1 : vec2<f32>,  sun_3 : vec2<f32>,  aspect_0 : f32,  visible_0 : f32) -> vec3<f32>
{
    var v_0 : vec2<f32> = (place_1 - sun_3) * vec2<f32>(aspect_0, 1.0f);
    var l_0 : f32 = length(v_0);
    var _S66 : vec2<f32> = vec2<f32>(0.5f);
    var ghost_0 : f32 = length(place_1 - _S66 + (sun_3 - _S66) * vec2<f32>(0.63999998569488525f));
    return (vec3<f32>(1.0f, 0.46200001239776611f, 0.10400000214576721f) * vec3<f32>((exp(l_0 * -4.9000000953674316f) * 0.12800000607967377f + exp(l_0 * -24.0f) * 0.51999998092651367f)) + vec3<f32>(1.0f, 0.76999998092651367f, 0.4699999988079071f) * vec3<f32>((pow(abs(cos(atan2(v_0.y, v_0.x) * 5.0f + 0.32499998807907104f)), 68.0f) * exp(l_0 * -47.0f))) * vec3<f32>(3.4000000953674316f) + vec3<f32>(0.0020000000949949026f, 0.0030000000260770321f, 0.0010000000474974513f) * vec3<f32>((smoothstep(0.048000000417232513f, 0.071999996900558472f, ghost_0) * (1.0f - smoothstep(0.071999996900558472f, 0.085000000894069672f, ghost_0))))) * vec3<f32>(visible_0);
}

fn stationExposure_0( average_0 : f32,  summer_3 : bool,  night_0 : f32) -> f32
{
    var _S67 : f32;
    if(summer_3)
    {
        _S67 = -3.5f;
    }
    else
    {
        _S67 = -2.7000000476837158f;
    }
    return exp2(clamp((_S67 - average_0) * 0.34999999403953552f, -0.5f, 0.69999998807907104f) * (1.0f - night_0));
}

fn stationGlass_0( lit_5 : vec3<f32>,  mirrored_0 : vec3<f32>,  opacity_1 : f32,  roughness_4 : f32,  facing_1 : f32) -> vec4<f32>
{
    var face_0 : f32 = 0.039999999105930328f + 0.95999997854232788f * pow(1.0f - saturate(facing_1), 5.0f);
    var reflected_0 : f32 = (1.0f - smoothstep(0.20000000298023224f, 0.31999999284744263f, roughness_4)) * 2.0f * face_0 / (1.0f + face_0) * (1.0f - opacity_1);
    var covered_0 : f32 = opacity_1 + reflected_0;
    return vec4<f32>((lit_5 * vec3<f32>(opacity_1) + mirrored_0 * vec3<f32>(reflected_0)) / vec3<f32>(max(covered_0, 9.9999997473787516e-05f)), covered_0);
}
