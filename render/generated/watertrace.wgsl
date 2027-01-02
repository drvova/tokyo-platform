fn stationCrossing_0( eye_1 : vec3<f32>,  delta_0 : vec3<f32>,  levels_1 : vec2<f32>) -> vec4<f32>
{
    var bed_0 : vec3<f32> = eye_1 + delta_0;
    var _S2 : f32 = bed_0.y;
    var _S3 : f32 = levels_1.y;
    var hall_0 : bool;
    if((_S2 < _S3))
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
    var _S4 : f32 = levels_1.x;
    var track_0 : bool;
    if((_S2 < _S4))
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
        level_0 = _S3;
    }
    else
    {
        if(track_0)
        {
            level_0 = _S4;
        }
        else
        {
            level_0 = 0.0080000003799796104f;
        }
    }
    var _S5 : f32 = (level_0 - eye_1.y) / min(delta_0.y, -9.9999997473787516e-05f);
    var _S6 : f32;
    if(track_0)
    {
        _S6 = 1.0f;
    }
    else
    {
        _S6 = 0.0f;
    }
    var _S7 : f32;
    if(hall_0)
    {
        _S7 = 1.0f;
    }
    else
    {
        _S7 = 0.0f;
    }
    return vec4<f32>(level_0, _S5, _S6, _S7);
}

fn stationWet_0( crossing_0 : vec4<f32>,  hit_0 : vec2<f32>,  eyeY_0 : f32,  bottomY_0 : f32,  margin_0 : f32) -> f32
{
    var _S8 : f32 = crossing_0.x;
    var _S9 : bool;
    if((eyeY_0 <= _S8))
    {
        _S9 = true;
    }
    else
    {
        _S9 = (bottomY_0 >= _S8);
    }
    if(_S9)
    {
        return 0.0f;
    }
    if(((crossing_0.w) > 0.0f))
    {
        return 1.0f;
    }
    var p_0 : vec2<f32> = abs(hit_0);
    var _S10 : f32;
    if(((crossing_0.z) > 0.0f))
    {
        var _S11 : f32 = p_0.x;
        if((_S11 < 8.3500003814697266f))
        {
            _S9 = ((p_0.y) < 177.0f);
        }
        else
        {
            _S9 = false;
        }
        if(_S9)
        {
            if((_S11 > 4.25f))
            {
                _S9 = true;
            }
            else
            {
                _S9 = ((p_0.y) > 54.0f);
            }
        }
        else
        {
            _S9 = false;
        }
        if(_S9)
        {
            _S10 = 1.0f;
        }
        else
        {
            _S10 = 0.0f;
        }
        return _S10;
    }
    if((bottomY_0 > -0.014000000432133675f))
    {
        _S9 = ((p_0.x) < 4.25f);
    }
    else
    {
        _S9 = false;
    }
    if(_S9)
    {
        _S9 = ((p_0.y) < 54.0f);
    }
    else
    {
        _S9 = false;
    }
    if(_S9)
    {
        _S10 = smoothstep(-0.017999999225139618f, 0.026000000536441803f, margin_0);
    }
    else
    {
        _S10 = 0.0f;
    }
    return _S10;
}

fn stationWaveUV_0( at_1 : vec2<f32>,  time_1 : f32) -> vec4<f32>
{
    var drift_0 : vec2<f32> = vec2<f32>(0.028000000864267349f, -0.052000001072883606f) * vec2<f32>(time_1);
    return vec4<f32>(at_1 * vec2<f32>(0.33000001311302185f, 0.50999999046325684f) + drift_0, at_1.yx * vec2<f32>(0.61000001430511475f, 0.37999999523162842f) - drift_0 * vec2<f32>(0.76999998092651367f));
}

fn stationFineWaveUV_0( at_3 : vec2<f32>,  time_2 : f32) -> vec2<f32>
{
    return at_3 * vec2<f32>(1.6399999856948853f, 2.0999999046325684f) + vec2<f32>(0.028000000864267349f, -0.052000001072883606f) * vec2<f32>(time_2) * vec2<f32>(1.6200000047683716f);
}

fn stationDropSeed_0( cell_0 : vec2<f32>) -> f32
{
    return fract(52.982917785644531f * fract(dot(cell_0, vec2<f32>(0.067110560834407806f, 0.0058371499180793762f))));
}

fn stationRing_0( v_0 : vec2<f32>,  age_0 : f32,  speed_0 : f32) -> vec2<f32>
{
    var r_0 : f32 = length(v_0);
    var u_0 : f32 = r_0 - age_0 * speed_0;
    return v_0 * vec2<f32>((cos(u_0 * 59.0f) * (exp(abs(u_0) * -11.0f) + exp(abs(u_0 + 0.18999999761581421f) * -6.0f) * 0.43999999761581421f) * smoothstep(0.0f, 0.090000003576278687f, age_0) * (1.0f - smoothstep(0.17000000178813934f, 1.6799999475479126f, age_0)))) / vec2<f32>(max(r_0, 0.014000000432133675f));
}

fn stationSlope_0( a_0 : vec2<f32>,  b_0 : vec2<f32>,  c_0 : vec2<f32>,  flooded_0 : bool,  at_4 : vec2<f32>,  time_3 : f32) -> vec2<f32>
{
    var _S12 : vec2<f32> = a_0 * vec2<f32>(0.046999998390674591f) + b_0 * vec2<f32>(0.030999999493360519f) + c_0 * vec2<f32>(0.014999999664723873f);
    var _S13 : f32;
    if(flooded_0)
    {
        _S13 = 1.0f;
    }
    else
    {
        _S13 = 0.33000001311302185f;
    }
    var _S14 : vec2<f32> = vec2<f32>(0.47999998927116394f);
    var cell_1 : vec2<f32> = floor(at_4 * _S14);
    var seed_0 : f32 = stationDropSeed_0(cell_1);
    var t_0 : f32 = time_3 + seed_0 * 24.0f;
    return _S12 * vec2<f32>(_S13) + stationRing_0(at_4 - (cell_1 + vec2<f32>(0.30000001192092896f) + vec2<f32>(seed_0, stationDropSeed_0(cell_1 + vec2<f32>(16.0f))) * vec2<f32>(0.40000000596046448f)) / _S14, t_0 - 4.8000001907348633f * floor(t_0 / 4.8000001907348633f), 0.4699999988079071f) * vec2<f32>(0.023000000044703484f);
}

fn stationFootRipple_0( at_5 : vec2<f32>,  time_4 : f32,  stepAt_0 : vec3<f32>) -> vec2<f32>
{
    var age_1 : f32 = time_4 - stepAt_0.z;
    var _S15 : bool;
    if((age_1 < 0.0f))
    {
        _S15 = true;
    }
    else
    {
        _S15 = (age_1 >= 1.6799999475479126f);
    }
    if(_S15)
    {
        return vec2<f32>(vec2<i32>(i32(0)));
    }
    return stationRing_0(at_5 - stepAt_0.xy, age_1, 0.89999997615814209f) * vec2<f32>(0.12999999523162842f);
}

fn stationWaterNormal_0( slope_0 : vec2<f32>,  range_0 : f32) -> vec3<f32>
{
    var _S16 : vec2<f32> = slope_0 * vec2<f32>((1.0f - smoothstep(6.0f, 25.0f, range_0) * 0.82999998331069946f));
    return normalize(vec3<f32>(_S16.x, 1.0f, _S16.y));
}

fn stationWaves_0( at_6 : vec2<f32>,  seconds_0 : f32,  track_1 : bool,  range_1 : f32) -> vec3<f32>
{
    var coords_0 : vec4<f32> = stationWaveUV_0(at_6, seconds_0);
    var _S17 : vec2<f32> = vec2<f32>(0.5f);
    var _S18 : vec2<f32> = stationSlope_0(waveRead_0(coords_0.xy).xy - _S17, waveRead_0(coords_0.zw).yx - _S17, waveRead_0(stationFineWaveUV_0(at_6, seconds_0)).xy - _S17, track_1, at_6, seconds_0);
    var slope_1 : vec2<f32>;
    if(!track_1)
    {
        var i_1 : i32 = i32(0);
        slope_1 = _S18;
        loop
        {
            if((i_1 < i32(6)))
            {
            }
            else
            {
                break;
            }
            var slope_2 : vec2<f32> = slope_1 + stationFootRipple_0(at_6, seconds_0, footRead_0(i_1));
            i_1 = i_1 + i32(1);
            slope_1 = slope_2;
        }
    }
    else
    {
        slope_1 = _S18;
    }
    return stationWaterNormal_0(slope_1, range_1);
}

fn stationView_0( v_1 : vec3<f32>,  r_1 : vec3<f32>,  u_1 : vec3<f32>,  b_1 : vec3<f32>) -> vec3<f32>
{
    return vec3<f32>(dot(v_1, r_1), dot(v_1, u_1), dot(v_1, b_1));
}

fn stationProject_0( v_2 : vec3<f32>,  projection_0 : vec2<f32>) -> vec2<f32>
{
    var _S19 : vec2<f32> = vec2<f32>(0.5f);
    return v_2.xy * _S19 * projection_0 / vec2<f32>(max(- v_2.z, 0.0010000000474974513f)) + _S19;
}

fn stationMirrorUV_0( uv_3 : vec2<f32>,  size_0 : vec2<f32>,  used_0 : vec2<f32>) -> vec2<f32>
{
    var halfTexel_0 : vec2<f32> = vec2<f32>(0.5f) / size_0;
    return clamp(uv_3 * used_0, halfTexel_0, used_0 - halfTexel_0);
}

fn stationTrace_0( origin_0 : vec3<f32>,  direction_0 : vec3<f32>,  projection_1 : vec2<f32>,  shift_0 : vec2<f32>) -> vec3<f32>
{
    var inFront_0 : bool = true;
    var last_0 : f32 = 0.0f;
    var i_2 : i32 = i32(1);
    loop
    {
        if((i_2 <= i32(40)))
        {
        }
        else
        {
            break;
        }
        var j_0 : f32 = f32(i_2);
        var t_1 : f32 = 0.017999999225139618f + j_0 * (0.041999999433755875f + j_0 * (0.010999999940395355f + j_0 * 0.00062000000616535544f));
        var p_1 : vec3<f32> = origin_0 + direction_0 * vec3<f32>(t_1);
        var _S22 : vec2<f32> = vec2<f32>(0.5f);
        var _S23 : f32 = p_1.z;
        var _S24 : f32 = - _S23;
        var _S25 : vec2<f32> = shift_0 * _S22;
        var place_0 : vec2<f32> = p_1.xy * _S22 * projection_1 / vec2<f32>(max(_S24, 0.05000000074505806f)) + _S22 - _S25;
        var _S26 : bool;
        if((_S23 >= -0.05000000074505806f))
        {
            _S26 = true;
        }
        else
        {
            _S26 = (any(((place_0 < vec2<f32>(0.0f)))));
        }
        var _S27 : bool;
        if(_S26)
        {
            _S27 = true;
        }
        else
        {
            _S27 = (any(((place_0 > vec2<f32>(1.0f)))));
        }
        if(_S27)
        {
            break;
        }
        var behind_0 : f32 = _S24 - screenDistance_0(place_0);
        var _S28 : bool;
        if(inFront_0)
        {
            _S28 = (behind_0 >= 0.0f);
        }
        else
        {
            _S28 = false;
        }
        var behind_1 : f32;
        if(_S28)
        {
            var low_0 : f32 = last_0;
            var high_0 : f32 = t_1;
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
                var _S29 : f32 = - q_0.z;
                var at_7 : vec2<f32> = q_0.xy * _S22 * projection_1 / vec2<f32>(_S29) + _S22 - _S25;
                var gap_0 : f32 = _S29 - screenDistance_0(at_7);
                if((gap_0 >= 0.0f))
                {
                    high_0 = middle_0;
                    behind_1 = gap_0;
                    place_1 = at_7;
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
                var _S30 : vec2<f32> = min(place_1, vec2<f32>(1.0f) - place_1);
                return vec3<f32>(place_1, smoothstep(0.0030000000260770321f, 0.054000001400709152f, min(_S30.x, _S30.y)) * (1.0f - smoothstep(thickness_0 * 0.23999999463558197f, thickness_0, behind_1)));
            }
        }
        else
        {
            behind_1 = behind_0;
        }
        var _S31 : bool = (behind_1 < 0.0f);
        var _S32 : i32 = i_2 + i32(1);
        inFront_0 = _S31;
        last_0 = t_1;
        i_2 = _S32;
    }
    return vec3<f32>(vec3<i32>(i32(0)));
}

fn stationReflected_0( around_0 : vec3<f32>,  seen_0 : vec3<f32>,  confidence_0 : f32,  hall_1 : bool) -> vec3<f32>
{
    var _S33 : vec3<f32>;
    if(hall_1)
    {
        _S33 = vec3<f32>(0.029999999329447746f, 0.046000000089406967f, 0.043999999761581421f);
    }
    else
    {
        _S33 = around_0;
    }
    return mix(_S33, seen_0, vec3<f32>(confidence_0));
}

fn stationBend_0( ray_0 : vec3<f32>,  normal_0 : vec3<f32>,  hall_2 : bool) -> vec3<f32>
{
    var bent_0 : vec3<f32> = refract(ray_0, normal_0, 0.75099998712539673f);
    var _S34 : f32;
    if(hall_2)
    {
        _S34 = 0.15999999642372131f;
    }
    else
    {
        _S34 = 0.68999999761581421f;
    }
    return bent_0 * vec3<f32>((_S34 / max(- bent_0.y, 0.30000001192092896f)));
}

fn stationThrough_0( place_2 : vec2<f32>,  aim_0 : vec2<f32>,  slope_3 : vec2<f32>) -> vec2<f32>
{
    return mix(place_2, aim_0, vec2<f32>(0.23999999463558197f)) + slope_3 * vec2<f32>(0.11599999666213989f);
}

fn stationCausticUV_0( at_8 : vec2<f32>,  time_5 : f32) -> vec4<f32>
{
    var drift_1 : vec2<f32> = vec2<f32>(0.018999999389052391f, -0.030999999493360519f) * vec2<f32>(time_5);
    var _S35 : vec2<f32> = vec2<f32>(0.44600000977516174f);
    return vec4<f32>(at_8 * _S35 + drift_1, at_8.yx * _S35 * vec2<f32>(1.3799999952316284f) - drift_1 * vec2<f32>(0.81000000238418579f));
}

fn stationCaustic_0( a_1 : f32,  b_2 : f32) -> f32
{
    return a_1 * b_2 * 1.7999999523162842f + (a_1 + b_2) * 0.54000002145767212f;
}

fn stationBed_0( base_0 : vec3<f32>,  depth_0 : f32,  bent_1 : vec3<f32>,  gathered_0 : f32,  sun_1 : f32,  tint_0 : f32) -> vec3<f32>
{
    var shimmer_0 : f32 = gathered_0 * smoothstep(0.0f, 0.34000000357627869f, depth_0);
    var clear_0 : vec3<f32> = exp(- vec3<f32>(0.6600000262260437f, 0.2800000011920929f, 0.18999999761581421f) * vec3<f32>(depth_0) / vec3<f32>(max(- normalize(bent_1).y, 0.30000001192092896f)));
    return base_0 * vec3<f32>((0.93000000715255737f + shimmer_0)) * clear_0 + mix(vec3<f32>(0.008999999612569809f, 0.15299999713897705f, 0.20499999821186066f), vec3<f32>(0.016000000759959221f, 0.4699999988079071f, 0.54000002145767212f), vec3<f32>(sun_1)) * mix(vec3<f32>(0.86000001430511475f, 1.1699999570846558f, 0.82999998331069946f), vec3<f32>(0.81000000238418579f, 0.81999999284744263f, 1.1699999570846558f), vec3<f32>(tint_0)) * (vec3<f32>(1.0f) - clear_0) * vec3<f32>((0.74000000953674316f + shimmer_0 * 0.49000000953674316f));
}

fn stationWater_0( base_1 : vec3<f32>,  reflection_0 : vec3<f32>,  ray_1 : vec3<f32>,  n_0 : vec3<f32>,  sun_2 : vec3<f32>,  visibility_0 : f32,  wet_0 : f32,  deep_1 : bool,  range_2 : f32,  fog_1 : vec3<f32>) -> vec3<f32>
{
    var fresnel_0 : f32 = 0.024000000208616257f + pow(1.0f - saturate(dot(n_0, - ray_1)), 4.6999998092651367f) * 0.9570000171661377f;
    var color_0 : vec3<f32>;
    if(deep_1)
    {
        color_0 = mix(base_1, reflection_0 * vec3<f32>(0.87999999523162842f, 0.99000000953674316f, 1.0399999618530273f), vec3<f32>(min(0.93999999761581421f, 0.046999998390674591f + fresnel_0 * 0.86000001430511475f)));
    }
    else
    {
        color_0 = mix(base_1, mix(base_1 * vec3<f32>(0.52999997138977051f, 0.5899999737739563f, 0.61000001430511475f), reflection_0, vec3<f32>(min(0.95999997854232788f, 0.25f + fresnel_0 * 0.94999998807907104f))), vec3<f32>(wet_0));
    }
    var _S36 : f32 = max(dot(reflect(ray_1, n_0), sun_2), 0.0f);
    return mix(color_0 + vec3<f32>(1.0f, 0.99000000953674316f, 0.9100000262260437f) * vec3<f32>(visibility_0) * vec3<f32>(wet_0) * vec3<f32>((pow(_S36, 1860.0f) * 17.0f + pow(_S36, 140.0f) * 0.67000001668930054f)), fog_1, vec3<f32>((1.0f - exp(range_2 * range_2 * -4.5000000682193786e-05f))));
}

fn stationFlood_0( pixel_0 : vec2<f32>,  extent_0 : vec2<f32>,  halfView_0 : vec2<f32>,  shift_1 : vec2<f32>,  r_2 : vec3<f32>,  u_2 : vec3<f32>,  b_3 : vec3<f32>,  viewer_0 : vec3<f32>,  heights_0 : vec2<f32>,  seconds_1 : f32,  key_0 : vec3<f32>,  haze_0 : vec3<f32>,  flatMirror_0 : bool,  size_1 : vec2<f32>,  share_0 : vec2<f32>) -> vec4<f32>
{
    var _S37 : vec2<f32> = pixel_0 / extent_0;
    var uv_5 : vec2<f32> = _S37;
    uv_5[i32(1)] = 1.0f - _S37.y;
    var _S38 : vec2<f32> = vec2<f32>(1.0f);
    var projection_2 : vec2<f32> = _S38 / halfView_0;
    var away_1 : f32 = screenDistance_0(uv_5);
    var _S39 : vec2<f32> = vec2<f32>(2.0f);
    var p_3 : vec3<f32> = vec3<f32>((uv_5 * _S39 - _S38 + shift_1) / projection_2, -1.0f) * vec3<f32>(away_1);
    var delta_1 : vec3<f32> = vec3<f32>(p_3.x) * r_2 + vec3<f32>(p_3.y) * u_2 + vec3<f32>(p_3.z) * b_3;
    var bed_1 : vec3<f32> = viewer_0 + delta_1;
    var crossing_1 : vec4<f32> = stationCrossing_0(viewer_0, delta_1, heights_0);
    var level_2 : f32 = crossing_1.x;
    var track_2 : bool = ((crossing_1.z) > 0.0f);
    var hall_3 : bool = ((crossing_1.w) > 0.0f);
    var deep_2 : bool;
    if(track_2)
    {
        deep_2 = true;
    }
    else
    {
        deep_2 = hall_3;
    }
    var _S40 : f32 = crossing_1.y;
    var _S41 : vec3<f32> = vec3<f32>(_S40);
    var hit_1 : vec3<f32> = viewer_0 + delta_1 * _S41;
    var margin_1 : f32;
    if(deep_2)
    {
        margin_1 = 0.0f;
    }
    else
    {
        margin_1 = (bankRead_0(hit_1.xz / vec2<f32>(8.5f, 108.0f) + vec2<f32>(0.5f)) - 0.5f) * 1.2439999580383301f;
    }
    var _S42 : vec2<f32> = hit_1.xz;
    var _S43 : f32 = viewer_0.y;
    var wet_1 : f32 = stationWet_0(crossing_1, _S42, _S43, bed_1.y, margin_1);
    if((wet_1 <= 0.0f))
    {
        return vec4<f32>(bedRead_0(uv_5, away_1), max(1.0f, away_1));
    }
    var ray_2 : vec3<f32> = normalize(delta_1);
    var range_3 : f32 = distance(viewer_0, hit_1);
    var n_1 : vec3<f32> = stationWaves_0(_S42, seconds_1, track_2, range_3);
    var reflected_0 : vec3<f32> = reflect(ray_2, n_1);
    var _S44 : bool;
    if(flatMirror_0)
    {
        if(!hall_3)
        {
            _S44 = true;
        }
        else
        {
            _S44 = (_S43 < 0.0f);
        }
    }
    else
    {
        _S44 = false;
    }
    var reflection_1 : vec3<f32>;
    var at_10 : vec2<f32>;
    if(_S44)
    {
        var _S45 : vec2<f32> = stationProject_0(stationView_0(reflected_0 * vec3<f32>(1.0f, -1.0f, 1.0f), r_2, u_2, b_3), projection_2);
        if(deep_2)
        {
            at_10 = vec2<f32>(vec2<i32>(i32(1)));
        }
        else
        {
            at_10 = share_0;
        }
        reflection_1 = mirrorRead_0(stationMirrorUV_0(_S45, size_1, at_10), deep_2);
    }
    else
    {
        var _S46 : vec3<f32> = vec3<f32>(vec3<i32>(i32(0)));
        if(((reflected_0.y) > 0.0f))
        {
            reflection_1 = stationTrace_0(p_3 * _S41, stationView_0(reflected_0, r_2, u_2, b_3), projection_2, shift_1);
        }
        else
        {
            reflection_1 = _S46;
        }
        reflection_1 = stationReflected_0(skyRead_0(reflected_0, 0.94999998807907104f), dryRead_0(reflection_1.xy), reflection_1.z, hall_3);
    }
    var lit_0 : f32 = waterLight_0(hit_1 + vec3<f32>(0.0f, 0.018999999389052391f, 0.0f));
    var below_0 : vec3<f32>;
    if(deep_2)
    {
        var bent_2 : vec3<f32> = stationBend_0(ray_2, n_1, hall_3);
        var there_0 : vec2<f32> = stationThrough_0(uv_5, stationProject_0(stationView_0(hit_1 + bent_2 - viewer_0, r_2, u_2, b_3), projection_2) - shift_1 * vec2<f32>(0.5f), n_1.xz / vec2<f32>(n_1.y));
        var _S47 : vec2<f32> = uv_5;
        if((all(((there_0 > vec2<f32>(0.0010000000474974513f))))))
        {
            _S44 = (all(((there_0 < vec2<f32>(0.99900001287460327f)))));
        }
        else
        {
            _S44 = false;
        }
        var bedDepth_0 : f32;
        if(_S44)
        {
            var d_0 : f32 = screenDistance_0(there_0);
            var xy_0 : vec2<f32> = (there_0 * _S39 - _S38 + shift_1) / projection_2;
            var candidate_0 : vec3<f32> = viewer_0 + (vec3<f32>(xy_0.x) * r_2 + vec3<f32>(xy_0.y) * u_2 - b_3) * vec3<f32>(d_0);
            if(((candidate_0.y) < level_2))
            {
                _S44 = ((abs(candidate_0.x)) <= 8.3599996566772461f);
            }
            else
            {
                _S44 = false;
            }
            if(_S44)
            {
                below_0 = candidate_0;
                at_10 = there_0;
                bedDepth_0 = d_0;
            }
            else
            {
                below_0 = bed_1;
                at_10 = _S47;
                bedDepth_0 = away_1;
            }
        }
        else
        {
            below_0 = bed_1;
            at_10 = _S47;
            bedDepth_0 = away_1;
        }
        var depth_1 : f32 = clamp(level_2 - below_0.y, 0.0f, 2.0f);
        var coords_1 : vec4<f32> = stationCausticUV_0(below_0.xz + key_0.xz * vec2<f32>(depth_1) * vec2<f32>(0.72000002861022949f), seconds_1);
        below_0 = stationBed_0(bedRead_0(at_10, bedDepth_0), depth_1, bent_2, min(2.5999999046325684f, stationCaustic_0(waveRead_0(coords_1.xy).z, waveRead_0(coords_1.zw).z) * 1.4299999475479126f) * waterLight_0(below_0 + vec3<f32>(0.0f, 0.045000001788139343f, 0.0f)), lit_0, stainRead_0(_S42 * vec2<f32>(0.12300000339746475f)));
    }
    else
    {
        below_0 = bedRead_0(uv_5, away_1);
    }
    return vec4<f32>(stationWater_0(below_0, reflection_1, ray_2, n_1, key_0, lit_0, wet_1, deep_2, range_3, haze_0), max(1.0f, away_1 * _S40));
}
