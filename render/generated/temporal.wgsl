fn stationCompress_0( color_0 : vec3<f32>) -> vec3<f32>
{
    var c_0 : vec3<f32> = color_0 / vec3<f32>((1.0f + max(dot(color_0, vec3<f32>(0.2125999927520752f, 0.71520000696182251f, 0.072200000286102295f)), 0.0f)));
    var _S3 : f32 = c_0.z;
    var orange_0 : f32 = c_0.x - _S3;
    var middle_0 : f32 = _S3 + orange_0 * 0.5f;
    var green_0 : f32 = c_0.y - middle_0;
    return vec3<f32>(middle_0 + green_0 * 0.5f, orange_0, green_0);
}

fn stationMotion_0( followed_0 : vec2<f32>,  jitter_1 : vec2<f32>,  before_0 : vec3<f32>) -> vec2<f32>
{
    var _S4 : vec2<f32> = vec2<f32>(0.5f);
    return followed_0 - jitter_1 * _S4 - (before_0.xy / vec2<f32>(max(before_0.z, 9.9999997473787516e-05f)) * _S4 + _S4);
}

fn stationCubic_0( f_0 : f32) -> vec4<f32>
{
    var _S5 : f32 = f_0 * f_0;
    var _S6 : f32 = _S5 * f_0;
    var _S7 : f32 = _S6 * 0.5f;
    var a_0 : f32 = _S5 - _S7 - f_0 * 0.5f;
    var b_0 : f32 = _S6 * 1.5f - _S5 * 2.5f + 1.0f;
    var d_0 : f32 = _S7 - _S5 * 0.5f;
    return vec4<f32>(a_0, b_0, 1.0f - a_0 - b_0 - d_0, d_0);
}

fn stationHistory_0( uv_1 : vec2<f32>,  extent_0 : vec2<f32>) -> vec3<f32>
{
    var pos_0 : vec2<f32> = uv_1 * extent_0;
    var _S8 : vec2<f32> = vec2<f32>(0.5f);
    var center_0 : vec2<f32> = floor(pos_0 - _S8) + _S8;
    var f_1 : vec2<f32> = pos_0 - center_0;
    var x_0 : vec4<f32> = stationCubic_0(f_1.x);
    var y_0 : vec4<f32> = stationCubic_0(f_1.y);
    var _S9 : f32 = x_0.z;
    var _S10 : f32 = x_0.y + _S9;
    var _S11 : f32 = y_0.z;
    var _S12 : f32 = y_0.y + _S11;
    var mid_0 : vec2<f32> = (center_0 + vec2<f32>(_S9, _S11) / vec2<f32>(_S10, _S12)) / extent_0;
    var low_0 : vec2<f32> = (center_0 - vec2<f32>(1.0f)) / extent_0;
    var high_0 : vec2<f32> = (center_0 + vec2<f32>(2.0f)) / extent_0;
    var _S13 : f32 = _S10 * y_0.x;
    var _S14 : f32 = x_0.x * _S12;
    var _S15 : f32 = x_0.w * _S12;
    var _S16 : f32 = _S10 * y_0.w;
    var central_0 : f32 = _S10 * _S12;
    var _S17 : f32 = mid_0.x;
    var _S18 : f32 = mid_0.y;
    return max((historyRead_0(vec2<f32>(_S17, low_0.y)) * vec3<f32>(_S13) + historyRead_0(vec2<f32>(low_0.x, _S18)) * vec3<f32>(_S14) + historyRead_0(mid_0) * vec3<f32>(central_0) + historyRead_0(vec2<f32>(high_0.x, _S18)) * vec3<f32>(_S15) + historyRead_0(vec2<f32>(_S17, high_0.y)) * vec3<f32>(_S16)) / vec3<f32>((_S13 + _S14 + central_0 + _S15 + _S16)), vec3<f32>(0.0f));
}

fn stationExpand_0( c_1 : vec3<f32>) -> vec3<f32>
{
    var _S19 : f32 = c_1.z;
    var middle_1 : f32 = c_1.x - _S19 * 0.5f;
    var _S20 : f32 = c_1.y;
    var blue_0 : f32 = middle_1 - _S20 * 0.5f;
    var _S21 : vec3<f32> = max(vec3<f32>(blue_0 + _S20, _S19 + middle_1, blue_0), vec3<f32>(0.0f));
    return _S21 / vec3<f32>(max(1.0f - dot(_S21, vec3<f32>(0.2125999927520752f, 0.71520000696182251f, 0.072200000286102295f)), 0.0010000000474974513f));
}

fn stationTemporal_0( color_1 : vec3<f32>,  history_0 : vec3<f32>,  mean_0 : vec3<f32>,  squares_0 : vec3<f32>,  motionPixels_0 : vec2<f32>) -> vec3<f32>
{
    var spread_0 : vec3<f32> = sqrt(max(squares_0 - mean_0 * mean_0, vec3<f32>(0.0f))) * vec3<f32>(1.25f);
    return stationExpand_0(mix(clamp(stationCompress_0(history_0), mean_0 - spread_0, mean_0 + spread_0), stationCompress_0(color_1), vec3<f32>(mix(0.079999998211860657f, 0.2199999988079071f, saturate(length(motionPixels_0) * 0.25f)))));
}

fn stationResolve_0( pixel_0 : vec2<f32>,  extent_1 : vec2<f32>,  halfView_0 : vec2<f32>,  shift_0 : vec2<f32>,  reset_0 : bool) -> vec3<f32>
{
    var _S22 : vec2<i32> = vec2<i32>(floor(pixel_0));
    var color_2 : vec3<f32> = currentRead_0(_S22);
    if(reset_0)
    {
        return color_2;
    }
    var _S23 : vec3<f32> = vec3<f32>(vec3<i32>(i32(0)));
    var _S24 : vec2<f32> = vec2<f32>(vec2<i32>(i32(0)));
    var nearest_0 : f32 = 1.0e+09f;
    var aside_0 : vec2<f32> = _S24;
    var y_1 : i32 = i32(-1);
    var mean_1 : vec3<f32> = _S23;
    var squares_1 : vec3<f32> = _S23;
    loop
    {
        if((y_1 <= i32(1)))
        {
        }
        else
        {
            break;
        }
        var nearest_1 : f32 = nearest_0;
        var aside_1 : vec2<f32> = aside_0;
        var x_1 : i32 = i32(-1);
        loop
        {
            if((x_1 <= i32(1)))
            {
            }
            else
            {
                break;
            }
            var neighbor_0 : vec2<i32> = clamp(_S22 + vec2<i32>(x_1, y_1), vec2<i32>(i32(0)), vec2<i32>(extent_1) - vec2<i32>(i32(1)));
            var d_1 : f32 = temporalDepth_0(neighbor_0);
            if((d_1 < nearest_1))
            {
                var _S25 : vec2<f32> = vec2<f32>(f32(x_1), f32(- y_1));
                nearest_1 = d_1;
                aside_1 = _S25;
            }
            var c_2 : vec3<f32> = stationCompress_0(currentRead_0(neighbor_0));
            var _S26 : vec3<f32> = vec3<f32>(9.0f);
            var mean_2 : vec3<f32> = mean_1 + c_2 / _S26;
            var squares_2 : vec3<f32> = squares_1 + c_2 * c_2 / _S26;
            x_1 = x_1 + i32(1);
            mean_1 = mean_2;
            squares_1 = squares_2;
        }
        var _S27 : i32 = y_1 + i32(1);
        nearest_0 = nearest_1;
        aside_0 = aside_1;
        y_1 = _S27;
    }
    var _S28 : vec2<f32> = pixel_0 / extent_1;
    var place_0 : vec2<f32> = _S28;
    place_0[i32(1)] = 1.0f - _S28.y;
    var followed_1 : vec2<f32> = place_0 + aside_0 / extent_1;
    var _S29 : vec2<f32> = vec2<f32>(1.0f);
    var before_1 : vec3<f32> = beforeClip_0(vec3<f32>((followed_1 * vec2<f32>(2.0f) - _S29 - shift_0) * halfView_0, -1.0f) * vec3<f32>(nearest_0));
    var motion_0 : vec2<f32> = stationMotion_0(followed_1, shift_0, before_1);
    var source_0 : vec2<f32> = place_0 - motion_0;
    var _S30 : bool;
    if((any(((source_0 <= vec2<f32>(0.0f))))))
    {
        _S30 = true;
    }
    else
    {
        _S30 = (any(((source_0 >= _S29))));
    }
    if(_S30)
    {
        _S30 = true;
    }
    else
    {
        _S30 = ((before_1.z) <= 0.0099999997764825821f);
    }
    if(_S30)
    {
        return color_2;
    }
    return stationTemporal_0(color_2, stationHistory_0(vec2<f32>(source_0.x, 1.0f - source_0.y), extent_1), mean_1, squares_1, motion_0 * extent_1);
}
