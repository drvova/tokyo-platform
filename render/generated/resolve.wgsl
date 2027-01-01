fn stationTowards_0( uv_1 : vec2<f32>,  offset_1 : vec2<f32>,  p_0 : vec3<f32>,  extent_0 : vec2<f32>,  halfView_0 : vec2<f32>) -> vec3<f32>
{
    var _S2 : vec2<f32> = vec2<f32>(2.0f);
    return vec3<f32>((uv_1 * _S2 - vec2<f32>(1.0f) + offset_1 * _S2 / extent_0) * halfView_0, -1.0f) * vec3<f32>(resolveDepth_0(uv_1, offset_1)) - p_0;
}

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

fn stationViewNormal_0( uv_2 : vec2<f32>,  p_1 : vec3<f32>,  extent_1 : vec2<f32>,  halfView_1 : vec2<f32>) -> vec3<f32>
{
    return stationFacing_0(- stationTowards_0(uv_2, vec2<f32>(-1.0f, 0.0f), p_1, extent_1, halfView_1), stationTowards_0(uv_2, vec2<f32>(1.0f, 0.0f), p_1, extent_1, halfView_1), stationTowards_0(uv_2, vec2<f32>(0.0f, 1.0f), p_1, extent_1, halfView_1), - stationTowards_0(uv_2, vec2<f32>(0.0f, -1.0f), p_1, extent_1, halfView_1));
}

fn stationRay_0( direction_0 : vec2<f32>,  tap_0 : f32,  height_0 : f32,  distance_0 : f32) -> vec2<f32>
{
    var _S3 : f32 = tap_0 + 0.5f;
    return round(direction_0 * vec2<f32>((1.5f + min(128.0f, 0.37999999523162842f * height_0 / distance_0) / 324.0f * _S3 * _S3)));
}

fn stationBlock_0( n_1 : vec3<f32>,  v_0 : vec3<f32>) -> f32
{
    var squared_0 : f32 = dot(v_0, v_0);
    return max(0.0f, dot(n_1, v_0) * inverseSqrt(max(squared_0, 9.99999993922529029e-09f)) - 0.075000002980232239f) * max(0.0f, 1.0f - squared_0 * 3.0f);
}

fn stationTurn_0( d_0 : vec2<f32>) -> vec2<f32>
{
    var _S4 : f32 = d_0.x;
    var _S5 : f32 = d_0.y;
    return vec2<f32>(-0.73737001419067383f * _S4 + 0.67549002170562744f * _S5, -0.67549002170562744f * _S4 - 0.73737001419067383f * _S5);
}

fn stationBlocked_0( uv_3 : vec2<f32>,  p_2 : vec3<f32>,  n_2 : vec3<f32>,  noise_0 : f32,  extent_2 : vec2<f32>,  halfView_2 : vec2<f32>) -> f32
{
    var _S6 : f32 = - p_2.z;
    if((_S6 > 40.0f))
    {
        return 0.0f;
    }
    var turn_0 : f32 = noise_0 * 6.2829999923706055f;
    var d_1 : vec2<f32> = vec2<f32>(cos(turn_0), sin(turn_0));
    var i_0 : i32 = i32(0);
    var blocked_0 : f32 = 0.0f;
    loop
    {
        if((i_0 < i32(18)))
        {
        }
        else
        {
            break;
        }
        var blocked_1 : f32 = blocked_0 + stationBlock_0(n_2, stationTowards_0(uv_3, stationRay_0(d_1, f32(i_0), extent_2.y, _S6), p_2, extent_2, halfView_2));
        var _S7 : vec2<f32> = stationTurn_0(d_1);
        var _S8 : i32 = i_0 + i32(1);
        d_1 = _S7;
        i_0 = _S8;
        blocked_0 = blocked_1;
    }
    return blocked_0;
}

fn stationOpen_0( blocked_2 : f32,  soften_0 : f32) -> f32
{
    return mix(clamp(1.0f - blocked_2 * 0.12800000607967377f, 0.34000000357627869f, 1.0f), 1.0f, soften_0);
}

fn stationOccluded_0( color_0 : vec3<f32>,  found_0 : f32,  bounced_0 : bool) -> vec3<f32>
{
    var _S9 : f32;
    if(bounced_0)
    {
        _S9 = 0.75f;
    }
    else
    {
        _S9 = 0.0f;
    }
    return color_0 * vec3<f32>(mix(mix(found_0, 1.0f, _S9), 1.0f, smoothstep(0.34999999403953552f, 1.0f, dot(color_0, vec3<f32>(0.33000001311302185f)))));
}
