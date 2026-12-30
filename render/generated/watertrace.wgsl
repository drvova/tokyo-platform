fn stationTrace_0( origin_0 : vec3<f32>,  direction_0 : vec3<f32>,  projection_0 : vec2<f32>) -> vec3<f32>
{
    var inFront_0 : bool = true;
    var last_0 : f32 = 0.0f;
    var i_0 : i32 = i32(1);
    loop
    {
        if((i_0 <= i32(40)))
        {
        }
        else
        {
            break;
        }
        var j_0 : f32 = f32(i_0);
        var t_0 : f32 = 0.017999999225139618f + j_0 * (0.041999999433755875f + j_0 * (0.010999999940395355f + j_0 * 0.00062000000616535544f));
        var p_0 : vec3<f32> = origin_0 + direction_0 * vec3<f32>(t_0);
        var _S2 : vec2<f32> = vec2<f32>(0.5f);
        var _S3 : f32 = p_0.z;
        var _S4 : f32 = - _S3;
        var place_0 : vec2<f32> = p_0.xy * _S2 * projection_0 / vec2<f32>(max(_S4, 0.05000000074505806f)) + _S2;
        var _S5 : bool;
        if((_S3 >= -0.05000000074505806f))
        {
            _S5 = true;
        }
        else
        {
            _S5 = (any(((place_0 < vec2<f32>(0.0f)))));
        }
        var _S6 : bool;
        if(_S5)
        {
            _S6 = true;
        }
        else
        {
            _S6 = (any(((place_0 > vec2<f32>(1.0f)))));
        }
        if(_S6)
        {
            break;
        }
        var behind_0 : f32 = _S4 - screenDistance_0(place_0);
        var _S7 : bool;
        if(inFront_0)
        {
            _S7 = (behind_0 >= 0.0f);
        }
        else
        {
            _S7 = false;
        }
        var behind_1 : f32;
        if(_S7)
        {
            var low_0 : f32 = last_0;
            var high_0 : f32 = t_0;
            behind_1 = behind_0;
            var place_1 : vec2<f32> = place_0;
            var k_0 : i32 = i32(0);
            loop
            {
                if((k_0 < i32(5)))
                {
                }
                else
                {
                    break;
                }
                var middle_0 : f32 = (low_0 + high_0) * 0.5f;
                var q_0 : vec3<f32> = origin_0 + direction_0 * vec3<f32>(middle_0);
                var _S8 : f32 = - q_0.z;
                var at_0 : vec2<f32> = q_0.xy * _S2 * projection_0 / vec2<f32>(_S8) + _S2;
                var gap_0 : f32 = _S8 - screenDistance_0(at_0);
                if((gap_0 >= 0.0f))
                {
                    high_0 = middle_0;
                    behind_1 = gap_0;
                    place_1 = at_0;
                }
                else
                {
                    low_0 = middle_0;
                }
                k_0 = k_0 + i32(1);
            }
            var thickness_0 : f32 = 0.039999999105930328f - (origin_0.z + direction_0.z * high_0) * 0.012000000104308128f;
            if((behind_1 < thickness_0))
            {
                var _S9 : vec2<f32> = min(place_1, vec2<f32>(1.0f) - place_1);
                return vec3<f32>(place_1, smoothstep(0.0030000000260770321f, 0.054000001400709152f, min(_S9.x, _S9.y)) * (1.0f - smoothstep(thickness_0 * 0.23999999463558197f, thickness_0, behind_1)));
            }
        }
        else
        {
            behind_1 = behind_0;
        }
        var _S10 : bool = (behind_1 < 0.0f);
        var _S11 : i32 = i_0 + i32(1);
        inFront_0 = _S10;
        last_0 = t_0;
        i_0 = _S11;
    }
    return vec3<f32>(vec3<i32>(i32(0)));
}
