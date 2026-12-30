fn stationNebula_0( start_0 : vec2<f32>) -> f32
{
    var p_0 : vec2<f32> = start_0;
    var i_0 : i32 = i32(0);
    var v_0 : f32 = 0.0f;
    loop
    {
        if((i_0 < i32(6)))
        {
        }
        else
        {
            break;
        }
        var v_1 : f32 = v_0 + cloudSample_0(p_0) * exp2(f32(i_0) * -0.80000001192092896f);
        var _S1 : f32 = p_0.x;
        var _S2 : f32 = p_0.y;
        var _S3 : vec2<f32> = vec2<f32>(1.7300000190734863f * _S1 + 1.2699999809265137f * _S2, -1.2699999809265137f * _S1 + 1.7300000190734863f * _S2) + vec2<f32>(4.6999998092651367f, 3.2000000476837158f);
        var _S4 : i32 = i_0 + i32(1);
        p_0 = _S3;
        i_0 = _S4;
        v_0 = v_1;
    }
    return v_0 * 0.45699998736381531f;
}

fn stationStars_0( at_2 : vec2<f32>) -> vec3<f32>
{
    var s_0 : vec4<f32> = eddy_0(floor(at_2) + vec2<f32>(0.5f));
    var d_0 : vec2<f32> = fract(at_2) - vec2<f32>(0.14000000059604645f) - s_0.xy * vec2<f32>(0.72000002861022949f);
    return mix(vec3<f32>(0.33000001311302185f, 0.6600000262260437f, 1.0f), vec3<f32>(1.0f, 0.74000000953674316f, 0.56999999284744263f), vec3<f32>(s_0.w)) * vec3<f32>((pow(s_0.z, 26.0f) * exp(dot(d_0, d_0) * -116.0f))) * vec3<f32>(2.5999999046325684f);
}

fn stationPlasma_0( r_0 : f32,  phi_0 : f32,  t_0 : f32,  strength_0 : f32) -> vec3<f32>
{
    var orbit_0 : f32 = phi_0 - t_0 * 3.7999999523162842f * pow(max(r_0, 1.3500000238418579f), -1.2899999618530273f);
    var _S5 : f32 = cos(orbit_0);
    var _S6 : f32 = sin(orbit_0);
    var f_0 : vec2<f32> = vec2<f32>((log(max(1.0f, r_0)) + (eddy_0(vec2<f32>(_S5, _S6) * vec2<f32>(r_0) * vec2<f32>(1.4199999570846558f) + vec2<f32>(9.0f)).x - 0.5f) * 0.041999999433755875f) * 69.0f, _S5 * 4.0f + _S6 * 3.0f);
    var gas_0 : f32 = eddy_0(f_0).x * 0.5f + eddy_0(f_0 * vec2<f32>(3.2999999523162842f) + vec2<f32>(0.0f, t_0 * 0.37999999523162842f)).y * 0.30000001192092896f + eddy_0(f_0 * vec2<f32>(8.6999998092651367f)).z * 0.20000000298023224f;
    var e_0 : f32 = smoothstep(1.4199999570846558f, 1.8400000333786011f, r_0) * (exp(max(0.0f, r_0 - 2.1800000667572021f) * -0.43000000715255737f) * (1.0f - smoothstep(7.0f, 11.0f, r_0))) * (0.67000001668930054f + exp(abs(r_0 - 1.8600000143051147f) * -2.5999999046325684f) * 2.4000000953674316f) * strength_0 * (0.27000001072883606f + gas_0 * gas_0 * 3.7000000476837158f);
    return mix(vec3<f32>(1.0f, 0.15800000727176666f, 0.024000000208616257f), vec3<f32>(1.0f, 0.74000000953674316f, 0.40000000596046448f), vec3<f32>(smoothstep(0.25f, 3.9000000953674316f, e_0))) * vec3<f32>(e_0);
}

fn stationNightSky_0( ray_0 : vec3<f32>,  daylight_0 : vec3<f32>,  sun_0 : vec3<f32>,  t_1 : f32,  size_0 : f32,  night_0 : f32) -> vec3<f32>
{
    var center_0 : vec3<f32> = normalize(sun_0 + vec3<f32>(0.041000001132488251f, 0.061000000685453415f, 0.029999999329447746f) * vec3<f32>(size_0));
    var east_0 : vec3<f32> = normalize(cross(center_0, vec3<f32>(0.0f, 1.0f, 0.0f)));
    var up_0 : vec3<f32> = cross(east_0, center_0);
    var side_0 : f32 = dot(ray_0, center_0);
    var _S7 : f32 = dot(east_0, ray_0);
    var _S8 : f32 = dot(up_0, ray_0);
    var dist_0 : f32 = length(vec2<f32>(_S7, _S8));
    var radius_0 : f32 = size_0 * 0.13600000739097595f;
    var bent_0 : vec3<f32> = normalize(ray_0 - (east_0 * vec3<f32>(_S7) + up_0 * vec3<f32>(_S8)) * vec3<f32>((smoothstep(0.0f, 0.80000001192092896f, side_0) * radius_0 * radius_0 / max(9.9999997473787516e-05f, dist_0 * dist_0))));
    var sky_0 : vec2<f32> = vec2<f32>(atan2(bent_0.z, bent_0.x), asin(clamp(bent_0.y, -1.0f, 1.0f)));
    var _S9 : f32 = t_1 * 0.024000000208616257f;
    var haze_0 : f32 = stationNebula_0(sky_0 * vec2<f32>(4.0f, 7.0f) + vec2<f32>(_S9, 0.0f));
    var wisps_0 : f32 = stationNebula_0(sky_0 * vec2<f32>(11.0f, 24.0f) + vec2<f32>((haze_0 * 2.0f)));
    var _S10 : f32 = ray_0.y;
    var cold_0 : vec3<f32> = (mix(vec3<f32>(0.043999999761581421f, 0.1289999932050705f, 0.17599999904632568f), vec3<f32>(0.0010000000474974513f, 0.0040000001899898052f, 0.018999999389052391f), vec3<f32>(smoothstep(-0.14000000059604645f, 0.56000000238418579f, _S10))) * vec3<f32>((0.62000000476837158f + haze_0 * 0.92000001668930054f)) + vec3<f32>(0.017000000923871994f, 0.11599999666213989f, 0.17299999296665192f) * vec3<f32>(smoothstep(0.43000000715255737f, 0.75999999046325684f, haze_0 * 0.56000000238418579f + wisps_0 * 0.43999999761581421f)) + (stationStars_0(sky_0 * vec2<f32>(114.0f)) + stationStars_0(sky_0 * vec2<f32>(232.0f)) * vec3<f32>(0.43999999761581421f)) * vec3<f32>(smoothstep(0.070000000298023224f, 0.37000000476837158f, _S10))) * vec3<f32>((0.34000000357627869f + size_0 * 0.6600000262260437f));
    var _S11 : bool;
    if((side_0 <= 0.0f))
    {
        _S11 = true;
    }
    else
    {
        _S11 = (size_0 <= 0.0030000000260770321f);
    }
    if(_S11)
    {
        return mix(daylight_0, cold_0, vec3<f32>(night_0));
    }
    var p_1 : vec2<f32> = vec2<f32>(0.98500001430511475f * _S7 + 0.17299999296665192f * _S8, -0.17299999296665192f * _S7 + 0.98500001430511475f * _S8) / vec2<f32>(max(radius_0, 9.9999997473787516e-05f));
    var _S12 : f32 = max(0.0010000000474974513f, length(p_1));
    var rim_0 : f32 = abs(_S12 - 1.0f);
    var _S13 : f32 = p_1.x;
    var east_glow_0 : f32 = 0.93000000715255737f - clamp(_S13 * 0.50999999046325684f, -1.0f, 1.0f) * 0.47999998927116394f;
    const fire_0 : vec3<f32> = vec3<f32>(1.0f, 0.29199999570846558f, 0.057999998331069946f);
    var _S14 : vec3<f32> = fire_0 * vec3<f32>((0.34999999403953552f + wisps_0 * 0.94999998807907104f + haze_0 * 0.44999998807907104f));
    var _S15 : f32 = p_1.y;
    var color_0 : vec3<f32> = cold_0 + _S14 * vec3<f32>((exp(rim_0 * -1.9099999666213989f) * 0.34999999403953552f + exp(_S12 * -0.60000002384185791f) * 0.094999998807907104f)) + vec3<f32>(1.0f, 0.44999998807907104f, 0.1379999965429306f) * vec3<f32>(0.12800000607967377f) * vec3<f32>(exp(abs(_S15) * -4.5999999046325684f)) * vec3<f32>(exp(abs(_S13) * -0.20999999344348907f));
    var above_0 : bool = (_S15 > 0.0f);
    var _S16 : vec2<f32> = p_1 * vec2<f32>((1.0f - 1.0f / (_S12 * _S12)));
    var _S17 : f32;
    if(above_0)
    {
        _S17 = 5.3000001907348633f;
    }
    else
    {
        _S17 = 13.0f;
    }
    var far_0 : vec2<f32> = _S16 * vec2<f32>(1.0f, _S17);
    if(above_0)
    {
        _S17 = 1.2100000381469727f;
    }
    else
    {
        _S17 = 0.41999998688697815f;
    }
    var color_1 : vec3<f32> = (color_0 + stationPlasma_0(length(far_0), atan2(abs(far_0.y), far_0.x), t_1, east_glow_0 * _S17) * vec3<f32>(smoothstep(1.0f, 1.0399999618530273f, _S12))) * vec3<f32>(smoothstep(0.98600000143051147f, 1.0089999437332153f, _S12)) + vec3<f32>(1.0f, 0.56000000238418579f, 0.22699999809265137f) * vec3<f32>((0.51999998092651367f + eddy_0((p_1 * vec2<f32>(0.054000001400709152f) + vec2<f32>(_S9, t_1 * 0.0060000000521540642f)) * vec2<f32>(256.0f)).x)) * vec3<f32>(east_glow_0) * vec3<f32>((exp(rim_0 * -166.0f) * 8.3999996185302734f + exp(rim_0 * -24.0f) * 0.87000000476837158f));
    var _S18 : f32 = (_S15 + 0.014999999664723873f) * 8.6999998092651367f;
    var dust_0 : vec3<f32> = stationPlasma_0(length(vec2<f32>(_S13, _S18)), atan2(_S18, _S13), t_1, east_glow_0 * 1.9700000286102295f);
    var pulse_0 : f32 = t_1 - 2.0499999523162842f;
    return mix(daylight_0, mix(cold_0, mix(color_1, color_1 * vec3<f32>(exp(dust_0.x * -0.81999999284744263f)) + dust_0, vec3<f32>((1.0f - smoothstep(-0.035999998450279236f, 0.02199999988079071f, _S15)))) + _S14 * vec3<f32>(0.076999999582767487f) * vec3<f32>(exp(abs(_S15 + 0.18000000715255737f) * -2.0f)) * vec3<f32>(smoothstep(0.80000001192092896f, 1.5f, _S12)) + fire_0 * vec3<f32>(exp(abs(dist_0 - pulse_0 * 0.85000002384185791f) * -54.0f)) * vec3<f32>(exp(max(0.0f, pulse_0) * -2.0f)) * vec3<f32>(2.2999999523162842f), vec3<f32>(smoothstep(0.0f, 0.5899999737739563f, side_0))), vec3<f32>(night_0));
}
