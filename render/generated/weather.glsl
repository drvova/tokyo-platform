vec4 stationBlendedPatch_0(int layer_1, vec2 at_3, vec2 dx_1, vec2 dy_1, vec2 span_0, vec4 shifts_0, float share_0)
{

    vec4 _S8 = vec4(ivec4(0));

    vec4 value_0;
    if(share_0 < 1.0)
    {

        value_0 = (1.0 - share_0) * weatherRead_0(layer_1, at_3 * span_0 + shifts_0.xy, dx_1 * span_0, dy_1 * span_0);

    }
    else
    {

        value_0 = _S8;

    }
    if(share_0 > 0.0)
    {

        value_0 = value_0 + share_0 * weatherRead_0(layer_1, at_3 * span_0 + shifts_0.zw, dx_1 * span_0, dy_1 * span_0);

    }
    return value_0;
}

vec4 stationWeathered_0(vec3 p_2, vec3 geometric_0, vec3 color_3, float metal_3, float wear_2, bool paving_0, vec2 at_4, vec2 dx_2, vec2 dy_2, out vec2 finish_0)
{
    float stain_3 = weatherRead_0(3, at_4 * 0.14300000667572021, dx_2 * 0.14300000667572021, dy_2 * 0.14300000667572021).x;
    vec3 detail_8 = weatherRead_0(3, at_4 * 0.85100001096725464, dx_2 * 0.85100001096725464, dy_2 * 0.85100001096725464).xyz;
    const vec2 streak_0 = vec2(2.6400001049041748, 0.14900000393390656);
    float runs_2 = weatherRead_0(3, at_4 * streak_0, dx_2 * streak_0, dy_2 * streak_0).x;
    float seam_3 = weatherRead_0(3, at_4 * 0.15099999308586121, dx_2 * 0.15099999308586121, dy_2 * 0.15099999308586121).y;
    float grain_6 = weatherRead_0(4, at_4 * 0.69999998807907104, dx_2 * 0.69999998807907104, dy_2 * 0.69999998807907104).x;
    vec4 decay_1 = stationDecay_0(detail_8, stain_3, runs_2, grain_6, metal_3, p_2.y, abs(geometric_0.y), wear_2);
    float _S17 = detail_8.x;

    float _S18 = decay_1.y;

    float height_1 = stationFlakes_0(grain_6, _S17, _S18, seam_3);
    float index_1 = stationPatchIndex_0(at_4);
    vec4 shifts_1 = stationPatches_0(index_1);
    float share_1 = smoothstep(0.41999998688697815, 0.57999998331069946, fract(index_1));
    vec3 _S19 = vec3(ivec3(0));

    float margin_1;

    bool _S20;

    vec3 green_2;
    if(paving_0)
    {
        if((all(bvec2((lessThanEqual(abs(at_4),vec2(4.25, 54.0)))))))
        {

            vec2 _S21 = vec2(ivec2(0));

            margin_1 = (weatherRead_0(5, at_4 / vec2(8.5, 108.0) + 0.5, _S21, _S21).x - 0.5) * 1.2439999580383301;

        }
        else
        {

            margin_1 = -0.62000000476837158;

        }

        vec4 earth_1 = stationBlendedPatch_0(0, at_4, dx_2, dy_2, vec2(0.76999998092651367), shifts_1, share_1);
        vec4 cover_2 = stationGrowth_0(at_4.x, margin_1, stain_3, _S17, grain_6, earth_1.w);
        if((cover_2.x) > 0.0)
        {

            _S20 = (cover_2.z) < 1.0;

        }
        else
        {

            _S20 = false;

        }

        if(_S20)
        {

            green_2 = stationMoss_0(stationBlendedPatch_0(1, at_4, dx_2, dy_2, vec2(0.38999998569488525), shifts_1, share_1).xyz, _S17, grain_6);

        }
        else
        {

            green_2 = _S19;

        }

        finish_0 = stationSoilFinish_0(metal_3, _S18, cover_2.w);
        return stationSoil_0(color_3, earth_1, green_2, cover_2, _S17, seam_3, height_1);
    }
    float flaked_4 = _S18 * 0.93999999761581421;

    float height_2;
    if(wear_2 == 3.0)
    {
        float fallen_0 = 1.0 - smoothstep(0.60000002384185791, 0.72000002861022949, stationBlendedPatch_0(1, at_4, dx_2, dy_2, vec2(0.40000000596046448), shifts_1, share_1).w + (0.5 - stain_3) * 0.5);

        float height_3 = height_1 - fallen_0 * 0.019999999552965164;

        margin_1 = max(flaked_4, fallen_0 * 0.85000002384185791);

        height_2 = height_3;

    }
    else
    {

        margin_1 = flaked_4;

        height_2 = height_1;

    }

    float bed_0 = stationTrackBed_0(p_2);

    if(margin_1 > 0.0)
    {

        _S20 = (decay_1.z) < 1.0;

    }
    else
    {

        _S20 = false;

    }

    if(_S20)
    {

        _S20 = true;

    }
    else
    {

        _S20 = bed_0 > 0.0;

    }

    vec3 oxide_2;

    if(_S20)
    {

        oxide_2 = stationBlendedPatch_0(2, at_4, dx_2, dy_2, vec2(0.44499999284744263, 0.41999998688697815), shifts_1, share_1).xyz;

    }
    else
    {

        oxide_2 = _S19;

    }

    if((decay_1.z) > 0.0)
    {

        _S20 = true;

    }
    else
    {

        _S20 = bed_0 > 0.0;

    }

    if(_S20)
    {

        green_2 = stationMoss_0(stationBlendedPatch_0(1, at_4, dx_2, dy_2, vec2(0.38999998569488525), shifts_1, share_1).xyz, _S17, grain_6);

    }
    else
    {

        green_2 = _S19;

    }

    vec3 worn_0 = stationRuin_0(color_3, decay_1, _S17, grain_6, seam_3, margin_1, oxide_2, green_2, wear_2);

    vec3 worn_1;
    if(bed_0 > 0.0)
    {

        worn_1 = mix(worn_0, stationDrowned_0(p_2, color_3, detail_8, stain_3, grain_6, runs_2, oxide_2, green_2), vec3(bed_0));

    }
    else
    {

        worn_1 = worn_0;

    }
    finish_0 = stationWeather_0(metal_3, _S17, _S18);
    return vec4(worn_1, height_2);
}
