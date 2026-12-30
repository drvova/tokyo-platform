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
    var n_1 : vec3<f32> = normalize(lean_0);
    var local_0 : vec3<f32> = vec3<f32>(dot(n_1, axisX_0), dot(n_1, axisY_0), dot(n_1, axisZ_0)) / vec3<f32>(_S6, _S7, _S8);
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

fn stationGrout_0( grid_0 : vec2<f32>,  footprint_0 : vec2<f32>) -> f32
{
    var _S13 : vec2<f32> = vec2<f32>(0.5f);
    var blur_0 : vec2<f32> = min(footprint_0, vec2<f32>(0.2800000011920929f)) * _S13;
    var lines_0 : vec2<f32> = vec2<f32>(1.0f) - smoothstep(vec2<f32>(0.0030000000260770321f, 0.0010000000474974513f) - blur_0, vec2<f32>(0.008999999612569809f, 0.004999999888241291f) + blur_0, _S13 - abs(fract(grid_0) - _S13));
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

fn stationDecay_0( detail_0 : vec3<f32>,  stain_0 : f32,  runs_0 : f32,  grain_0 : f32,  metal_1 : f32,  height_1 : f32,  facing_0 : f32,  wear_0 : f32) -> vec4<f32>
{
    var damage_0 : f32 = stain_0 * 0.57999998331069946f + detail_0.x * 0.34999999403953552f + runs_0 * 0.25999999046325684f + detail_0.z * 0.075999997556209564f + 0.052000001072883606f + grain_0 * 0.62999999523162842f;
    var solid_0 : f32 = smoothstep(0.079999998211860657f, 0.51999998092651367f, metal_1);
    var loss_0 : f32 = smoothstep(0.76999998092651367f, 1.0800000429153442f, damage_0 + solid_0 * 0.078000001609325409f);
    var growth_0 : f32 = smoothstep(0.92000001668930054f, 1.2100000381469727f, damage_0 + (1.0f - smoothstep(0.05000000074505806f, 0.88999998569488525f, abs(height_1))) * 0.34799998998641968f + step(0.68000000715255737f, facing_0) * 0.14100000262260437f);
    var corrosion_0 : f32 = clamp(0.070000000298023224f + solid_0 * 0.8399999737739563f + step(2.7999999523162842f, height_1) * 0.25999999046325684f, 0.0f, 0.88999998569488525f);
    var _S14 : bool = wear_0 == 2.0f;
    var _S15 : f32;
    if(_S14)
    {
        _S15 = loss_0 * 0.4699999988079071f;
    }
    else
    {
        _S15 = loss_0;
    }
    var _S16 : f32;
    if(_S14)
    {
        _S16 = 0.30000001192092896f;
    }
    else
    {
        _S16 = corrosion_0;
    }
    return vec4<f32>(damage_0, _S15, growth_0, _S16);
}

fn stationRuin_0( color_2 : vec3<f32>,  decay_0 : vec4<f32>,  detail_1 : f32,  grain_1 : f32,  seam_0 : f32,  flaked_0 : f32,  oxide_0 : vec3<f32>,  green_0 : vec3<f32>,  wear_1 : f32) -> vec3<f32>
{
    var _S17 : vec3<f32> = pow(max(mix(color_2, vec3<f32>(dot(color_2, vec3<f32>(0.25999999046325684f, 0.60000002384185791f, 0.14000000059604645f))), vec3<f32>(0.43000000715255737f)), vec3<f32>(0.0010000000474974513f)), vec3<f32>(0.8399999737739563f)) * vec3<f32>(0.88999998569488525f, 0.93000000715255737f, 0.88700002431869507f);
    var _S18 : f32;
    if(wear_1 == 2.0f)
    {
        _S18 = 1.1399999856948853f;
    }
    else
    {
        _S18 = 1.0f;
    }
    return mix(mix(_S17 * vec3<f32>(_S18), mix(vec3<f32>(0.11500000208616257f, 0.12399999797344208f, 0.10300000011920929f) * vec3<f32>((grain_1 * 4.0f + 0.5f)), oxide_0, vec3<f32>(decay_0.w)), vec3<f32>(flaked_0)) * vec3<f32>(clamp(0.88999998569488525f + grain_1 * 0.2199999988079071f + detail_1 * 0.25999999046325684f - smoothstep(0.4699999988079071f, 0.99000000953674316f, decay_0.x) * 0.34999999403953552f - seam_0 * 0.25f, 0.14000000059604645f, 1.0499999523162842f)), green_0, vec3<f32>((decay_0.z * 0.93999999761581421f)));
}

fn stationGrowth_0( x_1 : f32,  margin_0 : f32,  stain_1 : f32,  detail_2 : f32,  grain_2 : f32,  mudHeight_0 : f32) -> vec4<f32>
{
    var edge_0 : f32 = abs(x_1);
    var _S19 : f32 = abs(margin_0);
    var _S20 : f32 = mudHeight_0 - 0.5f;
    var growth_1 : f32 = smoothstep(0.62300002574920654f, 0.85100001096725464f, stain_1 * 0.56999999284744263f + detail_2 * 0.46000000834465027f + grain_2 * 0.68999999761581421f + (1.0f - smoothstep(0.20999999344348907f, 1.2300000190734863f, min(edge_0, abs(edge_0 - 3.8599998950958252f)))) * 0.28999999165534973f + (1.0f - smoothstep(0.014999999664723873f, 0.34999999403953552f, _S19)) * 0.31000000238418579f + _S20 * 0.23999999463558197f);
    var mud_0 : f32 = smoothstep(0.51999998092651367f, 0.63999998569488525f, stain_1 + _S20 * 0.20000000298023224f);
    return vec4<f32>(growth_1, smoothstep(-0.02199999988079071f, 0.090999998152256012f, margin_0), mud_0, growth_1 * mud_0 * (1.0f - smoothstep(0.0f, 0.5f, _S19)));
}

fn stationMirror_0( ray_0 : vec3<f32>,  n_2 : vec3<f32>,  roughness_2 : f32) -> vec4<f32>
{
    var r2_0 : f32 = roughness_2 * roughness_2;
    return vec4<f32>(normalize(mix(reflect(ray_0, n_2), n_2, vec3<f32>((r2_0 * r2_0)))), roughness_2 * (2.0f - roughness_2));
}

fn stationWater_0( base_0 : vec3<f32>,  reflection_0 : vec3<f32>,  ray_1 : vec3<f32>,  n_3 : vec3<f32>,  sun_0 : vec3<f32>,  visibility_0 : f32,  wet_0 : f32,  deep_0 : bool,  range_0 : f32,  fog_0 : vec3<f32>) -> vec3<f32>
{
    var fresnel_0 : f32 = 0.024000000208616257f + pow(1.0f - saturate(dot(n_3, - ray_1)), 4.6999998092651367f) * 0.9570000171661377f;
    var color_3 : vec3<f32>;
    if(deep_0)
    {
        color_3 = mix(base_0, reflection_0 * vec3<f32>(0.87999999523162842f, 0.99000000953674316f, 1.0399999618530273f), vec3<f32>(min(0.93999999761581421f, 0.046999998390674591f + fresnel_0 * 0.86000001430511475f)));
    }
    else
    {
        color_3 = mix(base_0, mix(base_0 * vec3<f32>(0.52999997138977051f, 0.5899999737739563f, 0.61000001430511475f), reflection_0, vec3<f32>(min(0.95999997854232788f, 0.25f + fresnel_0 * 0.94999998807907104f))), vec3<f32>(wet_0));
    }
    var _S21 : f32 = max(dot(reflect(ray_1, n_3), sun_0), 0.0f);
    return mix(color_3 + vec3<f32>(1.0f, 0.99000000953674316f, 0.9100000262260437f) * vec3<f32>(visibility_0) * vec3<f32>(wet_0) * vec3<f32>((pow(_S21, 1860.0f) * 17.0f + pow(_S21, 140.0f) * 0.67000001668930054f)), fog_0, vec3<f32>((1.0f - exp(range_0 * range_0 * -4.5000000682193786e-05f))));
}
