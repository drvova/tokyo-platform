float watertraceSaturate_0(float x_0)
{

    return clamp(x_0, 0.0, 1.0);
}

vec4 stationCrossing_0(vec3 eye_1, vec3 delta_0, vec2 levels_1)
{

    vec3 bed_0 = eye_1 + delta_0;
    float _S2 = bed_0.y;

    float _S3 = levels_1.y;

    bool hall_0;

    if(_S2 < _S3)
    {

        hall_0 = (bed_0.x) > -5.6999998092651367;

    }
    else
    {

        hall_0 = false;

    }

    if(hall_0)
    {

        hall_0 = (bed_0.x) < 3.7999999523162842;

    }
    else
    {

        hall_0 = false;

    }

    if(hall_0)
    {

        hall_0 = (bed_0.z) > -38.5;

    }
    else
    {

        hall_0 = false;

    }

    if(hall_0)
    {

        hall_0 = (bed_0.z) < -16.0;

    }
    else
    {

        hall_0 = false;

    }
    float _S4 = levels_1.x;

    bool track_0;

    if(_S2 < _S4)
    {

        track_0 = !hall_0;

    }
    else
    {

        track_0 = false;

    }

    float level_0;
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

            level_0 = 0.0080000003799796104;

        }

    }
    float _S5 = (level_0 - eye_1.y) / min(delta_0.y, -9.9999997473787516e-05);

    float _S6;

    if(track_0)
    {

        _S6 = 1.0;

    }
    else
    {

        _S6 = 0.0;

    }

    float _S7;

    if(hall_0)
    {

        _S7 = 1.0;

    }
    else
    {

        _S7 = 0.0;

    }

    return vec4(level_0, _S5, _S6, _S7);
}

float stationWet_0(vec4 crossing_0, vec2 hit_0, float eyeY_0, float bottomY_0, float margin_0)
{

    float _S8 = crossing_0.x;

    bool _S9;

    if(eyeY_0 <= _S8)
    {

        _S9 = true;

    }
    else
    {

        _S9 = bottomY_0 >= _S8;

    }

    if(_S9)
    {

        return 0.0;
    }

    if((crossing_0.w) > 0.0)
    {

        return 1.0;
    }

    vec2 p_0 = abs(hit_0);

    float _S10;
    if((crossing_0.z) > 0.0)
    {

        float _S11 = p_0.x;

        if(_S11 < 8.3500003814697266)
        {

            _S9 = (p_0.y) < 177.0;

        }
        else
        {

            _S9 = false;

        }

        if(_S9)
        {

            if(_S11 > 4.25)
            {

                _S9 = true;

            }
            else
            {

                _S9 = (p_0.y) > 54.0;

            }

        }
        else
        {

            _S9 = false;

        }

        if(_S9)
        {

            _S10 = 1.0;

        }
        else
        {

            _S10 = 0.0;

        }

        return _S10;
    }

    if(bottomY_0 > -0.014000000432133675)
    {

        _S9 = (p_0.x) < 4.25;

    }
    else
    {

        _S9 = false;

    }

    if(_S9)
    {

        _S9 = (p_0.y) < 54.0;

    }
    else
    {

        _S9 = false;

    }

    if(_S9)
    {

        _S10 = smoothstep(-0.017999999225139618, 0.026000000536441803, margin_0);

    }
    else
    {

        _S10 = 0.0;

    }

    return _S10;
}

vec4 stationWaveUV_0(vec2 at_1, float time_1)
{

    vec2 drift_0 = vec2(0.028000000864267349, -0.052000001072883606) * time_1;
    return vec4(at_1 * vec2(0.33000001311302185, 0.50999999046325684) + drift_0, at_1.yx * vec2(0.61000001430511475, 0.37999999523162842) - drift_0 * 0.76999998092651367);
}

vec2 stationFineWaveUV_0(vec2 at_3, float time_2)
{

    return at_3 * vec2(1.6399999856948853, 2.0999999046325684) + vec2(0.028000000864267349, -0.052000001072883606) * time_2 * 1.6200000047683716;
}

float stationDropSeed_0(vec2 cell_0)
{

    return fract(52.982917785644531 * fract(dot(cell_0, vec2(0.067110560834407806, 0.0058371499180793762))));
}

vec2 stationRing_0(vec2 v_0, float age_0, float speed_0)
{

    float r_0 = length(v_0);
    float u_0 = r_0 - age_0 * speed_0;


    return v_0 * (cos(u_0 * 59.0) * (exp(abs(u_0) * -11.0) + exp(abs(u_0 + 0.18999999761581421) * -6.0) * 0.43999999761581421) * smoothstep(0.0, 0.090000003576278687, age_0) * (1.0 - smoothstep(0.17000000178813934, 1.6799999475479126, age_0))) / max(r_0, 0.014000000432133675);
}

vec2 stationSlope_0(vec2 a_0, vec2 b_0, vec2 c_0, bool flooded_0, vec2 at_4, float time_3)
{

    vec2 _S12 = a_0 * 0.046999998390674591 + b_0 * 0.030999999493360519 + c_0 * 0.014999999664723873;

    float _S13;

    if(flooded_0)
    {

        _S13 = 1.0;

    }
    else
    {

        _S13 = 0.33000001311302185;

    }
    vec2 cell_1 = floor(at_4 * 0.47999998927116394);
    float seed_0 = stationDropSeed_0(cell_1);
    float t_0 = time_3 + seed_0 * 24.0;


    return _S12 * _S13 + stationRing_0(at_4 - (cell_1 + 0.30000001192092896 + vec2(seed_0, stationDropSeed_0(cell_1 + 16.0)) * 0.40000000596046448) / 0.47999998927116394, t_0 - 4.8000001907348633 * floor(t_0 / 4.8000001907348633), 0.4699999988079071) * 0.023000000044703484;
}

vec2 stationFootRipple_0(vec2 at_5, float time_4, vec3 stepAt_0)
{

    float age_1 = time_4 - stepAt_0.z;

    bool _S14;
    if(age_1 < 0.0)
    {

        _S14 = true;

    }
    else
    {

        _S14 = age_1 >= 1.6799999475479126;

    }

    if(_S14)
    {

        return vec2(ivec2(0));
    }

    return stationRing_0(at_5 - stepAt_0.xy, age_1, 0.89999997615814209) * 0.12999999523162842;
}

vec3 stationWaterNormal_0(vec2 slope_0, float range_0)
{

    vec2 _S15 = slope_0 * (1.0 - smoothstep(6.0, 25.0, range_0) * 0.82999998331069946);
    return normalize(vec3(_S15.x, 1.0, _S15.y));
}

vec3 stationWaves_0(vec2 at_6, float seconds_0, bool track_1, float range_1)
{

    vec4 coords_0 = stationWaveUV_0(at_6, seconds_0);



    vec2 _S16 = stationSlope_0(waveRead_0(coords_0.xy).xy - 0.5, waveRead_0(coords_0.zw).yx - 0.5, waveRead_0(stationFineWaveUV_0(at_6, seconds_0)).xy - 0.5, track_1, at_6, seconds_0);

    vec2 slope_1;
    if(!track_1)
    {

        int i_1 = 0;

        slope_1 = _S16;

        for(;;)
        {

            if(i_1 < 6)
            {
            }
            else
            {

                break;
            }

            vec2 slope_2 = slope_1 + stationFootRipple_0(at_6, seconds_0, footRead_0(i_1));

            i_1 = i_1 + 1;

            slope_1 = slope_2;

        }

    }
    else
    {

        slope_1 = _S16;

    }
    return stationWaterNormal_0(slope_1, range_1);
}

vec3 stationView_0(vec3 v_1, vec3 r_1, vec3 u_1, vec3 b_1)
{

    return vec3(dot(v_1, r_1), dot(v_1, u_1), dot(v_1, b_1));
}

vec2 stationProject_0(vec3 v_2, vec2 projection_0)
{

    return v_2.xy * 0.5 * projection_0 / max(- v_2.z, 0.0010000000474974513) + 0.5;
}

vec2 stationMirrorUV_0(vec2 uv_3, vec2 size_0, vec2 used_0)
{

    vec2 halfTexel_0 = 0.5 / size_0;
    return clamp(uv_3 * used_0, halfTexel_0, used_0 - halfTexel_0);
}

vec3 stationTrace_0(vec3 origin_0, vec3 direction_0, vec2 projection_1, vec2 shift_0)
{

    bool inFront_0 = true;

    float last_0 = 0.0;

    int i_2 = 1;


    for(;;)
    {

        if(i_2 <= 40)
        {
        }
        else
        {

            break;
        }

        float j_0 = float(i_2);
        float t_1 = 0.017999999225139618 + j_0 * (0.041999999433755875 + j_0 * (0.010999999940395355 + j_0 * 0.00062000000616535544));
        vec3 p_1 = origin_0 + direction_0 * t_1;
        float _S18 = p_1.z;

        float _S19 = - _S18;

        vec2 _S20 = shift_0 * 0.5;

        vec2 place_0 = p_1.xy * 0.5 * projection_1 / max(_S19, 0.05000000074505806) + 0.5 - _S20;

        bool _S21;
        if(_S18 >= -0.05000000074505806)
        {

            _S21 = true;

        }
        else
        {

            _S21 = (any(bvec2((lessThan(place_0,vec2(0.0))))));

        }

        bool _S22;

        if(_S21)
        {

            _S22 = true;

        }
        else
        {

            _S22 = (any(bvec2((greaterThan(place_0,vec2(1.0))))));

        }

        if(_S22)
        {

            break;
        }

        float behind_0 = _S19 - screenDistance_0(place_0);

        bool _S23;
        if(inFront_0)
        {

            _S23 = behind_0 >= 0.0;

        }
        else
        {

            _S23 = false;

        }

        float behind_1;

        if(_S23)
        {

            float low_0 = last_0;

            float high_0 = t_1;

            behind_1 = behind_0;

            vec2 place_1 = place_0;

            int k_0 = 0;


            for(;;)
            {

                if(k_0 < 5)
                {
                }
                else
                {

                    break;
                }

                float middle_0 = (low_0 + high_0) * 0.5;
                vec3 q_0 = origin_0 + direction_0 * middle_0;
                float _S24 = - q_0.z;

                vec2 at_7 = q_0.xy * 0.5 * projection_1 / _S24 + 0.5 - _S20;
                float gap_0 = _S24 - screenDistance_0(at_7);
                if(gap_0 >= 0.0)
                {

                    high_0 = middle_0;

                    behind_1 = gap_0;

                    place_1 = at_7;

                }
                else
                {

                    low_0 = middle_0;

                }

                k_0 = k_0 + 1;

            }

            float thickness_0 = 0.039999999105930328 - (origin_0.z + direction_0.z * high_0) * 0.012000000104308128;
            if(behind_1 < thickness_0)
            {

                vec2 _S25 = min(place_1, 1.0 - place_1);

                return vec3(place_1, smoothstep(0.0030000000260770321, 0.054000001400709152, min(_S25.x, _S25.y)) * (1.0 - smoothstep(thickness_0 * 0.23999999463558197, thickness_0, behind_1)));
            }

        }
        else
        {

            behind_1 = behind_0;

        }

        bool _S26 = behind_1 < 0.0;

        int _S27 = i_2 + 1;

        inFront_0 = _S26;

        last_0 = t_1;

        i_2 = _S27;

    }

    return vec3(ivec3(0));
}

vec3 stationReflected_0(vec3 around_0, vec3 seen_0, float confidence_0, bool hall_1)
{

    vec3 _S28;
    if(hall_1)
    {

        _S28 = vec3(0.029999999329447746, 0.046000000089406967, 0.043999999761581421);

    }
    else
    {

        _S28 = around_0;

    }

    return mix(_S28, seen_0, vec3(confidence_0));
}

vec3 stationBend_0(vec3 ray_0, vec3 normal_0, bool hall_2)
{

    vec3 bent_0 = refract(ray_0, normal_0, 0.75099998712539673);

    float _S29;
    if(hall_2)
    {

        _S29 = 0.15999999642372131;

    }
    else
    {

        _S29 = 0.68999999761581421;

    }

    return bent_0 * (_S29 / max(- bent_0.y, 0.30000001192092896));
}

vec2 stationThrough_0(vec2 place_2, vec2 aim_0, vec2 slope_3)
{

    return mix(place_2, aim_0, vec2(0.23999999463558197)) + slope_3 * 0.11599999666213989;
}

vec4 stationCausticUV_0(vec2 at_8, float time_5)
{

    vec2 drift_1 = vec2(0.018999999389052391, -0.030999999493360519) * time_5;
    return vec4(at_8 * 0.44600000977516174 + drift_1, at_8.yx * 0.44600000977516174 * 1.3799999952316284 - drift_1 * 0.81000000238418579);
}

float stationCaustic_0(float a_1, float b_2)
{

    return a_1 * b_2 * 1.7999999523162842 + (a_1 + b_2) * 0.54000002145767212;
}

vec3 stationBed_0(vec3 base_0, float depth_0, vec3 bent_1, float gathered_0, float sun_1, float tint_0)
{

    float shimmer_0 = gathered_0 * smoothstep(0.0, 0.34000000357627869, depth_0);
    vec3 clear_0 = exp(- vec3(0.6600000262260437, 0.2800000011920929, 0.18999999761581421) * depth_0 / max(- normalize(bent_1).y, 0.30000001192092896));


    return base_0 * (0.93000000715255737 + shimmer_0) * clear_0 + mix(vec3(0.008999999612569809, 0.15299999713897705, 0.20499999821186066), vec3(0.016000000759959221, 0.4699999988079071, 0.54000002145767212), vec3(sun_1)) * mix(vec3(0.86000001430511475, 1.1699999570846558, 0.82999998331069946), vec3(0.81000000238418579, 0.81999999284744263, 1.1699999570846558), vec3(tint_0)) * (1.0 - clear_0) * (0.74000000953674316 + shimmer_0 * 0.49000000953674316);
}

vec3 stationWater_0(vec3 base_1, vec3 reflection_0, vec3 ray_1, vec3 n_0, vec3 sun_2, float visibility_0, float wet_0, bool deep_1, float range_2, vec3 fog_1)
{
    float fresnel_0 = 0.024000000208616257 + pow(1.0 - watertraceSaturate_0(dot(n_0, - ray_1)), 4.6999998092651367) * 0.9570000171661377;

    vec3 color_0;

    if(deep_1)
    {

        color_0 = mix(base_1, reflection_0 * vec3(0.87999999523162842, 0.99000000953674316, 1.0399999618530273), vec3(min(0.93999999761581421, 0.046999998390674591 + fresnel_0 * 0.86000001430511475)));

    }
    else
    {

        color_0 = mix(base_1, mix(base_1 * vec3(0.52999997138977051, 0.5899999737739563, 0.61000001430511475), reflection_0, vec3(min(0.95999997854232788, 0.25 + fresnel_0 * 0.94999998807907104))), vec3(wet_0));

    }

    float _S30 = max(dot(reflect(ray_1, n_0), sun_2), 0.0);

    return mix(color_0 + vec3(1.0, 0.99000000953674316, 0.9100000262260437) * visibility_0 * wet_0 * (pow(_S30, 1860.0) * 17.0 + pow(_S30, 140.0) * 0.67000001668930054), fog_1, vec3(1.0 - exp(range_2 * range_2 * -4.5000000682193786e-05)));
}

vec4 stationFlood_0(vec2 pixel_0, vec2 extent_0, vec2 halfView_0, vec2 shift_1, vec3 r_2, vec3 u_2, vec3 b_3, vec3 viewer_0, vec2 heights_0, float seconds_1, vec3 key_0, vec3 haze_0, bool flatMirror_0, vec2 size_1, vec2 share_0)
{
    vec2 _S31 = pixel_0 / extent_0;

    vec2 uv_5 = _S31;
    uv_5[1] = 1.0 - _S31.y;
    vec2 projection_2 = 1.0 / halfView_0;
    float away_1 = screenDistance_0(uv_5);


    vec3 p_3 = vec3((uv_5 * 2.0 - 1.0 + shift_1) / projection_2, -1.0) * away_1;
    vec3 delta_1 = p_3.x * r_2 + p_3.y * u_2 + p_3.z * b_3;
    vec3 bed_1 = viewer_0 + delta_1;
    vec4 crossing_1 = stationCrossing_0(viewer_0, delta_1, heights_0);
    float level_2 = crossing_1.x;
    bool track_2 = (crossing_1.z) > 0.0;

    bool hall_3 = (crossing_1.w) > 0.0;

    bool deep_2;
    if(track_2)
    {

        deep_2 = true;

    }
    else
    {

        deep_2 = hall_3;

    }
    float _S32 = crossing_1.y;

    vec3 hit_1 = viewer_0 + delta_1 * _S32;

    float margin_1;
    if(deep_2)
    {

        margin_1 = 0.0;

    }
    else
    {

        margin_1 = (bankRead_0(hit_1.xz / vec2(8.5, 108.0) + 0.5) - 0.5) * 1.2439999580383301;

    }
    vec2 _S33 = hit_1.xz;

    float _S34 = viewer_0.y;

    float wet_1 = stationWet_0(crossing_1, _S33, _S34, bed_1.y, margin_1);
    if(wet_1 <= 0.0)
    {

        return vec4(bedRead_0(uv_5, away_1), max(1.0, away_1));
    }
    vec3 ray_2 = normalize(delta_1);
    float range_3 = distance(viewer_0, hit_1);
    vec3 n_1 = stationWaves_0(_S33, seconds_1, track_2, range_3);
    vec3 reflected_0 = reflect(ray_2, n_1);

    bool _S35;

    if(flatMirror_0)
    {

        if(!hall_3)
        {

            _S35 = true;

        }
        else
        {

            _S35 = _S34 < 0.0;

        }

    }
    else
    {

        _S35 = false;

    }

    vec3 reflection_1;

    vec2 at_10;

    if(_S35)
    {
        vec2 _S36 = stationProject_0(stationView_0(reflected_0 * vec3(1.0, -1.0, 1.0), r_2, u_2, b_3), projection_2);

        if(deep_2)
        {

            at_10 = vec2(ivec2(1));

        }
        else
        {

            at_10 = share_0;

        }

        reflection_1 = mirrorRead_0(stationMirrorUV_0(_S36, size_1, at_10), deep_2);

    }
    else
    {


        vec3 _S37 = vec3(ivec3(0));
        if((reflected_0.y) > 0.0)
        {

            reflection_1 = stationTrace_0(p_3 * _S32, stationView_0(reflected_0, r_2, u_2, b_3), projection_2, shift_1);

        }
        else
        {

            reflection_1 = _S37;

        }

        reflection_1 = stationReflected_0(skyRead_0(reflected_0, 0.94999998807907104), dryRead_0(reflection_1.xy), reflection_1.z, hall_3);

    }

    float lit_0 = waterLight_0(hit_1 + vec3(0.0, 0.018999999389052391, 0.0));

    vec3 below_0;

    if(deep_2)
    {

        vec3 bent_2 = stationBend_0(ray_2, n_1, hall_3);

        vec2 there_0 = stationThrough_0(uv_5, stationProject_0(stationView_0(hit_1 + bent_2 - viewer_0, r_2, u_2, b_3), projection_2) - shift_1 * 0.5, n_1.xz / n_1.y);
        vec2 _S38 = uv_5;


        if((all(bvec2((greaterThan(there_0,vec2(0.0010000000474974513)))))))
        {

            _S35 = (all(bvec2((lessThan(there_0,vec2(0.99900001287460327))))));

        }
        else
        {

            _S35 = false;

        }

        float bedDepth_0;

        if(_S35)
        {

            float d_0 = screenDistance_0(there_0);
            vec2 xy_0 = (there_0 * 2.0 - 1.0 + shift_1) / projection_2;
            vec3 candidate_0 = viewer_0 + (xy_0.x * r_2 + xy_0.y * u_2 - b_3) * d_0;
            if((candidate_0.y) < level_2)
            {

                _S35 = (abs(candidate_0.x)) <= 8.3599996566772461;

            }
            else
            {

                _S35 = false;

            }

            if(_S35)
            {

                below_0 = candidate_0;

                at_10 = there_0;

                bedDepth_0 = d_0;

            }
            else
            {

                below_0 = bed_1;

                at_10 = _S38;

                bedDepth_0 = away_1;

            }

        }
        else
        {

            below_0 = bed_1;

            at_10 = _S38;

            bedDepth_0 = away_1;

        }

        float depth_1 = clamp(level_2 - below_0.y, 0.0, 2.0);
        vec4 coords_1 = stationCausticUV_0(below_0.xz + key_0.xz * depth_1 * 0.72000002861022949, seconds_1);

        below_0 = stationBed_0(bedRead_0(at_10, bedDepth_0), depth_1, bent_2, min(2.5999999046325684, stationCaustic_0(waveRead_0(coords_1.xy).z, waveRead_0(coords_1.zw).z) * 1.4299999475479126) * waterLight_0(below_0 + vec3(0.0, 0.045000001788139343, 0.0)), lit_0, stainRead_0(_S33 * 0.12300000339746475));

    }
    else
    {

        below_0 = bedRead_0(uv_5, away_1);

    }

    return vec4(stationWater_0(below_0, reflection_1, ray_2, n_1, key_0, lit_0, wet_1, deep_2, range_3, haze_0), max(1.0, away_1 * _S32));
}
