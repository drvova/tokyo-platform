#version 300 es
precision highp float;
precision highp int;
precision highp sampler2D;

struct SLANG_ParameterGroup_Camera_0
{
    vec4 eye_0;
    vec4 right_0;
    vec4 up_0;
    vec4 forward_0;
    vec4 waistTravel_0;
    vec4 directionFlowGrip_0;
    vec4 tabShorts_0;
};


layout(std140) uniform block_SLANG_ParameterGroup_Camera_0
{
    vec4 eye_0;
    vec4 right_0;
    vec4 up_0;
    vec4 forward_0;
    vec4 waistTravel_0;
    vec4 directionFlowGrip_0;
    vec4 tabShorts_0;
}Camera_0;



struct SLANG_ParameterGroup_Material_0
{
    vec4 drawInfo_0;
    vec4  toon_0[36];
};


layout(std140) uniform block_SLANG_ParameterGroup_Material_0
{
    vec4 drawInfo_0;
    vec4  toon_0[36];
}Material_0;

uniform sampler2D movementMap_0;


uniform sampler2D picture_0;


uniform sampler2D normalMap_0;


struct SLANG_ParameterGroup_Sun_0
{
    vec4 axisX_0;
    vec4 axisY_0;
    vec4 axisZ_0;
    vec4 mapSize_0;
    vec4 sunlight_0;
    vec4 keyFill_0;
    vec4 fogDensity_0;
    vec4 glowFall_0;
    vec4  shadowRows_0[3];
    vec4  lamps_0[72];
    vec4 eyes_0;
    vec4 neck_0;
};


layout(std140) uniform block_SLANG_ParameterGroup_Sun_0
{
    vec4 axisX_0;
    vec4 axisY_0;
    vec4 axisZ_0;
    vec4 mapSize_0;
    vec4 sunlight_0;
    vec4 keyFill_0;
    vec4 fogDensity_0;
    vec4 glowFall_0;
    vec4  shadowRows_0[3];
    vec4  lamps_0[72];
    vec4 eyes_0;
    vec4 neck_0;
}Sun_0;

uniform sampler2D stationDepth_0;


uniform sampler2D bodyDepth_0;


uniform sampler2D shadeMap_0;


uniform sampler2D shiftMap_0;


uniform sampler2D matcapMap_0;


uniform sampler2D rimMap_0;


uniform sampler2D glowMap_0;


float saturate_0(float x_0)
{

    return clamp(x_0, 0.0, 1.0);
}


vec2 saturate_1(vec2 x_1)
{

    return clamp(x_1, vec2(0.0), vec2(1.0));
}


vec2 mapUV_0(int slot_0, vec2 uv_0)
{

    int start_0 = 9 + slot_0 * 3;
    return Material_0.toon_0[start_0].xy * uv_0.x + Material_0.toon_0[start_0 + 1].xy * uv_0.y + Material_0.toon_0[start_0 + 2].xy;
}


vec2 stationScroll_0(vec2 uv_1, vec2 scroll_0, float turn_0, float share_0)
{

    float a_0 = turn_0 * share_0;
    vec2 p_0 = uv_1 - 0.5;
    float _S1 = p_0.x;

    float _S2 = cos(a_0);

    float _S3 = p_0.y;

    float _S4 = sin(a_0);

    return vec2(_S1 * _S2 + _S3 * _S4, _S3 * _S2 - _S1 * _S4) + 0.5 + scroll_0 * share_0;
}


vec2 moved_0(vec2 uv_2)
{

    return stationScroll_0(uv_2, Material_0.toon_0[7].xy, Material_0.toon_0[7].z, (textureLod((movementMap_0), (mapUV_0(8, uv_2)), (0.0))).x);
}


vec3 stationTilt_0(vec3 n_0, vec3 dx_0, vec3 dy_0, vec2 du_0, vec2 dv_0, vec3 slope_0)
{

    vec3 across_0 = cross(n_0, dx_0);

    vec3 down_0 = cross(dy_0, n_0);
    vec3 tangent_0 = down_0 * du_0.x + across_0 * dv_0.x;
    vec3 bitangent_0 = down_0 * du_0.y + across_0 * dv_0.y;
    float _S5 = max(dot(tangent_0, tangent_0), dot(bitangent_0, bitangent_0));

    float scale_0;
    if(_S5 > 0.0)
    {

        scale_0 = (inversesqrt((_S5)));

    }
    else
    {

        scale_0 = 0.0;

    }
    return normalize((tangent_0 * slope_0.x + bitangent_0 * slope_0.y) * scale_0 + n_0 * slope_0.z);
}


float compareShadow_0(vec2 uv_3, float z_0)
{

    return step(1.0 - (textureLod((stationDepth_0), (saturate_1(uv_3)), (0.0))).x, z_0);
}


vec2 stationSpiral_0(int tap_0, float turn_1)
{

    float _S6 = float(tap_0);

    float angle_0 = _S6 * 2.3999631404876709 + turn_1;
    return vec2(cos(angle_0), sin(angle_0)) * sqrt((_S6 + 0.5) / 8.0);
}


float readBlocker_0(ivec2 at_0)
{

    ivec3 _S7 = ivec3(at_0, 0);

    return 1.0 - (texelFetch((stationDepth_0), ((_S7)).xy, ((_S7)).z)).x;
}


float stationShadow_0(vec3 clip_0, vec3 lean_0, vec3 axisX_1, vec3 axisY_1, vec3 axisZ_1, vec2 size_0, vec2 pixel_0, float flip_0)
{
    vec2 _S8 = vec2(0.5, 0.5 * flip_0);

    vec2 uv_4 = clip_0.xy * _S8 + 0.5;

    bool _S9;
    if((any(bvec2((lessThan(uv_4,vec2(0.0)))))))
    {

        _S9 = true;

    }
    else
    {

        _S9 = (any(bvec2((greaterThan(uv_4,vec2(1.0))))));

    }

    if(_S9)
    {

        _S9 = true;

    }
    else
    {

        _S9 = (clip_0.z) > 1.0;

    }

    if(_S9)
    {

        return 1.0;
    }
    if((dot(lean_0, lean_0)) == 0.0)
    {

        return compareShadow_0(uv_4, clip_0.z + 1.2999999853491317e-05);
    }

    float _S10 = length(axisX_1);

    float _S11 = length(axisY_1);

    float _S12 = length(axisZ_1);
    vec3 n_1 = normalize(lean_0);
    vec3 local_0 = vec3(dot(n_1, axisX_1), dot(n_1, axisY_1), dot(n_1, axisZ_1)) / vec3(_S10, _S11, _S12);
    vec2 _S13 = - local_0.xy / max(local_0.z, 0.10000000149011612) * _S12;
    vec2 _S14 = vec2(_S10, _S11) * _S8;
    float _S15 = 6.2831854820251465 * fract(52.982917785644531 * fract(dot(pixel_0, vec2(0.067110560834407806, 0.0058371499180793762))));

    int i_0 = 0;

    int count_0 = 0;

    float distanceSum_0 = 0.0;


    for(;;)
    {

        if(i_0 < 8)
        {
        }
        else
        {

            break;
        }

        vec2 delta_0 = stationSpiral_0(i_0, _S15) * 0.11999999731779099;

        float gap_0 = readBlocker_0(ivec2(saturate_1(uv_4 + delta_0 * _S14) * (size_0 - 1.0))) - clip_0.z - dot(_S13, delta_0) - 1.2999999853491317e-05;
        if(gap_0 > 0.0)
        {

            float distanceSum_1 = distanceSum_0 + gap_0 / _S12;

            count_0 = count_0 + 1;

            distanceSum_0 = distanceSum_1;

        }

        i_0 = i_0 + 1;

    }

    if(count_0 == 0)
    {

        return 1.0;
    }

    if(count_0 == 8)
    {

        return 0.0;
    }

    float _S16 = clamp(distanceSum_0 / float(count_0) * 0.0046500000171363354, 0.014000000432133675, 0.11999999731779099);

    int j_0 = 0;

    float lit_0 = 0.0;

    for(;;)
    {

        if(j_0 < 8)
        {
        }
        else
        {

            break;
        }

        vec2 delta_1 = stationSpiral_0(j_0, _S15) * _S16;
        float lit_1 = lit_0 + compareShadow_0(uv_4 + delta_1 * _S14, clip_0.z + dot(_S13, delta_1) + 1.2999999853491317e-05);

        j_0 = j_0 + 1;

        lit_0 = lit_1;

    }



    return lit_0 / 8.0;
}


float stationScramble_0(vec2 cell_0)
{

    uvec2 _S17 = uvec2(ivec2(cell_0)) * uvec2(2654435761U, 2246822519U);

    uvec2 h_0 = _S17;
    uint _S18 = _S17.x;

    h_0[0] = ((_S18 ^ (_S17.y)) ^ (_S18 >> 15)) * 3266489917U;
    return float(((h_0.x) ^ ((h_0.x) >> 13)) >> 8) / 1.6777215e+07;
}


float stationNoise_0(vec2 at_1)
{

    vec2 cell_1 = floor(at_1);
    vec2 f_0 = fract(at_1);
    vec2 ease_0 = f_0 * f_0 * (3.0 - 2.0 * f_0);
    vec2 row_0 = mix(vec2(stationScramble_0(cell_1), stationScramble_0(cell_1 + vec2(0.0, 1.0))), vec2(stationScramble_0(cell_1 + vec2(1.0, 0.0)), stationScramble_0(cell_1 + 1.0)), vec2(ease_0.x));

    return mix(row_0.x, row_0.y, ease_0.y);
}


float stationCloud_0(vec3 position_0, vec3 sun_0, float time_0)
{

    vec2 at_2 = (position_0.xz - sun_0.xz / sun_0.y * position_0.y + time_0 * vec2(1.7000000476837158, 0.80000001192092896)) / 44.0;

    return 1.0 - 0.60000002384185791 * smoothstep(0.5, 0.69999998807907104, stationNoise_0(at_2) * 0.60000002384185791 + stationNoise_0(at_2 * 2.2999999523162842 + 17.0) * 0.2800000011920929 + stationNoise_0(at_2 * 5.0999999046325684 + 5.0) * 0.11999999731779099);
}


float stationSoften_0(vec3 p_1, vec3 eyes_1, vec3 neck_1, float aroundEyes_0, float atThroat_0)
{

    return max((1.0 - smoothstep(0.054999999701976776, 0.14499999582767487, distance(p_1, eyes_1))) * aroundEyes_0, (1.0 - smoothstep(0.052000001072883606, 0.089000001549720764, distance(p_1, neck_1))) * atThroat_0);
}


vec3 viewVector_0(vec3 p_2)
{

    return vec3(dot(normalize(Camera_0.right_0.xyz), p_2), dot(normalize(Camera_0.up_0.xyz), p_2), - dot(Camera_0.forward_0.xyz, p_2));
}


vec2 stationBall_0(vec3 view_0, vec3 normal_0)
{

    vec3 across_1 = normalize(vec3(view_0.z, 0.0, - view_0.x));
    return vec2(dot(across_1, normal_0), - dot(cross(view_0, across_1), normal_0)) * 0.49500000476837158 + 0.5;
}


float stationInside_0(vec3 p_3)
{

    float _S19 = p_3.x;

    bool _S20;

    if(_S19 >= 3.7999999523162842)
    {

        _S20 = true;

    }
    else
    {

        _S20 = _S19 <= -5.6999998092651367;

    }

    if(_S20)
    {

        _S20 = true;

    }
    else
    {

        _S20 = (p_3.z) >= -12.0;

    }

    if(_S20)
    {

        _S20 = true;

    }
    else
    {

        _S20 = (p_3.z) <= -38.5;

    }

    if(_S20)
    {

        _S20 = true;

    }
    else
    {

        _S20 = (p_3.y) >= -0.69999998807907104;

    }

    if(_S20)
    {

        return 0.0;
    }

    float _S21 = p_3.y;
    return max(smoothstep(1.2000000476837158, 3.0, - _S21), max(1.0 - smoothstep(-21.0, -19.399999618530273, p_3.z), step(1.1000000238418579, abs(_S19))) * step(_S21, -1.7000000476837158));
}


vec3 stationLampColor_0(vec3 color_0, bool summer_0, float day_0)
{

    vec3 _S22;
    if(summer_0)
    {

        _S22 = color_0 * vec3(0.75, 1.25, 1.5499999523162842) * day_0;

    }
    else
    {

        _S22 = color_0;

    }

    return _S22;
}


float stationFalloff_0(float reach_0, vec3 offset_0)
{

    float d2_0 = dot(offset_0, offset_0);
    float share_1 = d2_0 / (reach_0 * reach_0);
    float window_0 = saturate_0(1.0 - share_1 * share_1);
    return window_0 * window_0 / max(d2_0, 0.019999999552965164);
}


float stationRoom_0(vec3 p_4)
{

    float _S23 = p_4.x;

    bool _S24;

    if((abs(_S23)) > 1.1000000238418579)
    {

        _S24 = (p_4.z) > -21.120000839233398;

    }
    else
    {

        _S24 = false;

    }

    float _S25;

    if(_S24)
    {

        _S25 = float((int(sign((_S23)))));

    }
    else
    {

        _S25 = 0.0;

    }

    return _S25;
}


float stationPassage_0(vec3 start_1, vec3 p_5)
{

    float a_1 = stationRoom_0(start_1);

    float b_0 = stationRoom_0(p_5);
    if(a_1 == b_0)
    {

        return 1.0;
    }

    bool nextDoor_0;
    if((a_1 * b_0) == 0.0)
    {

        nextDoor_0 = (abs(p_5.x)) > 1.1000000238418579;

    }
    else
    {

        nextDoor_0 = false;

    }

    if(nextDoor_0)
    {

        if(b_0 != 0.0)
        {

            nextDoor_0 = true;

        }
        else
        {

            nextDoor_0 = (a_1 * p_5.x) > 0.0;

        }

    }
    else
    {

        nextDoor_0 = false;

    }

    float _S26;
    if(nextDoor_0)
    {

        _S26 = 0.69999998807907104 * (1.0 - smoothstep(0.0, 1.6000000238418579, abs(p_5.z + 21.120000839233398)));

    }
    else
    {

        _S26 = 0.0;

    }

    return _S26;
}



vec3 stationLamp_0(vec3 p_6, vec3 n_2, float wrap_0, vec4 start_2, vec4 end_0, vec3 color_1, bool summer_1)
{

    vec3 _S27 = start_2.xyz;

    vec3 line_0 = end_0.xyz - _S27;
    vec3 offset_1 = _S27 + line_0 * saturate_0(dot(p_6 - _S27, line_0) / max(dot(line_0, line_0), 9.9999997473787516e-06)) - p_6;

    return stationLampColor_0(color_1, summer_1, end_0.w) * saturate_0(mix(dot(normalize(offset_1), n_2), 1.0, wrap_0)) * stationFalloff_0(start_2.w, offset_1) * stationPassage_0(_S27, p_6);
}


vec3 avatarLamps_0(vec3 p_7, vec3 n_3, float inside_0)
{

    vec3 _S28 = vec3(ivec3(0));

    vec3 result_0;
    if(inside_0 > 0.0)
    {

        int i_1 = 0;

        result_0 = _S28;
        for(;;)
        {

            if(i_1 < 72)
            {
            }
            else
            {

                break;
            }

            vec4 a_2 = Sun_0.lamps_0[i_1];

            vec4 b_1 = Sun_0.lamps_0[i_1 + 1];
            if((Sun_0.lamps_0[i_1].w) == 0.0)
            {

                break;
            }

            vec3 result_1 = result_0 + stationLamp_0(p_7, n_3, 0.5, a_2, b_1, Sun_0.lamps_0[i_1 + 2].xyz, (Sun_0.mapSize_0.z) > 0.0);

            i_1 = i_1 + 3;

            result_0 = result_1;

        }

    }
    else
    {

        result_0 = _S28;

    }

    return result_0 * inside_0;
}


vec3 stationToon_0(vec3 base_0, vec3 shade_0, vec3 n_4, vec3 toEye_0, vec3 sun_1, vec3 keyLight_0, float fillLight_0, float inside_1, vec3 lamps_1, float edge_0, float toony_0, vec3 sphere_0, vec3 rim_0, float lift_0, float power_0, float rimLit_0, vec3 rimMap_1, vec3 glow_0)
{

    float _S29 = max(9.9999997473787516e-06, 1.0 - toony_0);

    vec3 key_0 = keyLight_0 / 3.1415927410125732;



    return key_0 * mix(shade_0, base_0, vec3(saturate_0((dot(n_4, sun_1) + edge_0 + _S29) / (2.0 * _S29)))) + (mix(vec3(0.79129999876022339, 0.59719997644424438, 0.46208000183105469), vec3(0.70837998390197754, 0.81484997272491455, 1.0), vec3(n_4.y * 0.5 + 0.5)) * fillLight_0 / 3.1415927410125732 * (1.0 - 0.60000002384185791 * inside_1) + lamps_1 * 0.60000002384185791) * base_0 + (pow(saturate_0(1.0 - dot(n_4, toEye_0) + lift_0), power_0) * rim_0 + sphere_0) * rimMap_1 * mix(vec3(ivec3(1)), key_0, vec3(rimLit_0)) + glow_0;
}


vec4 stationAir_0(vec3 path_0, float height_0, vec3 sun_2, float density_0, float fall_0)
{

    float away_0 = length(path_0);
    float rise_0 = path_0.y * fall_0;

    float _S30;
    if((abs(rise_0)) > 0.0010000000474974513)
    {

        _S30 = (1.0 - exp(- rise_0)) / rise_0;

    }
    else
    {

        _S30 = 1.0;

    }
    float depth_0 = density_0 * away_0;


    return vec4(exp(- depth_0 * depth_0 * (_S30 * exp(- max(height_0, -2.0) * fall_0)) * vec3(0.8399999737739563, 1.0, 1.2200000286102295)), pow(0.14440000057220459 / (1.3844000101089478 - 1.2400000095367432 * (dot(path_0, sun_2) / max(away_0, 0.0010000000474974513))), 1.5));
}


layout(location = 0)
out vec4 entryPointParam_avatarFragment_color_0;


layout(location = 1)
out vec4 entryPointParam_avatarFragment_diffuse_0;


in vec3 varying_world_0;


in vec3 varying_normal_0;


in vec2 varying_uv_0;


in vec3 varying_fabric_0;


struct AvatarPixel_0
{
    vec4 color_2;
    vec4 diffuse_0;
};


void main()
{



    vec3 _S31 = normalize(varying_normal_0);

    int i_2;

    if(gl_FrontFacing)
    {

        i_2 = 1;

    }
    else
    {

        i_2 = -1;

    }

    vec3 n_5 = _S31 * float(i_2);
    vec3 toEye_1 = normalize(Camera_0.eye_0.xyz - varying_world_0);


    AvatarPixel_0 pixel_1;
    pixel_1.diffuse_0 = vec4(0.0, 0.0, 0.0, 1.0);

    bool _S32;
    if((Material_0.drawInfo_0.w) > 0.0)
    {

        _S32 = (Camera_0.up_0.w) == 0.0;

    }
    else
    {

        _S32 = false;

    }

    if(_S32)
    {

        float distance_0 = 1.0 / gl_FragCoord.w;
        float high_0 = (unpackHalf2x16(((packHalf2x16(vec2((distance_0),0.0))))).x);
        pixel_1.diffuse_0.xy = vec2(high_0, distance_0 - high_0);

    }

    vec2 uv_5 = moved_0(varying_uv_0);
    vec4 base_1 = (texture((picture_0), (mapUV_0(0, uv_5))));
    float _S33 = base_1.w;

    if((_S33 * Material_0.toon_0[0].w) <= (Material_0.toon_0[8].x))
    {

        discard;

    }
    if((Camera_0.up_0.w) > 0.0)
    {

        pixel_1.color_2 = vec4(ivec4(1));

        AvatarPixel_0 _S34 = pixel_1;

        entryPointParam_avatarFragment_color_0 = pixel_1.color_2;

        entryPointParam_avatarFragment_diffuse_0 = _S34.diffuse_0;

        return;
    }

    vec3 _S35 = (texture((normalMap_0), (mapUV_0(1, uv_5)))).xyz * 2.0 - 1.0;

    vec3 slope_1 = _S35;
    slope_1.xy = _S35.xy * Material_0.toon_0[6].xy;

    vec3 n_6;
    if((any(bvec2((notEqual(Material_0.toon_0[6].xy,vec2(0.0)))))))
    {

        n_6 = stationTilt_0(n_5, dFdx(varying_world_0), - dFdy(varying_world_0), dFdx(varying_uv_0), - dFdy(varying_uv_0), slope_1);

    }
    else
    {

        n_6 = n_5;

    }
    if((Material_0.drawInfo_0.y) > 0.0)
    {

        n_6 = - n_6;

    }
    vec4 world_0 = vec4(varying_world_0 + normalize(varying_normal_0) * 0.0080000003799796104, 1.0);

    float open_0 = stationShadow_0(vec3(dot(Sun_0.axisX_0, world_0), dot(Sun_0.axisY_0, world_0), dot(Sun_0.axisZ_0, world_0)), varying_normal_0, Sun_0.axisX_0.xyz, Sun_0.axisY_0.xyz, Sun_0.axisZ_0.xyz, Sun_0.mapSize_0.xy, gl_FragCoord.xy, 1.0);

    float open_1;
    if((Sun_0.mapSize_0.z) > 0.0)
    {

        open_1 = open_0 * stationCloud_0(world_0.xyz, Sun_0.sunlight_0.xyz, Sun_0.sunlight_0.w);

    }
    else
    {

        open_1 = open_0;

    }
    float _S36 = dot(Sun_0.shadowRows_0[0], world_0);

    float _S37 = dot(Sun_0.shadowRows_0[1], world_0);

    float _S38 = dot(Sun_0.shadowRows_0[2], world_0);

    vec3 q_0 = vec3(_S36, _S37, _S38);
    if((Sun_0.mapSize_0.w) > 0.0)
    {

        _S32 = (all(bvec3((lessThan(abs(q_0 - 0.5),vec3(0.5))))));

    }
    else
    {

        _S32 = false;

    }

    if(_S32)
    {

        i_2 = 0;

        float visible_0 = 0.0;

        for(;;)
        {

            if(i_2 < 4)
            {
            }
            else
            {

                break;
            }
            float visible_1 = visible_0 + step(1.0 - _S38 - 0.0010000000474974513, (textureLod((bodyDepth_0), (vec2(_S36, _S37) + (vec2(float(i_2 & 1), float(i_2 >> 1)) - 0.5) / 512.0), (0.0))).x) * 0.25;

            i_2 = i_2 + 1;

            visible_0 = visible_1;

        }

        open_1 = open_1 * mix(visible_0, 1.0, stationSoften_0(varying_world_0, Sun_0.eyes_0.xyz, Sun_0.neck_0.xyz, 0.68000000715255737, 0.41999998688697815));

    }

    const vec3 _S39 = vec3(2.2000000476837158);

    float inside_2 = stationInside_0(varying_world_0);
    vec3 lit_2 = stationToon_0(pow(base_1.xyz, _S39) * Material_0.toon_0[0].xyz * varying_fabric_0, pow((texture((shadeMap_0), (mapUV_0(3, uv_5)))).xyz, _S39) * Material_0.toon_0[1].xyz * varying_fabric_0, n_6, toEye_1, Sun_0.sunlight_0.xyz, Sun_0.keyFill_0.xyz * open_1, Sun_0.keyFill_0.w, inside_2, avatarLamps_0(varying_world_0, n_6, inside_2), Material_0.toon_0[2].w + (texture((shiftMap_0), (mapUV_0(4, uv_5)))).x * Material_0.toon_0[3].w, Material_0.toon_0[1].w, pow((texture((matcapMap_0), (mapUV_0(6, stationBall_0(viewVector_0(toEye_1), viewVector_0(n_6)))))).xyz, _S39) * Material_0.toon_0[3].xyz, Material_0.toon_0[4].xyz, Material_0.toon_0[4].w, Material_0.toon_0[6].z, Material_0.toon_0[6].w, pow((texture((rimMap_0), (mapUV_0(5, uv_5)))).xyz, _S39), pow((texture((glowMap_0), (mapUV_0(2, uv_5)))).xyz, _S39) * Material_0.toon_0[2].xyz);

    vec3 lit_3;

    if((Material_0.drawInfo_0.y) > 0.0)
    {

        lit_3 = Material_0.toon_0[5].xyz * mix(vec3(ivec3(1)), lit_2, vec3(Material_0.toon_0[7].w));

    }
    else
    {

        lit_3 = lit_2;

    }
    vec4 air_0 = stationAir_0(varying_world_0 - Camera_0.eye_0.xyz, Camera_0.eye_0.y, Sun_0.sunlight_0.xyz, Sun_0.fogDensity_0.w, Sun_0.glowFall_0.w);
    vec3 lit_4 = mix(Sun_0.fogDensity_0.xyz + Sun_0.glowFall_0.xyz * air_0.w, lit_3, air_0.xyz);
    if((Material_0.drawInfo_0.w) > 0.0)
    {

        n_6 = lit_4;

    }
    else
    {

        n_6 = lit_4 / (1.0 + lit_4);

    }

    pixel_1.color_2 = vec4(n_6, _S33 * Material_0.toon_0[0].w * Material_0.drawInfo_0.x);
    AvatarPixel_0 _S40 = pixel_1;

    entryPointParam_avatarFragment_color_0 = pixel_1.color_2;

    entryPointParam_avatarFragment_diffuse_0 = _S40.diffuse_0;

    return;
}
