fn stationFacing_0( left_0 : vec3<f32>,  right_0 : vec3<f32>,  above_0 : vec3<f32>,  below_0 : vec3<f32>) -> vec3<f32>
{
    var across_0 : vec3<f32>;
    if(((abs(right_0.z)) < (abs(left_0.z))))
    {
        across_0 = right_0;
    }
    else
    {
        across_0 = left_0;
    }
    var up_0 : vec3<f32>;
    if(((abs(above_0.z)) < (abs(below_0.z))))
    {
        up_0 = above_0;
    }
    else
    {
        up_0 = below_0;
    }
    var n_0 : vec3<f32> = cross(across_0, up_0);
    return n_0 * vec3<f32>(inverseSqrt(max(dot(n_0, n_0), 9.99999968265522539e-21f)));
}

fn stationRay_0( direction_0 : vec2<f32>,  tap_0 : f32,  height_0 : f32,  distance_0 : f32) -> vec2<f32>
{
    var _S1 : f32 = tap_0 + 0.5f;
    return round(direction_0 * vec2<f32>((1.5f + min(128.0f, 0.37999999523162842f * height_0 / distance_0) / 324.0f * _S1 * _S1)));
}

fn stationBlock_0( n_1 : vec3<f32>,  v_0 : vec3<f32>) -> f32
{
    var squared_0 : f32 = dot(v_0, v_0);
    return max(0.0f, dot(n_1, v_0) * inverseSqrt(max(squared_0, 9.99999993922529029e-09f)) - 0.075000002980232239f) * max(0.0f, 1.0f - squared_0 * 3.0f);
}

fn stationTurn_0( d_0 : vec2<f32>) -> vec2<f32>
{
    var _S2 : f32 = d_0.x;
    var _S3 : f32 = d_0.y;
    return vec2<f32>(-0.73737001419067383f * _S2 + 0.67549002170562744f * _S3, -0.67549002170562744f * _S2 - 0.73737001419067383f * _S3);
}

fn stationCompress_0( color_0 : vec3<f32>) -> vec3<f32>
{
    var c_0 : vec3<f32> = color_0 / vec3<f32>((1.0f + max(dot(color_0, vec3<f32>(0.2125999927520752f, 0.71520000696182251f, 0.072200000286102295f)), 0.0f)));
    var _S4 : f32 = c_0.z;
    var orange_0 : f32 = c_0.x - _S4;
    var middle_0 : f32 = _S4 + orange_0 * 0.5f;
    var green_0 : f32 = c_0.y - middle_0;
    return vec3<f32>(middle_0 + green_0 * 0.5f, orange_0, green_0);
}

fn stationMotion_0( followed_0 : vec2<f32>,  jitter_1 : vec2<f32>,  before_0 : vec3<f32>) -> vec2<f32>
{
    var _S5 : vec2<f32> = vec2<f32>(0.5f);
    return followed_0 - jitter_1 * _S5 - (before_0.xy / vec2<f32>(max(before_0.z, 9.9999997473787516e-05f)) * _S5 + _S5);
}

fn stationCubic_0( f_0 : f32) -> vec4<f32>
{
    var _S6 : f32 = f_0 * f_0;
    var _S7 : f32 = _S6 * f_0;
    var _S8 : f32 = _S7 * 0.5f;
    var a_0 : f32 = _S6 - _S8 - f_0 * 0.5f;
    var b_0 : f32 = _S7 * 1.5f - _S6 * 2.5f + 1.0f;
    var d_1 : f32 = _S8 - _S6 * 0.5f;
    return vec4<f32>(a_0, b_0, 1.0f - a_0 - b_0 - d_1, d_1);
}

fn stationExpand_0( c_1 : vec3<f32>) -> vec3<f32>
{
    var _S9 : f32 = c_1.z;
    var middle_1 : f32 = c_1.x - _S9 * 0.5f;
    var _S10 : f32 = c_1.y;
    var blue_0 : f32 = middle_1 - _S10 * 0.5f;
    var _S11 : vec3<f32> = max(vec3<f32>(blue_0 + _S10, _S9 + middle_1, blue_0), vec3<f32>(0.0f));
    return _S11 / vec3<f32>(max(1.0f - dot(_S11, vec3<f32>(0.2125999927520752f, 0.71520000696182251f, 0.072200000286102295f)), 0.0010000000474974513f));
}

fn stationTemporal_0( color_1 : vec3<f32>,  history_0 : vec3<f32>,  mean_0 : vec3<f32>,  squares_0 : vec3<f32>,  motionPixels_0 : vec2<f32>) -> vec3<f32>
{
    var spread_0 : vec3<f32> = sqrt(max(squares_0 - mean_0 * mean_0, vec3<f32>(0.0f))) * vec3<f32>(1.25f);
    return stationExpand_0(mix(clamp(stationCompress_0(history_0), mean_0 - spread_0, mean_0 + spread_0), stationCompress_0(color_1), vec3<f32>(mix(0.079999998211860657f, 0.2199999988079071f, saturate(length(motionPixels_0) * 0.25f)))));
}

fn stationCrisp_0( middle_2 : f32,  around_0 : vec4<f32>) -> f32
{
    var _S12 : f32 = around_0.x;
    var _S13 : f32 = around_0.y;
    var _S14 : f32 = around_0.z;
    var _S15 : f32 = around_0.w;
    var _S16 : f32 = min(middle_2, min(min(_S12, _S13), min(_S14, _S15)));
    var _S17 : f32 = max(middle_2, max(max(_S12, _S13), max(_S14, _S15)));
    var sharp_0 : f32 = clamp(middle_2 + (middle_2 - dot(around_0, vec4<f32>(0.25f))) * sqrt(saturate(min(_S16, 1.0f - _S17) / max(_S17, 0.0010000000474974513f))) * 0.69999998807907104f, _S16 * 0.93999999761581421f, min(_S17 * 1.0499999523162842f, 0.99000000953674316f));
    return sharp_0 * (1.0f - middle_2) / max(middle_2 * (1.0f - sharp_0), 9.9999997473787516e-05f);
}

fn stationOpen_0( blocked_0 : f32,  soften_0 : f32) -> f32
{
    return mix(clamp(1.0f - blocked_0 * 0.12800000607967377f, 0.34000000357627869f, 1.0f), 1.0f, soften_0);
}

fn stationOccluded_0( color_2 : vec3<f32>,  found_0 : f32,  bounced_0 : bool) -> vec3<f32>
{
    var _S18 : f32;
    if(bounced_0)
    {
        _S18 = 0.75f;
    }
    else
    {
        _S18 = 0.0f;
    }
    return color_2 * vec3<f32>(mix(mix(found_0, 1.0f, _S18), 1.0f, smoothstep(0.34999999403953552f, 1.0f, dot(color_2, vec3<f32>(0.33000001311302185f)))));
}
