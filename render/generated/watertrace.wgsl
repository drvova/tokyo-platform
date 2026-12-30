fn stationCrossing_0( eye_0 : vec3<f32>,  delta_0 : vec3<f32>,  levels_0 : vec2<f32>) -> vec4<f32>
{
    var bed_0 : vec3<f32> = eye_0 + delta_0;
    var _S1 : f32 = bed_0.y;
    var _S2 : f32 = levels_0.y;
    var hall_0 : bool;
    if((_S1 < _S2))
    {
        hall_0 = ((bed_0.x) > -5.6999998092651367f);
    }
    else
    {
        hall_0 = false;
    }
    if(hall_0)
    {
        hall_0 = ((bed_0.x) < 3.7999999523162842f);
    }
    else
    {
        hall_0 = false;
    }
    if(hall_0)
    {
        hall_0 = ((bed_0.z) > -38.5f);
    }
    else
    {
        hall_0 = false;
    }
    if(hall_0)
    {
        hall_0 = ((bed_0.z) < -16.0f);
    }
    else
    {
        hall_0 = false;
    }
    var _S3 : f32 = levels_0.x;
    var track_0 : bool;
    if((_S1 < _S3))
    {
        track_0 = !hall_0;
    }
    else
    {
        track_0 = false;
    }
    var level_0 : f32;
    if(hall_0)
    {
        level_0 = _S2;
    }
    else
    {
        if(track_0)
        {
            level_0 = _S3;
        }
        else
        {
            level_0 = 0.0080000003799796104f;
        }
    }
    var _S4 : f32 = (level_0 - eye_0.y) / min(delta_0.y, -9.9999997473787516e-05f);
    var _S5 : f32;
    if(track_0)
    {
        _S5 = 1.0f;
    }
    else
    {
        _S5 = 0.0f;
    }
    var _S6 : f32;
    if(hall_0)
    {
        _S6 = 1.0f;
    }
    else
    {
        _S6 = 0.0f;
    }
    return vec4<f32>(level_0, _S4, _S5, _S6);
}

fn stationWet_0( crossing_0 : vec4<f32>,  hit_0 : vec2<f32>,  eyeY_0 : f32,  bottomY_0 : f32,  margin_0 : f32) -> f32
{
    var _S7 : f32 = crossing_0.x;
    var _S8 : bool;
    if((eyeY_0 <= _S7))
    {
        _S8 = true;
    }
    else
    {
        _S8 = (bottomY_0 >= _S7);
    }
    if(_S8)
    {
        return 0.0f;
    }
    if(((crossing_0.w) > 0.0f))
    {
        return 1.0f;
    }
    var p_0 : vec2<f32> = abs(hit_0);
    var _S9 : f32;
    if(((crossing_0.z) > 0.0f))
    {
        var _S10 : f32 = p_0.x;
        if((_S10 < 8.3500003814697266f))
        {
            _S8 = ((p_0.y) < 177.0f);
        }
        else
        {
            _S8 = false;
        }
        if(_S8)
        {
            if((_S10 > 4.25f))
            {
                _S8 = true;
            }
            else
            {
                _S8 = ((p_0.y) > 54.0f);
            }
        }
        else
        {
            _S8 = false;
        }
        if(_S8)
        {
            _S9 = 1.0f;
        }
        else
        {
            _S9 = 0.0f;
        }
        return _S9;
    }
    if((bottomY_0 > -0.014000000432133675f))
    {
        _S8 = ((p_0.x) < 4.25f);
    }
    else
    {
        _S8 = false;
    }
    if(_S8)
    {
        _S8 = ((p_0.y) < 54.0f);
    }
    else
    {
        _S8 = false;
    }
    if(_S8)
    {
        _S9 = smoothstep(-0.017999999225139618f, 0.026000000536441803f, margin_0);
    }
    else
    {
        _S9 = 0.0f;
    }
    return _S9;
}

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
        var p_1 : vec3<f32> = origin_0 + direction_0 * vec3<f32>(t_0);
        var _S12 : vec2<f32> = vec2<f32>(0.5f);
        var _S13 : f32 = p_1.z;
        var _S14 : f32 = - _S13;
        var place_0 : vec2<f32> = p_1.xy * _S12 * projection_0 / vec2<f32>(max(_S14, 0.05000000074505806f)) + _S12;
        var _S15 : bool;
        if((_S13 >= -0.05000000074505806f))
        {
            _S15 = true;
        }
        else
        {
            _S15 = (any(((place_0 < vec2<f32>(0.0f)))));
        }
        var _S16 : bool;
        if(_S15)
        {
            _S16 = true;
        }
        else
        {
            _S16 = (any(((place_0 > vec2<f32>(1.0f)))));
        }
        if(_S16)
        {
            break;
        }
        var behind_0 : f32 = _S14 - screenDistance_0(place_0);
        var _S17 : bool;
        if(inFront_0)
        {
            _S17 = (behind_0 >= 0.0f);
        }
        else
        {
            _S17 = false;
        }
        var behind_1 : f32;
        if(_S17)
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
                var _S18 : f32 = - q_0.z;
                var at_0 : vec2<f32> = q_0.xy * _S12 * projection_0 / vec2<f32>(_S18) + _S12;
                var gap_0 : f32 = _S18 - screenDistance_0(at_0);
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
                var _S19 : vec2<f32> = min(place_1, vec2<f32>(1.0f) - place_1);
                return vec3<f32>(place_1, smoothstep(0.0030000000260770321f, 0.054000001400709152f, min(_S19.x, _S19.y)) * (1.0f - smoothstep(thickness_0 * 0.23999999463558197f, thickness_0, behind_1)));
            }
        }
        else
        {
            behind_1 = behind_0;
        }
        var _S20 : bool = (behind_1 < 0.0f);
        var _S21 : i32 = i_0 + i32(1);
        inFront_0 = _S20;
        last_0 = t_0;
        i_0 = _S21;
    }
    return vec3<f32>(vec3<i32>(i32(0)));
}

fn stationMirrorUV_0( uv_1 : vec2<f32>,  size_0 : vec2<f32>,  used_0 : vec2<f32>) -> vec2<f32>
{
    var halfTexel_0 : vec2<f32> = vec2<f32>(0.5f) / size_0;
    return clamp(uv_1 * used_0, halfTexel_0, used_0 - halfTexel_0);
}

fn stationReflected_0( around_0 : vec3<f32>,  seen_0 : vec3<f32>,  confidence_0 : f32,  hall_1 : bool) -> vec3<f32>
{
    var _S22 : vec3<f32>;
    if(hall_1)
    {
        _S22 = vec3<f32>(0.029999999329447746f, 0.046000000089406967f, 0.043999999761581421f);
    }
    else
    {
        _S22 = around_0;
    }
    return mix(_S22, seen_0, vec3<f32>(confidence_0));
}
