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

uniform sampler2D jointMap_0;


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


uniform sampler2D outlineMap_0;


vec4 columnAt_0(uint j_0, int i_0)
{

    ivec3 _S1 = ivec3(i_0, int(j_0), 0);

    return (texelFetch((jointMap_0), ((_S1)).xy, ((_S1)).z));
}


vec4 weighted_0(uvec4 ids_0, vec4 weights_0, int i_1)
{

    return columnAt_0(ids_0.x, i_1) * weights_0.x + columnAt_0(ids_0.y, i_1) * weights_0.y + columnAt_0(ids_0.z, i_1) * weights_0.z + columnAt_0(ids_0.w, i_1) * weights_0.w;
}

vec3 transformVRM_0(uvec4 ids_1, vec4 weights_1, vec4 v_0)
{

    return (weighted_0(ids_1, weights_1, 0) * v_0.x + weighted_0(ids_1, weights_1, 1) * v_0.y + weighted_0(ids_1, weights_1, 2) * v_0.z + weighted_0(ids_1, weights_1, 3) * v_0.w).xyz;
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
    float _S2 = p_0.x;

    float _S3 = cos(a_0);

    float _S4 = p_0.y;

    float _S5 = sin(a_0);

    return vec2(_S2 * _S3 + _S4 * _S5, _S4 * _S3 - _S2 * _S5) + 0.5 + scroll_0 * share_0;
}


vec2 moved_0(vec2 uv_2)
{

    return stationScroll_0(uv_2, Material_0.toon_0[7].xy, Material_0.toon_0[7].z, (textureLod((movementMap_0), (mapUV_0(8, uv_2)), (0.0))).x);
}


out vec3 varying_world_0;


out vec3 varying_normal_0;


out vec2 varying_uv_0;


out vec3 varying_fabric_0;


layout(location = 0)
in vec3 v_position_0;


layout(location = 1)
in vec3 v_normal_0;


layout(location = 2)
in vec2 v_uv_0;


layout(location = 3)
in uvec4 v_indices_0;


layout(location = 4)
in vec4 v_weights_0;


struct Output_0
{
    vec4 clip_0;
    vec3 world_0;
    vec3 normal_0;
    vec2 uv_3;
    vec3 fabric_0;
};


void main()
{

    Output_0 o_0;
    o_0.fabric_0 = vec3(ivec3(1));

    float width_0;


    if((Camera_0.right_0.w) > 0.0)
    {

        vec3 local_0 = v_position_0;
        float part_0 = abs(v_weights_0.x);
        float travel_0 = Camera_0.waistTravel_0.w;
        float spread_0 = float((int(sign((v_weights_0.x)))));
        if((Camera_0.right_0.w) == 2.0)
        {

            float _S6 = max(0.0, local_0.y - 0.95999997854232788);
            local_0[0] = local_0[0] * -1.3600000143051147;
            local_0[1] = min(0.0, local_0.y - 0.95999997854232788) * 1.7000000476837158 + _S6 * 0.47999998927116394;
            float fit_0 = smoothstep(0.004999999888241291, 0.065999999642372131, local_0.z) * (1.0 - smoothstep(0.16500000655651093, 0.31000000238418579, - local_0.y));
            float seam_0 = 0.094999998807907104 + min(0.0, local_0.y) * 0.14200000464916229;


            local_0[2] = mix(local_0.z, 0.13899999856948853 - 0.5 * local_0.y + mix(local_0.z - seam_0, clamp(local_0.z - seam_0, -0.0060000000521540642, 0.0030000000260770321), (1.0 - smoothstep(0.045000001788139343, 0.10499999672174454, abs(local_0.x))) * (1.0 - smoothstep(0.0, 0.035000000149011612, _S6))), fit_0) - _S6 * 2.4500000476837158;

            width_0 = spread_0 * (- fit_0 * (1.0 - smoothstep(0.0, 0.035999998450279236, _S6)));

        }
        else
        {

            if(part_0 == 5.0)
            {

                local_0[2] = local_0[2] + (0.14699999988079071 - 0.5 * local_0.y);

                width_0 = spread_0;

            }
            else
            {

                bool _S7;

                if(part_0 == 1.0)
                {

                    _S7 = true;

                }
                else
                {

                    _S7 = part_0 == 7.0;

                }

                if(_S7)
                {

                    if((Camera_0.tabShorts_0.z) > 0.0)
                    {

                        local_0 = vec3(ivec3(0));

                    }
                    o_0.fabric_0 = vec3(0.14000000059604645, 0.14000000059604645, 0.17000000178813934);

                    width_0 = spread_0;

                }
                else
                {


                    if(part_0 == 4.0)
                    {

                        local_0 = local_0 + vec3(0.0, Camera_0.tabShorts_0.x + 0.034000001847743988, Camera_0.tabShorts_0.y - 0.5 * (local_0.y + 0.034000001847743988));

                    }
                    else
                    {

                        if(part_0 == 6.0)
                        {

                            o_0.fabric_0 = vec3(0.12999999523162842, 0.14000000059604645, 0.17000000178813934);

                        }
                        else
                        {

                            if(part_0 == 2.0)
                            {

                                float lift_0 = 1.0 - Camera_0.directionFlowGrip_0.w;
                                float a_1 = 0.64999997615814209 * lift_0;
                                const vec2 base_0 = vec2(-0.10599999874830246, 0.14499999582767487);
                                vec2 q_0 = local_0.yz - base_0;
                                float _S8 = cos(a_1);

                                float _S9 = q_0.x;

                                float _S10 = sin(a_1);

                                float _S11 = q_0.y;

                                local_0.yz = base_0 + vec2(_S8 * _S9 - _S10 * _S11, _S10 * _S9 + _S8 * _S11 - 0.068000003695487976 * lift_0 * lift_0);
                                if((Camera_0.directionFlowGrip_0.w) == 0.0)
                                {

                                    local_0 = vec3(ivec3(0));

                                }
                                o_0.fabric_0 = vec3(0.75, 0.51999998092651367, 0.43000000715255737);

                            }
                            else
                            {

                                local_0 = local_0 * Camera_0.directionFlowGrip_0.z;
                                o_0.fabric_0 = vec3(0.9100000262260437, 0.81999999284744263, 0.52999997138977051);

                            }

                        }

                    }

                    width_0 = 0.0;

                }

            }

        }

        local_0[0] = local_0[0] + width_0 * 0.037999998778104782 * smoothstep(0.0, 0.045000001788139343, travel_0 + local_0.y) * smoothstep(0.0, 0.059999998658895493, travel_0) * (1.0 - smoothstep(0.0099999997764825821, 0.18000000715255737, abs(local_0.x)));
        vec2 dir_0 = Camera_0.directionFlowGrip_0.xy;
        float _S12 = dir_0.y;

        float _S13 = dir_0.x;

        o_0.world_0 = Camera_0.waistTravel_0.xyz + vec3(- _S12 * local_0.x + _S13 * local_0.z, local_0.y, _S13 * local_0.x + _S12 * local_0.z);
        o_0.normal_0 = v_normal_0;

    }
    else
    {

        o_0.world_0 = transformVRM_0(v_indices_0, v_weights_0, vec4(v_position_0, 1.0));
        o_0.normal_0 = normalize(transformVRM_0(v_indices_0, v_weights_0, vec4(v_normal_0, 0.0)));

    }

    o_0.uv_3 = v_uv_0;

    if((Material_0.drawInfo_0.y) > 0.0)
    {

        float width_1 = Material_0.toon_0[5].w * (textureLod((outlineMap_0), (mapUV_0(7, moved_0(v_uv_0))), (0.0))).y;
        if((Material_0.drawInfo_0.z) > 0.0)
        {

            width_0 = width_1 * (dot(Camera_0.forward_0.xyz, o_0.world_0 - Camera_0.eye_0.xyz) / length(Camera_0.up_0.xyz));

        }
        else
        {

            width_0 = width_1;

        }
        o_0.world_0 = o_0.world_0 + o_0.normal_0 * width_0;

    }

    vec3 p_1 = o_0.world_0 - Camera_0.eye_0.xyz;
    float depth_0 = dot(Camera_0.forward_0.xyz, p_1);
    o_0.clip_0 = vec4(dot(Camera_0.right_0.xyz, p_1), dot(Camera_0.up_0.xyz, p_1), depth_0 * Camera_0.forward_0.w - Camera_0.eye_0.w, depth_0);


    if((Camera_0.up_0.w) > 0.0)
    {

        vec4 q_1 = vec4(o_0.world_0, 1.0);
        o_0.clip_0 = vec4(2.0 * dot(Camera_0.waistTravel_0, q_1) - 1.0, 2.0 * dot(Camera_0.directionFlowGrip_0, q_1) - 1.0, 1.0 - 2.0 * dot(Camera_0.tabShorts_0, q_1), 1.0);

    }

    Output_0 _S14 = o_0;

    gl_Position = o_0.clip_0;

    varying_world_0 = _S14.world_0;

    varying_normal_0 = _S14.normal_0;

    varying_uv_0 = _S14.uv_3;

    varying_fabric_0 = _S14.fabric_0;

    return;
}
