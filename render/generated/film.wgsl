fn stationToned_0( rgb_0 : vec3<f32>) -> f32
{
    var _S1 : f32 = max(dot(rgb_0, vec3<f32>(0.2125999927520752f, 0.71520000696182251f, 0.072200000286102295f)), 9.9999997473787516e-05f);
    return _S1 / (1.0f + _S1);
}

fn stationCrisp_0( middle_0 : f32,  around_0 : vec4<f32>) -> f32
{
    var _S2 : f32 = around_0.x;
    var _S3 : f32 = around_0.y;
    var _S4 : f32 = around_0.z;
    var _S5 : f32 = around_0.w;
    var _S6 : f32 = min(middle_0, min(min(_S2, _S3), min(_S4, _S5)));
    var _S7 : f32 = max(middle_0, max(max(_S2, _S3), max(_S4, _S5)));
    var sharp_0 : f32 = clamp(middle_0 + (middle_0 - dot(around_0, vec4<f32>(0.25f))) * sqrt(saturate(min(_S6, 1.0f - _S7) / max(_S7, 0.0010000000474974513f))) * 0.69999998807907104f, _S6 * 0.93999999761581421f, min(_S7 * 1.0499999523162842f, 0.99000000953674316f));
    return sharp_0 * (1.0f - middle_0) / max(middle_0 * (1.0f - sharp_0), 9.9999997473787516e-05f);
}

fn stationFocus_0( lens_0 : vec2<f32>,  source_1 : vec2<f32>,  effect_0 : vec4<f32>,  walking_1 : f32,  size_1 : vec2<f32>) -> vec3<f32>
{
    var edge_0 : f32 = dot(lens_0, lens_0);
    var warped_0 : vec2<f32> = lens_0 * vec2<f32>((0.93500000238418579f + edge_0 * 0.032000001519918442f));
    var _S8 : vec2<f32> = vec2<f32>(0.5f);
    var fringe_0 : vec2<f32> = warped_0 * vec2<f32>(edge_0) * vec2<f32>((0.00036999999429099262f + walking_1 * 0.00014000000373926014f)) + (warped_0 * _S8 + _S8 - source_1) * vec2<f32>(effect_0.w) * vec2<f32>(0.0080000003799796104f) + lens_0 * vec2<f32>(effect_0.z) * vec2<f32>(0.0030000000260770321f);
    var uv_1 : vec2<f32> = effect_0.xy;
    var center_0 : vec3<f32> = filmRead_0(uv_1);
    var dx_0 : vec2<f32> = vec2<f32>(1.0f / size_1.x, 0.0f);
    var dy_0 : vec2<f32> = vec2<f32>(0.0f, 1.0f / size_1.y);
    return vec3<f32>(filmRead_0(uv_1 + fringe_0).x, center_0.y, filmRead_0(uv_1 - fringe_0).z) * vec3<f32>(stationCrisp_0(stationToned_0(center_0), vec4<f32>(stationToned_0(filmRead_0(uv_1 + dx_0)), stationToned_0(filmRead_0(uv_1 - dx_0)), stationToned_0(filmRead_0(uv_1 + dy_0)), stationToned_0(filmRead_0(uv_1 - dy_0)))));
}

fn stationShutter_0( uv_3 : vec2<f32>,  color_0 : vec3<f32>,  depth_0 : f32,  before_0 : vec3<f32>,  elapsed_1 : f32,  size_2 : vec2<f32>) -> vec3<f32>
{
    var _S9 : f32 = before_0.z;
    if((_S9 < 0.0099999997764825821f))
    {
        return color_0;
    }
    var _S10 : vec2<f32> = vec2<f32>(0.5f);
    var smear_0 : vec2<f32> = (uv_3 - (before_0.xy / vec2<f32>(_S9) * _S10 + _S10)) * vec2<f32>(min(0.72000002861022949f, 0.0060000000521540642f / max(0.0010000000474974513f, elapsed_1)));
    var extent_0 : f32 = length(smear_0 * size_2);
    if((extent_0 < 1.0f))
    {
        return color_0;
    }
    var smear_1 : vec2<f32> = smear_0 * vec2<f32>(min(1.0f, 11.0f / extent_0));
    var _S11 : vec3<f32> = vec3<f32>(vec3<i32>(i32(0)));
    var i_0 : i32 = i32(-3);
    var sum_0 : vec3<f32> = _S11;
    var weights_0 : f32 = 0.0f;
    loop
    {
        if((i_0 <= i32(3)))
        {
        }
        else
        {
            break;
        }
        var along_0 : vec2<f32> = uv_3 + smear_1 * vec2<f32>(f32(i_0)) * vec2<f32>(0.16666999459266663f);
        var weight_0 : f32 = 1.0f - smoothstep(0.0099999997764825821f, 0.15000000596046448f, abs(filmDepth_0(along_0) / depth_0 - 1.0f));
        var sum_1 : vec3<f32> = sum_0 + filmRead_0(along_0) * vec3<f32>(weight_0);
        var weights_1 : f32 = weights_0 + weight_0;
        i_0 = i_0 + i32(1);
        sum_0 = sum_1;
        weights_0 = weights_1;
    }
    return mix(color_0, sum_0 / vec3<f32>(max(weights_0, 1.0f)), vec3<f32>((smoothstep(1.0f, 3.5f, extent_0) * 0.75999999046325684f)));
}

fn stationGlow_0( uv_5 : vec2<f32>) -> vec3<f32>
{
    return glowRead_0(uv_5, 0.0f) * vec3<f32>(0.25f) + glowRead_0(uv_5, 1.0f) * vec3<f32>(0.23000000417232513f) + glowRead_0(uv_5, 2.0f) * vec3<f32>(0.2199999988079071f) + glowRead_0(uv_5, 3.0f) * vec3<f32>(0.30000001192092896f) + glowRead_0(uv_5, 4.0f) * vec3<f32>(0.34999999403953552f);
}
